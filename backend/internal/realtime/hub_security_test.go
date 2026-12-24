package realtime

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/coder/websocket"
	"github.com/justlynk/backend/internal/auth"
)

func TestHubOriginAndTenantIsolation(t *testing.T) {
	jwtSvc := auth.NewJWTService("test-ws-secret-at-least-32-bytes-long!", 15, 30)
	hub := NewHub(jwtSvc, nil)
	hub.SetAllowedOrigins([]string{"https://app.justlynk.cloud"})
	hub.SetMaxConnsPerUser(2)
	hub.SetOwnerChecker(func(_ context.Context, userID, projectID string) bool {
		return userID == "usr_a" && projectID == "prj_a"
	})
	hub.SetCommandHandler(func(_ context.Context, userID, projectID, _ string, _ any) error {
		if userID != "usr_a" || projectID != "prj_a" {
			return http.ErrAbortHandler
		}
		return nil
	})

	srv := httptest.NewServer(http.HandlerFunc(hub.ServeWS))
	defer srv.Close()
	wsURL := "ws" + strings.TrimPrefix(srv.URL, "http")

	tokA, err := jwtSvc.SignAccessToken("usr_a", "a@test.local")
	if err != nil {
		t.Fatal(err)
	}

	// 1. Disallowed browser Origin must be rejected (403 CSWSH protection).
	hdrEvil := http.Header{}
	hdrEvil.Set("Origin", "https://evil.attacker.example")
	_, respEvil, err := websocket.Dial(context.Background(), wsURL+"?token="+tokA, &websocket.DialOptions{
		HTTPHeader: hdrEvil,
	})
	if err == nil || respEvil == nil || respEvil.StatusCode != http.StatusForbidden {
		t.Fatalf("expected 403 for disallowed Origin, got resp=%v err=%v", respEvil, err)
	}

	// 2. Missing Origin (mobile Flutter client) must succeed (101).
	conn1, _, err := websocket.Dial(context.Background(), wsURL+"?token="+tokA, nil)
	if err != nil {
		t.Fatalf("mobile client without Origin failed to connect: %v", err)
	}
	defer conn1.Close(websocket.StatusNormalClosure, "done")

	// 3. Cross-tenant subscribe to prj_b must return FORBIDDEN.
	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	subB, _ := json.Marshal(map[string]any{"type": "subscribe", "project_id": "prj_b"})
	if err := conn1.Write(ctx, websocket.MessageText, subB); err != nil {
		t.Fatal(err)
	}
	_, msgBytes, err := conn1.Read(ctx)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(msgBytes), "FORBIDDEN") {
		t.Fatalf("expected FORBIDDEN on cross-tenant subscribe, got %s", string(msgBytes))
	}

	// 4. Cross-tenant command to prj_b must return cmd_ack failed.
	cmdB, _ := json.Marshal(map[string]any{"type": "command", "req_id": "c1", "project_id": "prj_b", "variable": "pump", "value": true})
	if err := conn1.Write(ctx, websocket.MessageText, cmdB); err != nil {
		t.Fatal(err)
	}
	_, msgBytes, err = conn1.Read(ctx)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(msgBytes), `"status":"failed"`) {
		t.Fatalf("expected cmd_ack failed on cross-tenant command, got %s", string(msgBytes))
	}

	// 5. Per-user connection cap (max=2) must reject 3rd simultaneous socket with 429.
	conn2, _, err := websocket.Dial(context.Background(), wsURL+"?token="+tokA, nil)
	if err != nil {
		t.Fatalf("second socket failed unexpectedly: %v", err)
	}
	defer conn2.Close(websocket.StatusNormalClosure, "done")

	_, respCap, err := websocket.Dial(context.Background(), wsURL+"?token="+tokA, nil)
	if err == nil || respCap == nil || respCap.StatusCode != http.StatusTooManyRequests {
		t.Fatalf("expected 429 when exceeding maxConnsPerUser, got resp=%v err=%v", respCap, err)
	}
}
