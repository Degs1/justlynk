package httpapi

import (
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
	"github.com/justlynk/backend/internal/adapters/httpingest"
	"github.com/justlynk/backend/internal/adapters/wsdevice"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/realtime"
	"github.com/justlynk/backend/internal/security"
)

type RouterDeps struct {
	Auth           *AuthHandlers
	Projects       *ProjectsHandlers
	Dashboards     *DashboardHandlers
	Variables      *VariablesHandlers
	Devices        *DevicesHandlers
	Logs           *LogsHandlers
	Activity       *ActivityHandlers
	Automations    *AutomationsHandlers
	Templates      *TemplatesHandlers
	HTTPIngest     *httpingest.Handler
	WSDevice       *wsdevice.Handler
	WSHub          *realtime.Hub
	JWTSvc         *auth.JWTService
	Logger         *slog.Logger
	AllowedOrigins []string
}

func NewRouter(deps RouterDeps) http.Handler {
	r := chi.NewRouter()

	authLimiter := security.NewLimiter(20.0/60.0, 10, 10*time.Minute)
	apiLimiter := security.NewLimiter(120.0/60.0, 40, 5*time.Minute)

	r.Use(middleware.RequestID)
	// NOTE: middleware.RealIP is intentionally omitted so untrusted clients cannot spoof
	// X-Forwarded-For to bypass rate limits. security.ClientIP honours forwarding headers
	// ONLY from configured TRUSTED_PROXIES.
	r.Use(middleware.Recoverer)
	r.Use(security.SecurityHeaders)
	r.Use(corsMiddleware(deps.AllowedOrigins))
	r.Use(slogMiddleware(deps.Logger))

	r.Get("/healthz", func(w http.ResponseWriter, _ *http.Request) {
		WriteJSON(w, http.StatusOK, map[string]any{"status": "ok"})
	})

	// App Real-Time WebSocket (`/ws/app?token=<access_token>`)
	// Kept outside REST Timeout middleware so long-lived sockets stay open cleanly.
	if deps.WSHub != nil {
		r.Get("/ws/app", deps.WSHub.ServeWS)
	}

	// Device Real-Time WebSocket Adapter (`/ws/device` with X-Device-ID / X-Device-Secret)
	if deps.WSDevice != nil {
		r.Get("/ws/device", deps.WSDevice.ServeWS)
	}

	r.Route("/api/v1", func(api chi.Router) {
		api.Use(middleware.Timeout(15 * time.Second))

		// Public discovery
		api.Get("/server/info", deps.Auth.HandleServerInfo)

		// OAuth endpoints (tighter per-IP rate limit + 256KB body cap)
		api.Group(func(authGroup chi.Router) {
			authGroup.Use(security.MaxBodyBytes(256 * 1024))
			authGroup.Use(security.RateLimitByIP(authLimiter))
			authGroup.Post("/auth/oauth", deps.Auth.HandleOAuth)
			authGroup.Post("/auth/refresh", deps.Auth.HandleRefresh)
			authGroup.Post("/auth/logout", deps.Auth.HandleLogout)
		})

		// HTTP Device Ingest Adapter (64KB body cap; per-device + pre-auth fail limits inside handler)
		if deps.HTTPIngest != nil {
			api.Group(func(ingest chi.Router) {
				ingest.Use(security.MaxBodyBytes(64 * 1024))
				ingest.Post("/ingest/telemetry", deps.HTTPIngest.HandleTelemetry)
			})
		}

		// Protected Mobile App REST endpoints (Bearer JWT + per-IP limit + 256KB body cap)
		api.Group(func(protected chi.Router) {
			protected.Use(security.MaxBodyBytes(256 * 1024))
			protected.Use(security.RateLimitByIP(apiLimiter))
			protected.Use(auth.RequireAuth(deps.JWTSvc))

			protected.Get("/me", deps.Auth.HandleMe)
			protected.Patch("/me/preferences", deps.Auth.HandleUpdatePreferences)

			if deps.Templates != nil {
				protected.Get("/templates", deps.Templates.HandleList)
			}

			if deps.Projects != nil {
				protected.Get("/live", deps.Projects.HandleLive)
				protected.Get("/projects", deps.Projects.HandleList)
				protected.Post("/projects", deps.Projects.HandleCreate)
				protected.Get("/projects/{pid}", deps.Projects.HandleGet)
				protected.Patch("/projects/{pid}", deps.Projects.HandleUpdate)
				protected.Post("/projects/{pid}/key/rotate", deps.Projects.HandleRotateKey)
				protected.Delete("/projects/{pid}", deps.Projects.HandleDelete)
			}

			if deps.Dashboards != nil {
				protected.Get("/projects/{pid}/dashboard", deps.Dashboards.HandleGet)
				protected.Put("/projects/{pid}/dashboard", deps.Dashboards.HandlePut)
			}

			if deps.Variables != nil {
				protected.Get("/projects/{pid}/variables", deps.Variables.HandleList)
				protected.Post("/projects/{pid}/variables", deps.Variables.HandleCreate)
				protected.Patch("/projects/{pid}/variables/{vid}", deps.Variables.HandleUpdate)
				protected.Delete("/projects/{pid}/variables/{vid}", deps.Variables.HandleDelete)
				protected.Get("/projects/{pid}/variables/{key}/history", deps.Variables.HandleHistory)
				protected.Post("/projects/{pid}/variables/{key}/command", deps.Variables.HandleCommand)
			}

			if deps.Devices != nil {
				protected.Get("/projects/{pid}/devices", deps.Devices.HandleList)
				protected.Post("/projects/{pid}/devices", deps.Devices.HandleCreate)
				protected.Post("/projects/{pid}/devices/{did}/rotate-secret", deps.Devices.HandleRotateSecret)
				protected.Delete("/projects/{pid}/devices/{did}", deps.Devices.HandleDelete)
			}

			if deps.Logs != nil {
				protected.Get("/projects/{pid}/logs", deps.Logs.HandleList)
			}

			if deps.Activity != nil {
				protected.Get("/projects/{pid}/activity", deps.Activity.HandleGet)
			}

			if deps.Automations != nil {
				protected.Get("/projects/{pid}/automations", deps.Automations.HandleList)
				protected.Post("/projects/{pid}/automations", deps.Automations.HandleCreate)
				protected.Patch("/projects/{pid}/automations/{aid}", deps.Automations.HandleUpdate)
				protected.Delete("/projects/{pid}/automations/{aid}", deps.Automations.HandleDelete)
			}
		})
	})

	return r
}

