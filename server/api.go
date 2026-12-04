package main

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

var errInvitation = errors.New("invalid or expired invitation")

type room struct {
	ID   string `json:"id"`
	Name string `json:"name"`
}

type joinRequest struct {
	InviteCode  string `json:"inviteCode"`
	DisplayName string `json:"displayName"`
}

type joinResponse struct {
	Room        room   `json:"room"`
	LiveKitURL  string `json:"livekitUrl"`
	AccessToken string `json:"accessToken"`
}

type apiServer struct {
	findRoom func(context.Context, [sha256.Size]byte) (room, error)
	ready    func(context.Context) error
	tokens   tokenIssuer
	accounts *accountServer
}

func (s *apiServer) routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
	})
	mux.HandleFunc("GET /readyz", s.readiness)
	if s.findRoom != nil {
		mux.HandleFunc("POST /v1/voice/join", s.join)
	}
	if s.accounts != nil {
		s.accounts.register(mux)
		communityServer{store: s.accounts.store, tokens: s.tokens}.register(mux, s.accounts)
	}
	return mux
}

func (s *apiServer) readiness(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	if err := s.ready(ctx); err != nil {
		writeJSON(w, http.StatusServiceUnavailable, map[string]string{"error": "database_unavailable"})
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "ready"})
}

func (s *apiServer) join(w http.ResponseWriter, r *http.Request) {
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096))
	decoder.DisallowUnknownFields()
	var request joinRequest
	if err := decoder.Decode(&request); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request"})
		return
	}
	request.InviteCode = strings.TrimSpace(request.InviteCode)
	request.DisplayName = strings.TrimSpace(request.DisplayName)
	if decoder.Decode(new(any)) != io.EOF ||
		request.InviteCode == "" || len(request.InviteCode) > 160 ||
		request.DisplayName == "" || utf8.RuneCountInString(request.DisplayName) > 40 ||
		strings.ContainsFunc(request.DisplayName, unicode.IsControl) {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request"})
		return
	}

	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	selectedRoom, err := s.findRoom(ctx, sha256.Sum256([]byte(request.InviteCode)))
	if errors.Is(err, errInvitation) {
		writeJSON(w, http.StatusForbidden, map[string]string{"error": "invalid_invitation"})
		return
	}
	if err != nil {
		slog.Error("find invited room", "error", err)
		writeJSON(w, http.StatusServiceUnavailable, map[string]string{"error": "database_unavailable"})
		return
	}

	writeVoiceJoin(w, s.tokens, selectedRoom, "guest-"+rand.Text(), request.DisplayName)
}

func writeVoiceJoin(w http.ResponseWriter, issuer tokenIssuer, selectedRoom room, identity, displayName string) {
	token, err := issuer.issue(selectedRoom.ID, identity, displayName, time.Now())
	if err != nil {
		slog.Error("sign voice token", "error", err)
		writeJSON(w, http.StatusInternalServerError, map[string]string{"error": "token_unavailable"})
		return
	}
	writeJSON(w, http.StatusOK, joinResponse{
		Room: selectedRoom, LiveKitURL: issuer.url, AccessToken: token,
	})
}

func writeJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(value); err != nil {
		slog.Debug("write HTTP response", "error", err)
	}
}
