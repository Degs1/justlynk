package httpapi

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/config"
)

func TestServerInfoAndHealthzAndAuthGuard(t *testing.T) {
	cfg := config.Config{
		DeploymentMode:      "self_hosted",
		ServerName:          "JustLynk Self-Hosted",
		ServerVersion:       "1.0.0",
		GoogleOAuthClientID: "test-web-client.apps.googleusercontent.com",
		PublicWSAppURL:      "ws://localhost:8080/ws/app",
		PublicMQTTURL:       "mqtt://localhost:1883",
		PublicWSDeviceURL:   "ws://localhost:8080/ws/device",
	}
	jwtSvc := auth.NewJWTService("unit-test-secret-minimum-32-characters", 15, 30)
	handlers := NewAuthHandlers(cfg, nil, jwtSvc, nil)
	router := NewRouter(RouterDeps{
		Auth:   handlers,
		JWTSvc: jwtSvc,
	})

	// 1. /healthz
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/healthz", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for /healthz, got %d", rec.Code)
	}

	// 2. /api/v1/server/info
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/api/v1/server/info", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for /api/v1/server/info, got %d", rec.Code)
	}
	var info map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &info); err != nil {
		t.Fatalf("invalid json: %v", err)
	}
	if info["deployment"] != "self_hosted" || info["version"] != "1.0.0" {
		t.Fatalf("unexpected server info: %+v", info)
	}
	if info["google_client_id"] != cfg.GoogleOAuthClientID {
		t.Fatalf("expected google_client_id %q, got %v", cfg.GoogleOAuthClientID, info["google_client_id"])
	}
	if _, ok := info["endpoints"].(map[string]any); !ok {
		t.Fatalf("missing endpoints map: %+v", info)
	}

	// 3. Protected /api/v1/me without Bearer token -> 401 UNAUTHORIZED envelope
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/api/v1/me", nil))
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for unauthenticated /api/v1/me, got %d", rec.Code)
	}
	var errEnv ErrorEnvelope
	if err := json.Unmarshal(rec.Body.Bytes(), &errEnv); err != nil {
		t.Fatalf("invalid error envelope json: %v", err)
	}
	if errEnv.Error.Code != "UNAUTHORIZED" {
		t.Fatalf("expected UNAUTHORIZED code, got %q", errEnv.Error.Code)
	}

	// 4. Protected /api/v1/me with valid Bearer JWT -> 200 OK
	token, err := jwtSvc.SignAccessToken("usr_01UNIT", "alex@example.com")
	if err != nil {
		t.Fatalf("sign token: %v", err)
	}
	req := httptest.NewRequest(http.MethodGet, "/api/v1/me", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for authenticated /api/v1/me, got %d", rec.Code)
	}
}
