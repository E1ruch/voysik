package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"strings"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
)

var (
	errCommunityNotFound  = errors.New("community resource not found")
	errCommunityForbidden = errors.New("community action forbidden")
)

type community struct {
	ID   string `json:"id"`
	Name string `json:"name"`
	Role string `json:"role"`
}

type communityServer struct {
	store  postgresStore
	tokens tokenIssuer
}

func (s communityServer) register(mux *http.ServeMux, accounts *accountServer) {
	auth := func(path string, handler func(context.Context, http.ResponseWriter, *http.Request, playerProfile)) {
		mux.HandleFunc(path, accounts.withProfile("community_unavailable", handler))
	}
	auth("POST /v1/communities", s.create)
	auth("GET /v1/communities", s.list)
	auth("POST /v1/communities/{communityID}/invites", s.createInvite)
	auth("DELETE /v1/communities/{communityID}/invites/{inviteID}", s.revokeInvite)
	auth("POST /v1/invites/accept", s.acceptInvite)
	auth("POST /v1/communities/{communityID}/channels", s.createChannel)
	auth("GET /v1/communities/{communityID}/channels", s.listChannels)
	auth("PATCH /v1/communities/{communityID}/channels/{channelID}", s.renameChannel)
	auth("DELETE /v1/communities/{communityID}/channels/{channelID}", s.deleteChannel)
	auth("GET /v1/channels/{channelID}/messages", s.listMessages)
	auth("POST /v1/channels/{channelID}/messages", s.createMessage)
	auth("POST /v1/channels/{channelID}/voice/join", s.joinVoiceChannel)
}

func (s communityServer) create(ctx context.Context, w http.ResponseWriter, r *http.Request, profile playerProfile) {
	var input struct {
		Name string `json:"name"`
	}
	if !decodeBody(w, r, &input) {
		writeError(w, http.StatusBadRequest, "invalid_community")
		return
	}
	name := strings.TrimSpace(input.Name)
	if !validDisplayName(name) {
		writeError(w, http.StatusBadRequest, "invalid_community")
		return
	}
	created, err := s.store.createCommunity(ctx, profile.ID, name)
	if !writeCommunityError(w, "create community", err) {
		writeJSON(w, http.StatusCreated, created)
	}
}

func (s communityServer) list(ctx context.Context, w http.ResponseWriter, _ *http.Request, profile playerProfile) {
	communities, err := s.store.listCommunities(ctx, profile.ID)
	if !writeCommunityError(w, "list communities", err) {
		writeJSON(w, http.StatusOK, communities)
	}
}

func resourceID(w http.ResponseWriter, r *http.Request, key string) pgtype.UUID {
	var id pgtype.UUID
	value := r.PathValue(key)
	if err := id.Scan(value); err != nil || !strings.EqualFold(id.String(), value) {
		writeError(w, http.StatusNotFound, "not_found")
		return pgtype.UUID{}
	}
	return id
}

func writeCommunityError(w http.ResponseWriter, operation string, err error) bool {
	switch {
	case err == nil:
		return false
	case errors.Is(err, errCommunityNotFound), errors.Is(err, pgx.ErrNoRows):
		writeError(w, http.StatusNotFound, "not_found")
	case errors.Is(err, errCommunityForbidden):
		writeError(w, http.StatusForbidden, "community_forbidden")
	case errors.Is(err, errInvitation):
		writeError(w, http.StatusForbidden, "invalid_invitation")
	default:
		slog.Error(operation, "error", err)
		writeError(w, http.StatusServiceUnavailable, "community_unavailable")
	}
	return true
}
