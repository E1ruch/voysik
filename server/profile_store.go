package main

import (
	"context"
	"errors"
	"regexp"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

var profileHandle = regexp.MustCompile(`^[a-z0-9_]{3,24}$`)

func readProfile(row pgx.Row) (playerProfile, error) {
	var profile playerProfile
	err := row.Scan(&profile.ID, &profile.DisplayName, &profile.Handle, &profile.Bio, &profile.Version)
	return profile, err
}

func (s postgresStore) profileForAccess(ctx context.Context, token string) (playerProfile, error) {
	var profile playerProfile
	err := s.pool.QueryRow(ctx, `
		SELECT p.user_id::text, p.display_name, COALESCE(p.handle, ''), p.bio, a.email, p.version
		FROM account_sessions s
		JOIN password_accounts a USING (user_id)
		JOIN profiles p USING (user_id)
		WHERE s.access_hash = $1 AND s.access_expires_at > now() AND s.expires_at > now()
	`, tokenHash(token)).Scan(&profile.ID, &profile.DisplayName, &profile.Handle, &profile.Bio, &profile.Email, &profile.Version)
	if errors.Is(err, pgx.ErrNoRows) {
		return playerProfile{}, errSessionExpired
	}
	return profile, err
}

func (s postgresStore) updateProfile(ctx context.Context, userID string, patch profilePatch) (playerProfile, error) {
	profile, err := readProfile(s.pool.QueryRow(ctx, `
		UPDATE profiles SET
		    display_name = COALESCE($3::text, display_name),
		    handle = CASE WHEN $4::text IS NULL THEN handle ELSE NULLIF($4, '') END,
		    bio = COALESCE($5::text, bio),
		    version = version + 1,
		    updated_at = now()
		WHERE user_id = $1::text::uuid AND version = $2
		RETURNING user_id::text, display_name, COALESCE(handle, ''), bio, version
	`, userID, patch.Version, patch.DisplayName, patch.Handle, patch.Bio))
	if errors.Is(err, pgx.ErrNoRows) {
		return playerProfile{}, errProfileConflict
	}
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23505" && pgErr.ConstraintName == "profiles_handle_key" {
		return playerProfile{}, errHandleTaken
	}
	return profile, err
}
