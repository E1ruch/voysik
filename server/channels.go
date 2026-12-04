package main

import (
	"context"
	"net/http"
	"strings"

	"github.com/jackc/pgx/v5"
)

type channel struct {
	ID   string `json:"id"`
	Name string `json:"name"`
	Type string `json:"type"`
}

func (s communityServer) createChannel(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	communityID := resourceID(w, r, "communityID")
	if !communityID.Valid {
		return
	}
	var input struct {
		Name string `json:"name"`
		Type string `json:"type"`
	}
	if !decodeBody(w, r, &input) {
		writeError(w, http.StatusBadRequest, "invalid_channel")
		return
	}
	input.Name = strings.TrimSpace(input.Name)
	if !validDisplayName(input.Name) || (input.Type != "text" && input.Type != "voice") {
		writeError(w, http.StatusBadRequest, "invalid_channel")
		return
	}
	var created channel
	err := s.store.withMembership(ctx, communityID, profile.ID, true, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			INSERT INTO channels (community_id, name, type) VALUES ($1, $2, $3)
			RETURNING id::text, name, type
		`, communityID, input.Name, input.Type).Scan(&created.ID, &created.Name, &created.Type)
	})
	if !writeCommunityError(w, "create channel", err) {
		writeJSON(w, http.StatusCreated, created)
	}
}

func (s communityServer) listChannels(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	communityID := resourceID(w, r, "communityID")
	if !communityID.Valid {
		return
	}
	var channels []channel
	err := s.store.withMembership(ctx, communityID, profile.ID, false, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT id::text, name, type FROM channels WHERE community_id = $1 ORDER BY created_at, id
		`, communityID)
		if err != nil {
			return err
		}
		channels, err = pgx.CollectRows(rows, pgx.RowToStructByPos[channel])
		return err
	})
	if !writeCommunityError(w, "list channels", err) {
		writeJSON(w, http.StatusOK, channels)
	}
}

func (s communityServer) renameChannel(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	communityID := resourceID(w, r, "communityID")
	if !communityID.Valid {
		return
	}
	channelID := resourceID(w, r, "channelID")
	if !channelID.Valid {
		return
	}
	var input struct {
		Name string `json:"name"`
	}
	if !decodeBody(w, r, &input) {
		writeError(w, http.StatusBadRequest, "invalid_channel")
		return
	}
	name := strings.TrimSpace(input.Name)
	if !validDisplayName(name) {
		writeError(w, http.StatusBadRequest, "invalid_channel")
		return
	}
	var renamed channel
	err := s.store.withMembership(ctx, communityID, profile.ID, true, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			UPDATE channels SET name = $3 WHERE community_id = $1 AND id = $2
			RETURNING id::text, name, type
		`, communityID, channelID, name).Scan(&renamed.ID, &renamed.Name, &renamed.Type)
	})
	if !writeCommunityError(w, "rename channel", err) {
		writeJSON(w, http.StatusOK, renamed)
	}
}

func (s communityServer) deleteChannel(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	communityID := resourceID(w, r, "communityID")
	if !communityID.Valid {
		return
	}
	channelID := resourceID(w, r, "channelID")
	if !channelID.Valid {
		return
	}
	err := s.store.withMembership(ctx, communityID, profile.ID, true, func(tx pgx.Tx) error {
		result, err := tx.Exec(ctx, "DELETE FROM channels WHERE community_id = $1 AND id = $2", communityID, channelID)
		if err == nil && result.RowsAffected() == 0 {
			return errCommunityNotFound
		}
		return err
	})
	if !writeCommunityError(w, "delete channel", err) {
		w.WriteHeader(http.StatusNoContent)
	}
}

func (s communityServer) joinVoiceChannel(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	channelID := resourceID(w, r, "channelID")
	if !channelID.Valid {
		return
	}
	var selected room
	err := s.store.pool.QueryRow(ctx, `
		SELECT c.id::text, c.name FROM channels c
		JOIN memberships m ON m.community_id = c.community_id
		WHERE c.id = $1 AND c.type = 'voice' AND m.user_id = $2::text::uuid
	`, channelID, profile.ID).Scan(&selected.ID, &selected.Name)
	if !writeCommunityError(w, "lookup voice channel membership", err) {
		writeVoiceJoin(w, s.tokens, selected, profile.ID, profile.DisplayName)
	}
}
