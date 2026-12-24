package httpapi

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/justlynk/backend/internal/adapters/httpingest"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/config"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/engine"
	"github.com/justlynk/backend/internal/security"
	"go.mongodb.org/mongo-driver/v2/bson"
)

func setupAuditEnv(t *testing.T, maxProjects int) (*database.MongoDB, http.Handler, *auth.JWTService, config.Config) {
	t.Helper()
	uri := "mongodb://justlynk:justlynk_dev_pass@127.0.0.1:27017/justlynk_audit_test?authSource=admin"
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()

	db, err := database.Connect(ctx, uri, "justlynk_audit_test")
	if err != nil {
		t.Skipf("skipping MongoDB integration security audit test: %v", err)
	}
	if err := db.EnsureSchema(ctx, 30); err != nil {
		_ = db.Disconnect(context.Background())
		t.Fatalf("ensure schema: %v", err)
	}

	// Clean audit DB tables before each security integration test.
	for _, col := range []string{
		database.ColUsers,
		database.ColRefreshTokens,
		database.ColProjects,
		database.ColDevices,
		database.ColVariables,
		database.ColDashboards,
		database.ColAutomations,
		database.ColEventLogs,
	} {
		_, _ = db.DB.Collection(col).DeleteMany(ctx, bson.M{})
	}

	cfg := config.Config{
		DeploymentMode:   "official_cloud",
		ServerName:       "Audit Cloud",
		ServerVersion:    "1.0.0",
		JWTSecret:        "audit-sec-test-jwt-secret-at-least-32-bytes!",
		LimitMaxProjects: maxProjects,
		AllowedOrigins:   []string{"https://app.justlynk.cloud"},
	}
	jwtSvc := auth.NewJWTService(cfg.JWTSecret, 15, 30)
	deviceAuth := auth.NewDeviceAuthenticator(db, 60*time.Second)
	batcher := engine.NewTelemetryBatcher(db, nil)
	telEngine := engine.NewTelemetryEngine(db, batcher, nil, nil)
	cmdRouter := engine.NewCommandRouter(db, nil, nil)

	projectsH := NewProjectsHandlers(cfg, db, deviceAuth)
	projectsH.SetTelemetryEngine(telEngine)
	varsH := NewVariablesHandlers(cfg, db, cmdRouter)
	varsH.SetTelemetryEngine(telEngine)

	ingestH := httpingest.NewHandler(deviceAuth, telEngine, cmdRouter, security.NewLimiter(5, 15, time.Minute))
	ingestH.SetAuthFailLimiter(security.NewLimiter(20.0/60.0, 20, time.Minute))

	router := NewRouter(RouterDeps{
		Auth:           NewAuthHandlers(cfg, db, jwtSvc, nil),
		Projects:       projectsH,
		Dashboards:     NewDashboardHandlers(cfg, db),
		Variables:      varsH,
		Devices:        NewDevicesHandlers(cfg, db, deviceAuth),
		Logs:           NewLogsHandlers(db),
		Activity:       NewActivityHandlers(db),
		Automations:    NewAutomationsHandlers(cfg, db),
		Templates:      NewTemplatesHandlers(),
		HTTPIngest:     ingestH,
		JWTSvc:         jwtSvc,
		AllowedOrigins: cfg.AllowedOrigins,
	})

	t.Cleanup(func() {
		gctx, gcancel := context.WithTimeout(context.Background(), 3*time.Second)
		defer gcancel()
		batcher.Stop(gctx)
		_ = db.Disconnect(gctx)
	})

	return db, router, jwtSvc, cfg
}

