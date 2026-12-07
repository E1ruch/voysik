package main

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestMessageRoutesRequireAccount(t *testing.T) {
	server := apiServer{accounts: &accountServer{}}
	handler := server.routes()
	for _, method := range []string{http.MethodGet, http.MethodPost} {
		recorder := httptest.NewRecorder()
		handler.ServeHTTP(recorder, httptest.NewRequest(method, "/v1/channels/55e7ba0e-fff7-45bd-a2cd-e0c2b9cbf6cb/messages", nil))
		if recorder.Code != http.StatusUnauthorized {
			t.Errorf("%s messages: status %d, want %d", method, recorder.Code, http.StatusUnauthorized)
		}
	}
}

func TestRejectInvalidMessageRequests(t *testing.T) {
	server := communityServer{}
	const path = "/v1/channels/55e7ba0e-fff7-45bd-a2cd-e0c2b9cbf6cb/messages"
	for _, test := range []struct {
		name  string
		query string
		body  string
	}{
		{name: "negative cursor", query: "?before=-1"},
		{name: "malformed cursor", query: "?before=bad"},
		{name: "zero page size", query: "?limit=0"},
		{name: "oversize page", query: "?limit=101"},
		{name: "missing id", body: `{"text":"hello"}`},
		{name: "blank message", body: `{"clientMessageId":"msg-1","text":" \n\t"}`},
		{name: "control character", body: `{"clientMessageId":"msg-1","text":"hello\u0000"}`},
		{name: "oversize message", body: `{"clientMessageId":"msg-1","text":"` + strings.Repeat("🎮", maxMessageLength+1) + `"}`},
	} {
		t.Run(test.name, func(t *testing.T) {
			handler := server.listMessages
			method := http.MethodGet
			if test.body != "" {
				handler = server.createMessage
				method = http.MethodPost
			}
			request := httptest.NewRequest(method, path+test.query, strings.NewReader(test.body))
			request.SetPathValue("channelID", "55e7ba0e-fff7-45bd-a2cd-e0c2b9cbf6cb")
			recorder := httptest.NewRecorder()
			handler(context.Background(), recorder, request, playerProfile{})
			if recorder.Code != http.StatusBadRequest {
				t.Errorf("status %d, want %d", recorder.Code, http.StatusBadRequest)
			}
		})
	}
}

func TestMessageLengthCountsUnicodeCodePoints(t *testing.T) {
	input := messageInput{ClientMessageID: "msg-1", Text: strings.Repeat("🎮", maxMessageLength-1) + "\n"}
	if !input.valid() {
		t.Fatal("text of 2000 code points with emoji and a line break should be valid")
	}
}
