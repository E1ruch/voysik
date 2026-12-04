package main

import (
	"errors"
	"net/url"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const joinTokenTTL = 5 * time.Minute

type tokenIssuer struct {
	url    string
	key    string
	secret []byte
}

type voiceGrant struct {
	Room              string   `json:"room"`
	RoomJoin          bool     `json:"roomJoin"`
	CanPublish        bool     `json:"canPublish"`
	CanPublishSources []string `json:"canPublishSources"`
	CanSubscribe      bool     `json:"canSubscribe"`
	CanPublishData    bool     `json:"canPublishData"`
}

type voiceClaims struct {
	jwt.RegisteredClaims
	Name  string     `json:"name"`
	Video voiceGrant `json:"video"`
}

func newTokenIssuer(rawURL, key, secret string) (tokenIssuer, error) {
	endpoint, err := url.Parse(rawURL)
	if err != nil || (endpoint.Scheme != "ws" && endpoint.Scheme != "wss") ||
		endpoint.Hostname() == "" || endpoint.User != nil || endpoint.Fragment != "" {
		return tokenIssuer{}, errors.New("VOYSIK_LIVEKIT_URL must be a ws or wss endpoint")
	}
	if key == "" || len(secret) < 32 {
		return tokenIssuer{}, errors.New("LiveKit needs an API key and a secret of at least 32 bytes")
	}
	return tokenIssuer{url: rawURL, key: key, secret: []byte(secret)}, nil
}

func (s tokenIssuer) issue(room, identity, displayName string, now time.Time) (string, error) {
	claims := voiceClaims{
		RegisteredClaims: jwt.RegisteredClaims{
			Issuer:    s.key,
			Subject:   identity,
			IssuedAt:  jwt.NewNumericDate(now),
			NotBefore: jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(now.Add(joinTokenTTL)),
		},
		Name: displayName,
		Video: voiceGrant{
			Room: room, RoomJoin: true, CanPublish: true,
			CanSubscribe: true, CanPublishSources: []string{"microphone"},
		},
	}
	return jwt.NewWithClaims(jwt.SigningMethodHS256, claims).SignedString(s.secret)
}