func TestSecurityAuditHTTPSuite(t *testing.T) {
	security.ConfigureTrustedProxies(nil)
	db, router, jwtSvc, _ := setupAuditEnv(t, 3)
	ctx := context.Background()
	now := time.Now().UTC()

	// Seed User A and User B.
	userA := domain.User{ID: "usr_sec_a", Email: "a@sec.local", Name: "User A", OAuthProvider: "google", OAuthSubject: "sub-a", CreatedAt: now, UpdatedAt: now}
	userB := domain.User{ID: "usr_sec_b", Email: "b@sec.local", Name: "User B", OAuthProvider: "google", OAuthSubject: "sub-b", CreatedAt: now, UpdatedAt: now}
	_, _ = db.DB.Collection(database.ColUsers).InsertMany(ctx, []any{userA, userB})

	tokA, _ := jwtSvc.SignAccessToken(userA.ID, userA.Email)
	tokB, _ := jwtSvc.SignAccessToken(userB.ID, userB.Email)

	// Seed User B's project, variable, device, and automation.
	prjB := domain.Project{ID: "prj_sec_b", OwnerID: userB.ID, Name: "Victim Project", Settings: domain.ProjectSettings{AllowedProtocols: []string{"http", "mqtt", "ws"}}, CreatedAt: now, UpdatedAt: now}
	_, _ = db.DB.Collection(database.ColProjects).InsertOne(ctx, prjB)
	varB := domain.Variable{ID: "var_sec_b", ProjectID: prjB.ID, OwnerID: userB.ID, Identifier: "pump", DataType: "boolean", AccessMode: "rw", CreatedAt: now, UpdatedAt: now}
	_, _ = db.DB.Collection(database.ColVariables).InsertOne(ctx, varB)
	devB := domain.Device{ID: "dev_sec_b", ProjectID: prjB.ID, OwnerID: userB.ID, Name: "Victim Device", SecretHash: domain.SHA256Hex("jk_dev_victim"), SecretLast4: "ctim", Status: "online", CreatedAt: now}
	_, _ = db.DB.Collection(database.ColDevices).InsertOne(ctx, devB)
	autB := domain.Automation{ID: "aut_sec_b", ProjectID: prjB.ID, OwnerID: userB.ID, Name: "Victim Rule", Enabled: true, CreatedAt: now}
	_, _ = db.DB.Collection(database.ColAutomations).InsertOne(ctx, autB)

	// 1. BOLA / IDOR matrix: User A must be denied on every resource owned by User B.
	idorCases := []struct {
		method string
		path   string
		body   string
	}{
		{"GET", "/api/v1/projects/prj_sec_b", ""},
		{"PATCH", "/api/v1/projects/prj_sec_b", `{"name":"Hacked"}`},
		{"DELETE", "/api/v1/projects/prj_sec_b", ""},
		{"POST", "/api/v1/projects/prj_sec_b/key/rotate", ""},
		{"GET", "/api/v1/projects/prj_sec_b/dashboard", ""},
		{"PUT", "/api/v1/projects/prj_sec_b/dashboard", `{"grid_columns":2,"widgets":[]}`},
		{"GET", "/api/v1/projects/prj_sec_b/variables", ""},
		{"POST", "/api/v1/projects/prj_sec_b/variables", `{"identifier":"x","data_type":"float"}`},
		{"PATCH", "/api/v1/projects/prj_sec_b/variables/var_sec_b", `{"label":"x"}`},
		{"DELETE", "/api/v1/projects/prj_sec_b/variables/var_sec_b", ""},
		{"GET", "/api/v1/projects/prj_sec_b/variables/pump/history?range=1h", ""},
		{"POST", "/api/v1/projects/prj_sec_b/variables/pump/command", `{"value":true}`},
		{"GET", "/api/v1/projects/prj_sec_b/devices", ""},
		{"POST", "/api/v1/projects/prj_sec_b/devices", `{"name":"rogue"}`},
		{"POST", "/api/v1/projects/prj_sec_b/devices/dev_sec_b/rotate-secret", ""},
		{"DELETE", "/api/v1/projects/prj_sec_b/devices/dev_sec_b", ""},
		{"GET", "/api/v1/projects/prj_sec_b/logs", ""},
		{"GET", "/api/v1/projects/prj_sec_b/activity?range=24h", ""},
		{"GET", "/api/v1/projects/prj_sec_b/automations", ""},
		{"PATCH", "/api/v1/projects/prj_sec_b/automations/aut_sec_b", `{"enabled":false}`},
		{"DELETE", "/api/v1/projects/prj_sec_b/automations/aut_sec_b", ""},
	}
	for _, tc := range idorCases {
		req := httptest.NewRequest(tc.method, tc.path, strings.NewReader(tc.body))
		req.RemoteAddr = "198.51.100.10:1234"
		req.Header.Set("Authorization", "Bearer "+tokA)
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusNotFound && rec.Code != http.StatusForbidden {
			t.Fatalf("IDOR FAILURE %s %s: expected 404/403, got %d (%s)", tc.method, tc.path, rec.Code, rec.Body.String())
		}
	}

	// 2. JWT hardening: missing, alg:none, tampered, wrong secret -> all 401.
	algNone := base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"none","typ":"JWT"}`)) + "." +
		base64.RawURLEncoding.EncodeToString([]byte(`{"uid":"usr_sec_b","email":"b@sec.local"}`)) + "."
	otherJWT := auth.NewJWTService("completely-different-secret-32-bytes!!", 15, 30)
	wrongSig, _ := otherJWT.SignAccessToken(userB.ID, userB.Email)
	badTokens := []string{"", algNone, tokB + "tampered", wrongSig}
	for _, bad := range badTokens {
		req := httptest.NewRequest("GET", "/api/v1/me", nil)
		req.RemoteAddr = "198.51.100.11:1234"
		if bad != "" {
			req.Header.Set("Authorization", "Bearer "+bad)
		}
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 for bad JWT, got %d", rec.Code)
		}
	}

	// 3. ReDoS / overlong query cap (>128 chars -> 400) + CORS credential hygiene.
	longQ := strings.Repeat("a", 129)
	qReq := httptest.NewRequest("GET", "/api/v1/projects?q="+longQ, nil)
	qReq.RemoteAddr = "198.51.100.12:1234"
	qReq.Header.Set("Authorization", "Bearer "+tokA)
	qReq.Header.Set("Origin", "https://evil.example")
	qRec := httptest.NewRecorder()
	router.ServeHTTP(qRec, qReq)
	if qRec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for >128 char ?q=, got %d", qRec.Code)
	}
	if qRec.Header().Get("Access-Control-Allow-Origin") == "*" && qRec.Header().Get("Access-Control-Allow-Credentials") == "true" {
		t.Fatal("CORS must never combine wildcard * with Allow-Credentials: true")
	}
	if qRec.Header().Get("Access-Control-Allow-Origin") != "" {
		t.Fatalf("disallowed Origin should not be reflected, got %q", qRec.Header().Get("Access-Control-Allow-Origin"))
	}

	// 4. Oversized HTTP ingest payload (>64KB) must fail cleanly.
	bigBody := `{"values":{"note":"` + strings.Repeat("x", 70*1024) + `"}}`
	bigReq := httptest.NewRequest("POST", "/api/v1/ingest/telemetry", strings.NewReader(bigBody))
	bigReq.RemoteAddr = "198.51.100.13:1234"
	bigReq.Header.Set("X-Device-ID", "dev_sec_b")
	bigReq.Header.Set("X-Device-Secret", "jk_dev_victim")
	bigRec := httptest.NewRecorder()
	router.ServeHTTP(bigRec, bigReq)
	if bigRec.Code != http.StatusBadRequest && bigRec.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("expected 400/413 for >64KB ingest payload, got %d", bigRec.Code)
	}

	// 5. Atomic refresh token replay race: 10 concurrent refreshes with same token -> 1x 200, 9x 401.
	rawRef, hashRef, _ := jwtSvc.GenerateRefreshToken()
	_, _ = db.DB.Collection(database.ColRefreshTokens).InsertOne(ctx, domain.RefreshToken{
		ID: domain.NewULID("rtk"), UserID: userA.ID, TokenHash: hashRef,
		ExpiresAt: now.Add(24 * time.Hour), CreatedAt: now,
	})
	var ok200, fail401 atomic.Int32
	var wg sync.WaitGroup
	for i := 0; i < 10; i++ {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			payload, _ := json.Marshal(map[string]string{"refresh_token": rawRef})
			req := httptest.NewRequest("POST", "/api/v1/auth/refresh", bytes.NewReader(payload))
			// Use distinct IPs in untrusted range so auth limiter doesn't mask replay result.
			req.RemoteAddr = fmt.Sprintf("198.51.101.%d:1234", idx+1)
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()
			router.ServeHTTP(rec, req)
			switch rec.Code {
			case http.StatusOK:
				ok200.Add(1)
			case http.StatusUnauthorized:
				fail401.Add(1)
			}
		}(i)
	}
	wg.Wait()
	if ok200.Load() != 1 || fail401.Load() != 9 {
		t.Fatalf("refresh token replay race detected! expected 1x200 & 9x401, got ok=%d unauth=%d", ok200.Load(), fail401.Load())
	}

	// 6. TOCTOU Quota race: 15 concurrent POST /projects with limit=3 -> exactly 3x 201, 12x 403.
	var created201, quota403 atomic.Int32
	for i := 0; i < 15; i++ {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			body, _ := json.Marshal(map[string]string{"name": "Race Project"})
			req := httptest.NewRequest("POST", "/api/v1/projects", bytes.NewReader(body))
			req.RemoteAddr = fmt.Sprintf("198.51.102.%d:1234", idx+1)
			req.Header.Set("Authorization", "Bearer "+tokA)
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()
			router.ServeHTTP(rec, req)
			switch rec.Code {
			case http.StatusCreated:
				created201.Add(1)
			case http.StatusForbidden:
				quota403.Add(1)
			}
		}(i)
	}
	wg.Wait()
	if created201.Load() != 3 || quota403.Load() != 12 {
		t.Fatalf("TOCTOU quota race detected! expected 3x201 & 12x403, got created=%d forbidden=%d", created201.Load(), quota403.Load())
	}

	// 7. X-Forwarded-For spoofing cannot bypass rate limit from untrusted RemoteAddr.
	var hit429 atomic.Bool
	for i := 0; i < 20; i++ {
		req := httptest.NewRequest("POST", "/api/v1/auth/logout", strings.NewReader(`{}`))
		req.RemoteAddr = "203.0.113.99:5555"
		req.Header.Set("X-Forwarded-For", fmt.Sprintf("198.51.100.%d", i+1))
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code == http.StatusTooManyRequests {
			hit429.Store(true)
			break
		}
	}
	if !hit429.Load() {
		t.Fatal("X-Forwarded-For spoofing bypassed auth rate limiter!")
	}
}
