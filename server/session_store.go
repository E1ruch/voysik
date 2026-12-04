package main

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"log/slog"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

const accessTTL = 10 * time.Minute

var errSessionExpired = errors.New("account session expired")

var sessionEncoding = base64.RawURLEncoding.Strict()

type sessionTokens struct {
	AccessToken  string `json:"accessToken"`
	RefreshToken string `json:"refreshToken"`
	ExpiresIn    int    `json:"expiresIn"`
}

type refreshInput struct {
	RefreshToken string `json:"refreshToken"`
}

func makeSessionTokens() sessionTokens {
	token := func() string {
		raw := make([]byte, 32)
		rand.Read(raw)
		return sessionEncoding.EncodeToString(raw)
	}
	return sessionTokens{AccessToken: token(), RefreshToken: token(), ExpiresIn: int(accessTTL.Seconds())}
}

func validSessionToken(token string) bool {
	if len(token) != sessionEncoding.EncodedLen(32) {
		return false
	}
	value, err := sessionEncoding.DecodeString(token)
	return err == nil && len(value) == 32
}

func tokenHash(token string) []byte {
	digest := sha256.Sum256([]byte(token))
	return digest[:]
}

func (s postgresStore) seedDevelopmentAccount(ctx context.Context, password, profileID string) error {
	const email = "player@example.test"
	const exists = "SELECT EXISTS(SELECT 1 FROM password_accounts WHERE email = $1)"
	var seeded bool
	if err := s.pool.QueryRow(ctx, exists, email).Scan(&seeded); err != nil || seeded {
		return err
	}
	_, err := s.createPasswordAccount(ctx, email, password, profileID)
	if err != nil {
		// Another API instance can provision this fixture between the lookup and insert.
		if lookupErr := s.pool.QueryRow(ctx, exists, email).Scan(&seeded); lookupErr == nil && seeded {
			return nil
		}
	}
	return err
}

func (s postgresStore) createPasswordAccount(ctx context.Context, email, password, profileID string) (string, error) {
	salt := passwordSalt()
	digest := passwordDigest(password, salt)
	userID := profileID
	err := pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		if userID == "" {
			if err := tx.QueryRow(ctx, "INSERT INTO users DEFAULT VALUES RETURNING id::text").Scan(&userID); err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, "INSERT INTO profiles (user_id, display_name) VALUES ($1::text::uuid, 'Игрок')", userID); err != nil {
				return err
			}
		}
		_, err := tx.Exec(ctx, "INSERT INTO password_accounts (user_id, email, salt, digest) VALUES ($1::text::uuid, $2, $3, $4)",
			userID, email, salt, digest)
		return err
	})
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23505" && pgErr.ConstraintName == "password_accounts_email_key" {
		return "", errEmailTaken
	}
	return userID, err
}

func (s postgresStore) newSession(ctx context.Context, userID string) (sessionTokens, error) {
	tokens := makeSessionTokens()
	_, err := s.pool.Exec(ctx, `
		INSERT INTO account_sessions (user_id, access_hash, refresh_hash, access_expires_at, expires_at)
		VALUES ($1::text::uuid, $2, $3, now() + $4::integer * interval '1 second', now() + interval '30 days')
	`, userID, tokenHash(tokens.AccessToken), tokenHash(tokens.RefreshToken), tokens.ExpiresIn)
	return tokens, err
}

func (s *accountServer) refresh(w http.ResponseWriter, r *http.Request) {
	var input refreshInput
	if !decodeBody(w, r, &input) || !validSessionToken(input.RefreshToken) {
		denyAccount(w)
		return
	}
	tokens := makeSessionTokens()
	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	result, err := s.store.pool.Exec(ctx, `
		UPDATE account_sessions SET access_hash = $2, refresh_hash = $3,
		    access_expires_at = now() + $4::integer * interval '1 second'
		WHERE refresh_hash = $1 AND expires_at > now()
	`, tokenHash(input.RefreshToken), tokenHash(tokens.AccessToken), tokenHash(tokens.RefreshToken), tokens.ExpiresIn)
	if err != nil {
		slog.Error("refresh account session", "error", err)
		writeError(w, http.StatusServiceUnavailable, "account_unavailable")
	} else if result.RowsAffected() == 0 {
		denyAccount(w)
	} else {
		writeJSON(w, http.StatusOK, tokens)
	}
}

func (s *accountServer) signOut(w http.ResponseWriter, r *http.Request) {
	var input refreshInput
	if !decodeBody(w, r, &input) || !validSessionToken(input.RefreshToken) {
		denyAccount(w)
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	if _, err := s.store.pool.Exec(ctx, "DELETE FROM account_sessions WHERE refresh_hash = $1", tokenHash(input.RefreshToken)); err != nil {
		slog.Error("revoke account session", "error", err)
		writeError(w, http.StatusServiceUnavailable, "account_unavailable")
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