func corsMiddleware(allowedOrigins []string) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			origin := strings.TrimSpace(r.Header.Get("Origin"))
			if len(allowedOrigins) == 0 {
				// Mobile-first public API without cookies: never emit Allow-Credentials with wildcard *.
				w.Header().Set("Access-Control-Allow-Origin", "*")
			} else if origin != "" {
				for _, allowed := range allowedOrigins {
					if strings.EqualFold(strings.TrimSpace(allowed), origin) {
						w.Header().Set("Access-Control-Allow-Origin", origin)
						w.Header().Set("Vary", "Origin")
						break
					}
				}
			}
			w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
			w.Header().Set("Access-Control-Allow-Headers", "Authorization, Content-Type, X-Device-ID, X-Device-Secret")
			if r.Method == http.MethodOptions {
				w.WriteHeader(http.StatusNoContent)
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}

func slogMiddleware(logger *slog.Logger) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if logger == nil {
				next.ServeHTTP(w, r)
				return
			}
			start := time.Now()
			ww := middleware.NewWrapResponseWriter(w, r.ProtoMajor)
			next.ServeHTTP(ww, r)
			logger.Info("http_request",
				"method", r.Method,
				"path", r.URL.Path,
				"status", ww.Status(),
				"duration_ms", time.Since(start).Milliseconds(),
				"request_id", middleware.GetReqID(r.Context()),
			)
		})
	}
}
