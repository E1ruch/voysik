package main

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"encoding/json"
	"errors"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/mail"
	"strings"
	"sync"
	"time"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
	"golang.org/x/crypto/argon2"
)

var errEmailTaken = errors.New("email already registered")

type passwordInput struct {
	Email    string `json:"email"`
	Password string `json:"password"`
}

func passwordDigest(password string, salt []byte) []byte {
	return argon2.IDKey([]byte(password), salt, 2, 19*1024, 1, 32)
}

func passwordSalt() []byte {
	salt := make([]byte, 16)
	rand.Read(salt)
	return salt
}

func normalizeEmail(raw string) string {
	email := strings.ToLower(strings.TrimSpace(raw))
	parsed, err := mail.ParseAddress(email)
	if err != nil || len(email) > 254 || parsed.Address != email {
		return ""
	}
	return email
}

func validNewPassword(value string) bool {
	n := utf8.RuneCountInString(value)
	return n >= 15 && n <= 128
}

func decodeBody(w http.ResponseWriter, r *http.Request, target any) bool {
	return decodeBodyWithLimit(w, r, target, 4096)
}

func decodeBodyWithLimit(w http.ResponseWriter, r *http.Request, target any, limit int64) bool {
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, limit))
	decoder.DisallowUnknownFields()
	return decoder.Decode(target) == nil && decoder.Decode(new(any)) == io.EOF
}

func writeError(w http.ResponseWriter, status int, code string) {
	writeJSON(w, status, map[string]string{"error": code})
}

func (s *accountServer) passwordAccess(w http.ResponseWriter, r *http.Request) {
	signup := r.URL.Path == "/v1/account/register"
	if signup && !s.registrationOpen {
		writeError(w, http.StatusForbidden, "registration_closed")
		return
	}
	var input passwordInput
	if !decodeBody(w, r, &input) {
		writeError(w, http.StatusBadRequest, "invalid_credentials")
		return
	}
	email := normalizeEmail(input.Email)
	if email == "" || input.Password == "" || utf8.RuneCountInString(input.Password) > 128 ||
		(signup && !validNewPassword(input.Password)) {
		writeError(w, http.StatusBadRequest, "invalid_credentials")
		return
	}
	ip, _, _ := net.SplitHostPort(r.RemoteAddr)
	if !s.attempts.allow(ip, time.Now()) {
		w.Header().Set("Retry-After", "60")
		writeError(w, http.StatusTooManyRequests, "try_later")
		return
	}
	select {
	case s.passwordSlots <- struct{}{}:
		defer func() { <-s.passwordSlots }()
	default:
		writeError(w, http.StatusTooManyRequests, "try_later")
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 5*time.Second)
	defer cancel()

	var userID string
	var err error
	if signup {
		userID, err = s.store.createPasswordAccount(ctx, email, input.Password, "")
	} else {
		var salt, digest []byte
		err = s.store.pool.QueryRow(ctx, "SELECT user_id::text, salt, digest FROM password_accounts WHERE email = $1", email).
			Scan(&userID, &salt, &digest)
		if err == nil || errors.Is(err, pgx.ErrNoRows) {
			if salt == nil {
				salt = make([]byte, 16)
				digest = make([]byte, 32)
			}
			verified := subtle.ConstantTimeCompare(passwordDigest(input.Password, salt), digest) == 1
			if err != nil || !verified {
				writeError(w, http.StatusUnauthorized, "invalid_credentials")
				return
			}
		}
	}
	if errors.Is(err, errEmailTaken) {
		writeError(w, http.StatusConflict, "email_taken")
		return
	}
	if err == nil {
		var tokens sessionTokens
		tokens, err = s.store.newSession(ctx, userID)
		if err == nil {
			writeJSON(w, http.StatusOK, tokens)
			return
		}
	}
	slog.Error("sign in to account", "error", err)
	writeError(w, http.StatusServiceUnavailable, "account_unavailable")
}

type attemptWindow struct {
	count int
	until time.Time
}

type attemptLimiter struct {
	mu      sync.Mutex
	entries map[string]attemptWindow
	sweepAt time.Time
}

func (l *attemptLimiter) allow(ip string, now time.Time) bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	if l.entries == nil {
		l.entries = make(map[string]attemptWindow)
	}
	if !now.Before(l.sweepAt) {
		for peer, entry := range l.entries {
			if !now.Before(entry.until) {
				delete(l.entries, peer)
			}
		}
		l.sweepAt = now.Add(time.Minute)
	}
	window := l.entries[ip]
	if !now.Before(window.until) {
		if window.count == 0 && len(l.entries) >= 4096 {
			return false
		}
		window = attemptWindow{until: now.Add(time.Minute)}
	}
	if window.count >= 20 {
		return false
	}
	window.count++
	l.entries[ip] = window
	return true
}
