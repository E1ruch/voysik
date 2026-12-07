package main

import (
	"context"
	"errors"
	"math"
	"net/http"
	"slices"
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
)

const (
	defaultMessagePageSize = 50
	maxMessagePageSize     = 100
	maxMessageLength       = 2000
	maxClientMessageID     = 128
	maxMessageRequestBytes = 32 * 1024
)

type channelMessage struct {
	ID         string    `json:"id"`
	AuthorID   string    `json:"authorId"`
	AuthorName string    `json:"authorName"`
	Text       string    `json:"text"`
	CreatedAt  time.Time `json:"createdAt"`
	Sequence   int64     `json:"-"`
}

type messageInput struct {
	ClientMessageID string `json:"clientMessageId"`
	Text            string `json:"text"`
}

func (input messageInput) valid() bool {
	return strings.TrimSpace(input.ClientMessageID) != "" &&
		utf8.RuneCountInString(input.ClientMessageID) <= maxClientMessageID &&
		!strings.ContainsFunc(input.ClientMessageID, unicode.IsControl) &&
		strings.TrimSpace(input.Text) != "" && utf8.RuneCountInString(input.Text) <= maxMessageLength &&
		!strings.ContainsFunc(input.Text, disallowedMessageControl)
}

func disallowedMessageControl(r rune) bool {
	return unicode.IsControl(r) && r != '\t' && r != '\n' && r != '\r'
}

func (s communityServer) listMessages(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	channelID := resourceID(w, r, "channelID")
	if !channelID.Valid {
		return
	}
	query := r.URL.Query()
	limit := defaultMessagePageSize
	if value := query.Get("limit"); value != "" {
		parsed, err := strconv.Atoi(value)
		if err != nil || parsed < 1 || parsed > maxMessagePageSize {
			writeError(w, http.StatusBadRequest, "invalid_message_page")
			return
		}
		limit = parsed
	}
	maxSequence := int64(math.MaxInt64)
	if value := query.Get("before"); value != "" {
		before, err := strconv.ParseInt(value, 10, 64)
		if err != nil || before < 1 {
			writeError(w, http.StatusBadRequest, "invalid_message_page")
			return
		}
		maxSequence = before - 1
	}
	var messages []channelMessage
	err := s.store.withTextChannel(ctx, channelID, profile.ID, false, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT id::text, author_id::text, author_name, body, created_at, sequence
			FROM messages WHERE channel_id = $1 AND sequence <= $2
			ORDER BY sequence DESC LIMIT $3
		`, channelID, maxSequence, limit+1)
		if err != nil {
			return err
		}
		messages, err = pgx.CollectRows(rows, pgx.RowToStructByPos[channelMessage])
		return err
	})
	if writeCommunityError(w, "list messages", err) {
		return
	}
	nextBefore := ""
	if len(messages) > limit {
		messages = messages[:limit]
		nextBefore = strconv.FormatInt(messages[limit-1].Sequence, 10)
	}
	slices.Reverse(messages)
	writeJSON(w, http.StatusOK, struct {
		Messages   []channelMessage `json:"messages"`
		NextBefore string           `json:"nextBefore"`
	}{messages, nextBefore})
}

func (s communityServer) createMessage(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	channelID := resourceID(w, r, "channelID")
	if !channelID.Valid {
		return
	}
	var input messageInput
	if !decodeBodyWithLimit(w, r, &input, maxMessageRequestBytes) || !input.valid() {
		writeError(w, http.StatusBadRequest, "invalid_message")
		return
	}
	message := channelMessage{AuthorID: profile.ID, AuthorName: profile.DisplayName, Text: input.Text}
	status := http.StatusOK
	err := s.store.withTextChannel(ctx, channelID, profile.ID, true, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `
			SELECT id::text, author_name, body, created_at
			FROM messages WHERE channel_id = $1 AND author_id = $2::text::uuid AND client_message_id = $3
		`, channelID, profile.ID, input.ClientMessageID).Scan(&message.ID, &message.AuthorName, &message.Text, &message.CreatedAt)
		if !errors.Is(err, pgx.ErrNoRows) {
			return err
		}

		// The channel lock serializes both retried sends and event sequence assignment.
		err = tx.QueryRow(ctx, `
			WITH next_event AS (
				UPDATE channels SET last_event_sequence = last_event_sequence + 1 WHERE id = $1
				RETURNING last_event_sequence
			)
			INSERT INTO messages (channel_id, author_id, author_name, client_message_id, body, sequence)
			SELECT $1, $2::text::uuid, $3, $4, $5, last_event_sequence FROM next_event
			RETURNING id::text, created_at, sequence
		`, channelID, profile.ID, profile.DisplayName, input.ClientMessageID, input.Text).Scan(&message.ID, &message.CreatedAt, &message.Sequence)
		if err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `
			INSERT INTO channel_events (channel_id, sequence, event_type, message_id)
			VALUES ($1, $2, 'message_created', $3::text::uuid)
		`, channelID, message.Sequence, message.ID)
		status = http.StatusCreated
		return err
	})
	if !writeCommunityError(w, "create message", err) {
		writeJSON(w, status, message)
	}
}

func (s postgresStore) withTextChannel(ctx context.Context, channelID pgtype.UUID, userID string, write bool, action func(pgx.Tx) error) error {
	lock := "FOR KEY SHARE OF c, m"
	if write {
		lock = "FOR NO KEY UPDATE OF c FOR KEY SHARE OF m"
	}
	return pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		var found int
		err := tx.QueryRow(ctx, `
			SELECT 1 FROM channels c JOIN memberships m ON m.community_id = c.community_id
			WHERE c.id = $1 AND c.type = 'text' AND m.user_id = $2::text::uuid
		`+lock, channelID, userID).Scan(&found)
		if err != nil {
			return err
		}
		return action(tx)
	})
}
