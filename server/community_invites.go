package main

import (
	"context"
	"crypto/rand"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

type communityInvite struct {
	ID        string    `json:"id"`
	Code      string    `json:"code"`
	ExpiresAt time.Time `json:"expiresAt"`
	MaxUses   int       `json:"maxUses"`
}

func (s communityServer) createInvite(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	communityID := resourceID(w, r, "communityID")
	if !communityID.Valid {
		return
	}
	const day = 24 * 60 * 60
	input := &struct {
		ExpiresIn int `json:"expiresIn"`
		MaxUses   int `json:"maxUses"`
	}{ExpiresIn: 7 * day, MaxUses: 1}
	if !decodeBody(w, r, &input) || input == nil ||
		input.ExpiresIn < 1 || input.ExpiresIn > 30*day || input.MaxUses < 1 || input.MaxUses > 1000 {
		writeError(w, http.StatusBadRequest, "invalid_invite")
		return
	}
	invite := communityInvite{Code: rand.Text(), MaxUses: input.MaxUses}
	err := s.store.withMembership(ctx, communityID, profile.ID, true, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			INSERT INTO community_invites (community_id, code_hash, expires_at, max_uses)
			VALUES ($1, $2, now() + $3::integer * interval '1 second', $4)
			RETURNING id::text, expires_at
		`, communityID, tokenHash(invite.Code), input.ExpiresIn, input.MaxUses).Scan(&invite.ID, &invite.ExpiresAt)
	})
	if !writeCommunityError(w, "create community invite", err) {
		writeJSON(w, http.StatusCreated, invite)
	}
}

func (s communityServer) revokeInvite(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	communityID := resourceID(w, r, "communityID")
	if !communityID.Valid {
		return
	}
	inviteID := resourceID(w, r, "inviteID")
	if !inviteID.Valid {
		return
	}
	err := s.store.withMembership(ctx, communityID, profile.ID, true, func(tx pgx.Tx) error {
		result, err := tx.Exec(ctx, `
			UPDATE community_invites SET revoked_at = COALESCE(revoked_at, now())
			WHERE community_id = $1 AND id = $2
		`, communityID, inviteID)
		if err == nil && result.RowsAffected() == 0 {
			return errCommunityNotFound
		}
		return err
	})
	if !writeCommunityError(w, "revoke community invite", err) {
		w.WriteHeader(http.StatusNoContent)
	}
}

func (s communityServer) acceptInvite(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	var input struct {
		Code string `json:"code"`
	}
	if !decodeBody(w, r, &input) {
		writeError(w, http.StatusBadRequest, "invalid_invite")
		return
	}
	code := strings.TrimSpace(input.Code)
	if code == "" || len(code) > 160 {
		writeError(w, http.StatusBadRequest, "invalid_invite")
		return
	}
	joined, err := s.store.acceptCommunityInvite(ctx, profile.ID, tokenHash(code))
	if !writeCommunityError(w, "accept community invite", err) {
		writeJSON(w, http.StatusOK, joined)
	}
}

func (s postgresStore) acceptCommunityInvite(ctx context.Context, userID string, hash []byte) (community, error) {
	var joined community
	err := pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `
			SELECT c.id::text, c.name FROM community_invites i
			JOIN communities c ON c.id = i.community_id
			WHERE i.code_hash = $1 FOR UPDATE OF i
		`, hash).Scan(&joined.ID, &joined.Name)
		if errors.Is(err, pgx.ErrNoRows) {
			return errInvitation
		}
		if err != nil {
			return err
		}
		// Different invites can race for the same membership. Count only the insert that wins.
		err = tx.QueryRow(ctx, `
			INSERT INTO memberships (community_id, user_id, role) VALUES ($1::text::uuid, $2::text::uuid, 'member')
			ON CONFLICT (community_id, user_id) DO NOTHING RETURNING role
		`, joined.ID, userID).Scan(&joined.Role)
		if errors.Is(err, pgx.ErrNoRows) {
			return tx.QueryRow(ctx, `
				SELECT role FROM memberships WHERE community_id = $1::text::uuid AND user_id = $2::text::uuid
			`, joined.ID, userID).Scan(&joined.Role)
		}
		if err != nil {
			return err
		}
		result, err := tx.Exec(ctx, `
			UPDATE community_invites SET uses = uses + 1
			WHERE code_hash = $1 AND revoked_at IS NULL AND expires_at > clock_timestamp() AND uses < max_uses
		`, hash)
		if err == nil && result.RowsAffected() == 0 {
			return errInvitation
		}
		return err
	})
	return joined, err
}
