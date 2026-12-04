package main

import (
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

func TestJoinScopesTokenToInvitedRoom(t *testing.T) {
	issuer, err := newTokenIssuer("ws://127.0.0.1:7880", "test-key", strings.Repeat("x", 32))
	if err != nil {
		t.Fatal(err)
	}
	server := apiServer{
		tokens: issuer,
		findRoom: func(_ context.Context, hash [sha256.Size]byte) (room, error) {
			if hash != sha256.Sum256([]byte("valid-code")) {
				return room{}, errInvitation
			}
			return room{ID: "test-room", Name: "Тест"}, nil
		},
	}
	handler := server.routes()
	for _, test := range []struct {
		name string
		body string
		want int
	}{
		{"wrong invitation", `{"inviteCode":"wrong-code","displayName":"Игрок"}`, 403},
		{"room override", `{"inviteCode":"valid-code","displayName":"Игрок","room":"different"}`, 400},
		{"extra JSON", `{"inviteCode":"valid-code","displayName":"Игрок"}{}`, 400},
		{"empty name", `{"inviteCode":"valid-code","displayName":" "}`, 400},
	} {
		t.Run(test.name, func(t *testing.T) {
			result := httptest.NewRecorder()
			handler.ServeHTTP(result, httptest.NewRequest("POST", "/v1/voice/join", strings.NewReader(test.body)))
			if result.Code != test.want {
				t.Fatalf("status %d, want %d", result.Code, test.want)
			}
		})
	}

	var previousIdentity string
	for range 2 {
		result := httptest.NewRecorder()
		request := httptest.NewRequest("POST", "/v1/voice/join",
			strings.NewReader(`{"inviteCode":"valid-code","displayName":" Игрок "}`))
		handler.ServeHTTP(result, request)
		if result.Code != http.StatusOK || result.Header().Get("Cache-Control") != "no-store" {
			t.Fatalf("unexpected join response: %d %v", result.Code, result.Header())
		}
		var response joinResponse
		if err := json.Unmarshal(result.Body.Bytes(), &response); err != nil {
			t.Fatal(err)
		}
		if response.Room.ID != "test-room" || response.LiveKitURL != issuer.url {
			t.Fatalf("unexpected room or endpoint: %+v", response.Room)
		}
		var claims voiceClaims
		_, err := jwt.ParseWithClaims(response.AccessToken, &claims, func(*jwt.Token) (any, error) {
			return issuer.secret, nil
		}, jwt.WithValidMethods([]string{"HS256"}), jwt.WithIssuer(issuer.key), jwt.WithExpirationRequired())
		if err != nil {
			t.Fatal(err)
		}
		if claims.Subject == "" || claims.Subject == previousIdentity || claims.Name != "Игрок" {
			t.Fatal("join must assign a unique identity and trimmed display name")
		}
		previousIdentity = claims.Subject
		if claims.NotBefore == nil || claims.ExpiresAt.Sub(claims.NotBefore.Time) != 5*time.Minute {
			t.Fatal("unexpected token lifetime")
		}
		grant := claims.Video
		if grant.Room != "test-room" || !grant.RoomJoin || !grant.CanPublish || !grant.CanSubscribe ||
			grant.CanPublishData || len(grant.CanPublishSources) != 1 || grant.CanPublishSources[0] != "microphone" {
			t.Fatalf("unexpected grant: %+v", grant)
		}
	}
}

func TestReadinessReportsDatabaseFailure(t *testing.T) {
	server := apiServer{ready: func(context.Context) error { return errors.New("unavailable") }}
	handler := server.routes()
	for _, check := range []struct {
		path string
		want int
	}{{"/healthz", http.StatusOK}, {"/readyz", http.StatusServiceUnavailable}} {
		result := httptest.NewRecorder()
		handler.ServeHTTP(result, httptest.NewRequest("GET", check.path, nil))
		if result.Code != check.want {
			t.Fatalf("%s: status %d, want %d", check.path, result.Code, check.want)
		}
	}
}
