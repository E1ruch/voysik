package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

var (
	errProfileConflict = errors.New("profile version conflict")
	errHandleTaken     = errors.New("handle already in use")
)

type playerProfile struct {
	ID          string `json:"id"`
	DisplayName string `json:"displayName"`
	Handle      string `json:"handle"`
	Bio         string `json:"bio"`
	Email       string `json:"email"`
	Version     int64  `json:"version"`
}

type profilePatch struct {
	DisplayName *string `json:"displayName"`
	Handle      *string `json:"handle"`
	Bio         *string `json:"bio"`
	Version     int64   `json:"version"`
}

type accountServer struct {
	store            postgresStore
	registrationOpen bool
	passwordSlots    chan struct{}
	attempts         attemptLimiter
}

func (s *accountServer) register(mux *http.ServeMux) {
	mux.HandleFunc("GET /v1/account/config", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, map[string]bool{"registrationOpen": s.registrationOpen})
	})
	mux.HandleFunc("POST /v1/account/sign-in", s.passwordAccess)
	mux.HandleFunc("POST /v1/account/register", s.passwordAccess)
	mux.HandleFunc("POST /v1/account/refresh", s.refresh)
	mux.HandleFunc("POST /v1/account/sign-out", s.signOut)
	mux.HandleFunc("GET /v1/me", s.withProfile("profile_unavailable", s.me))
	mux.HandleFunc("PATCH /v1/me", s.withProfile("profile_unavailable", s.me))
}

func (s *accountServer) withProfile(unavailable string, handle func(context.Context, http.ResponseWriter, *http.Request, playerProfile)) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		header := strings.Fields(r.Header.Get("Authorization"))
		if len(header) != 2 || !strings.EqualFold(header[0], "Bearer") || !validSessionToken(header[1]) {
			denyAccount(w)
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
		defer cancel()
		profile, err := s.store.profileForAccess(ctx, header[1])
		switch {
		case errors.Is(err, errSessionExpired):
			denyAccount(w)
		case err != nil:
			slog.Error("load account session", "error", err)
			writeError(w, http.StatusServiceUnavailable, unavailable)
		default:
			handle(ctx, w, r, profile)
		}
	}
}

func (s *accountServer) me(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	var err error
	if r.Method == http.MethodPatch {
		var patch profilePatch
		if !decodeBody(w, r, &patch) || !patch.normalize() {
			writeError(w, http.StatusBadRequest, "invalid_profile")
			return
		}
		email := profile.Email
		profile, err = s.store.updateProfile(ctx, profile.ID, patch)
		profile.Email = email
	}
	switch {
	case errors.Is(err, errProfileConflict):
		writeError(w, http.StatusConflict, "profile_conflict")
	case errors.Is(err, errHandleTaken):
		writeError(w, http.StatusConflict, "handle_taken")
	case err != nil:
		slog.Error("save player profile", "error", err)
		writeError(w, http.StatusServiceUnavailable, "profile_unavailable")
	default:
		writeJSON(w, http.StatusOK, profile)
	}
}

func denyAccount(w http.ResponseWriter) {
	w.Header().Set("WWW-Authenticate", "Bearer")
	writeError(w, http.StatusUnauthorized, "authentication_required")
}

func validDisplayName(name string) bool {
	return name != "" && utf8.RuneCountInString(name) <= 40 && !strings.ContainsFunc(name, unicode.IsControl)
}

func (p *profilePatch) normalize() bool {
	if p.Version < 1 || (p.DisplayName == nil && p.Handle == nil && p.Bio == nil) {
		return false
	}
	if p.DisplayName != nil {
		*p.DisplayName = strings.TrimSpace(*p.DisplayName)
		if !validDisplayName(*p.DisplayName) {
			return false
		}
	}
	if p.Handle != nil {
		*p.Handle = strings.ToLower(strings.TrimPrefix(strings.TrimSpace(*p.Handle), "@"))
		if *p.Handle != "" && !profileHandle.MatchString(*p.Handle) {
			return false
		}
	}
	if p.Bio != nil {
		*p.Bio = strings.TrimSpace(*p.Bio)
		if utf8.RuneCountInString(*p.Bio) > 160 || strings.ContainsFunc(*p.Bio, unicode.IsControl) {
			return false
		}
	}
	return true
}
