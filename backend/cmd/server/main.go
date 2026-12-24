package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/justlynk/backend/internal/adapters/httpingest"
	mqttadapter "github.com/justlynk/backend/internal/adapters/mqtt"
	"github.com/justlynk/backend/internal/adapters/wsdevice"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/config"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/engine"
	"github.com/justlynk/backend/internal/httpapi"
	"github.com/justlynk/backend/internal/realtime"
	"github.com/justlynk/backend/internal/security"
	"github.com/justlynk/backend/internal/worker"
)

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{
		Level: slog.LevelInfo,
	}))
	slog.SetDefault(logger)

	cfg := config.Load(".env", "../.env")
	warnings, secErr := cfg.ValidateSecurity()
	for _, w := range warnings {
		logger.Warn("security_config_warning", "detail", w)
	}
	if secErr != nil {
		logger.Error("security_config_invalid", "err", secErr)
		os.Exit(1)
	}
	security.ConfigureTrustedProxies(cfg.TrustedProxies)

	logger.Info("starting_justlynk_backend",
		"deployment", cfg.DeploymentMode,
		"version", cfg.ServerVersion,
		"http_port", cfg.HTTPPort,
	)

	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()

	db, err := database.ConnectWithPool(ctx, cfg.MongoURI, cfg.MongoDB, cfg.MongoMaxPoolSize)
	if err != nil {
		logger.Error("failed_to_connect_mongo", "err", err)
		os.Exit(1)
	}
	defer func() {
		shutdownCtx, c := context.WithTimeout(context.Background(), 5*time.Second)
		defer c()
		_ = db.Disconnect(shutdownCtx)
	}()

	if err := db.EnsureSchema(ctx, cfg.DataRetentionDays); err != nil {
		logger.Error("failed_to_bootstrap_schema", "err", err)
		os.Exit(1)
	}
	logger.Info("mongodb_schema_ready", "db", cfg.MongoDB, "retention_days", cfg.DataRetentionDays)

	jwtSvc := auth.NewJWTService(cfg.JWTSecret, cfg.AccessTokenTTLMin, cfg.RefreshTokenTTLDays)
	oidcVerifier := auth.NewGoogleOIDCVerifier(cfg.GoogleOAuthClientID)
	deviceAuth := auth.NewDeviceAuthenticator(db, 60*time.Second)

	wsHub := realtime.NewHub(jwtSvc, logger)
	wsHub.SetAllowedOrigins(cfg.AllowedOrigins)

	batcher := engine.NewTelemetryBatcher(db, logger)
	telemetryEngine := engine.NewTelemetryEngine(db, batcher, wsHub, logger)
	cmdRouter := engine.NewCommandRouter(db, wsHub, logger)
	evaluator := engine.NewAutomationEvaluator(db, cmdRouter, wsHub, logger)
	telemetryEngine.SetEvaluator(evaluator.NotifyVariable)

	projectsHandlers := httpapi.NewProjectsHandlers(cfg, db, deviceAuth)
	projectsHandlers.SetTelemetryEngine(telemetryEngine)
	variablesHandlers := httpapi.NewVariablesHandlers(cfg, db, cmdRouter)
	variablesHandlers.SetTelemetryEngine(telemetryEngine)

	wsHub.SetOwnerChecker(projectsHandlers.CheckOwner)
	wsHub.SetCommandHandler(func(ctx context.Context, userID, projectID, variableKey string, value any) error {
		_, err := cmdRouter.DispatchCommand(ctx, userID, projectID, variableKey, value)
		return err
	})

	deviceIngestLimiter := security.NewLimiter(5.0, 15, 5*time.Minute)
	authFailLimiter := security.NewLimiter(20.0/60.0, 20, 10*time.Minute)

	httpIngestHandler := httpingest.NewHandler(deviceAuth, telemetryEngine, cmdRouter, deviceIngestLimiter)
	httpIngestHandler.SetAuthFailLimiter(authFailLimiter)

	wsDeviceHandler := wsdevice.NewHandler(deviceAuth, telemetryEngine, deviceIngestLimiter, logger)
	wsDeviceHandler.SetAllowedOrigins(cfg.AllowedOrigins)
	wsDeviceHandler.SetAuthFailLimiter(authFailLimiter)

	mqttBroker, err := mqttadapter.NewAdapter(deviceAuth, telemetryEngine, deviceIngestLimiter, logger)
	if err != nil {
		logger.Error("failed_to_init_mqtt_broker", "err", err)
		os.Exit(1)
	}
	mqttBroker.SetMaxClients(cfg.MaxMQTTClients)
	mqttBroker.SetAuthFailLimiter(authFailLimiter)
	if cfg.MQTTTLSCertFile != "" && cfg.MQTTTLSKeyFile != "" {
		if err := mqttBroker.StartTLS(cfg.MQTTSPort, cfg.MQTTTLSCertFile, cfg.MQTTTLSKeyFile); err != nil {
			logger.Error("failed_to_start_mqtt_tls", "err", err)
			os.Exit(1)
		}
	}
	if err := mqttBroker.Start(cfg.MQTTPort); err != nil {
		logger.Error("failed_to_start_mqtt_broker", "err", err)
		os.Exit(1)
	}

	// Active session revocation hooks: secret rotate, device delete, or protocol toggle
	// immediately disconnects live MQTT & WS device sockets.
	deviceAuth.OnRevokeDevice(func(deviceID string) {
		mqttBroker.DisconnectDevice(deviceID)
		wsDeviceHandler.DisconnectDevice(deviceID)
	})
	deviceAuth.OnRevokeProject(func(projectID string) {
		mqttBroker.DisconnectProject(projectID)
		wsDeviceHandler.DisconnectProject(projectID)
	})

	// Register unified CommandRouter delivery hooks for live MQTT and WS adapters.
	cmdRouter.RegisterDeliveryHook("mqtt", mqttBroker.SendCommand)
	cmdRouter.RegisterDeliveryHook("ws", wsDeviceHandler.SendCommand)

	workerCtx, workerCancel := context.WithCancel(context.Background())
	offlineDetector := worker.NewOfflineDetector(db, wsHub, logger, 15*time.Second)
	offlineDetector.SetOnOffline(func(projectID, deviceID string) {
		evaluator.NotifyDeviceStatus(projectID, deviceID, "offline")
	})
	go offlineDetector.Run(workerCtx)

	router := httpapi.NewRouter(httpapi.RouterDeps{
		Auth:           httpapi.NewAuthHandlers(cfg, db, jwtSvc, oidcVerifier),
		Projects:       projectsHandlers,
		Dashboards:     httpapi.NewDashboardHandlers(cfg, db),
		Variables:      variablesHandlers,
		Devices:        httpapi.NewDevicesHandlers(cfg, db, deviceAuth),
		Logs:           httpapi.NewLogsHandlers(db),
		Activity:       httpapi.NewActivityHandlers(db),
		Automations:    httpapi.NewAutomationsHandlers(cfg, db),
		Templates:      httpapi.NewTemplatesHandlers(),
		HTTPIngest:     httpIngestHandler,
		WSDevice:       wsDeviceHandler,
		WSHub:          wsHub,
		JWTSvc:         jwtSvc,
		Logger:         logger,
		AllowedOrigins: cfg.AllowedOrigins,
	})

	startOptionalPprof(logger)

	// WriteTimeout is 0 so long-lived WebSocket connections are never severed mid-stream.
	// REST routes enforce their own 15s timeout inside httpapi.NewRouter.
	srv := &http.Server{
		Addr:              ":" + cfg.HTTPPort,
		Handler:           router,
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       15 * time.Second,
		WriteTimeout:      0,
		IdleTimeout:       60 * time.Second,
	}

	go func() {
		logger.Info("http_server_listening", "addr", srv.Addr)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			logger.Error("http_server_error", "err", err)
			os.Exit(1)
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGINT, syscall.SIGTERM)
	<-stop

	logger.Info("shutting_down_gracefully")
	workerCancel()
	_ = mqttBroker.Close()
	graceCtx, graceCancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer graceCancel()
	if err := srv.Shutdown(graceCtx); err != nil {
		logger.Error("http_shutdown_error", "err", err)
	}
	evaluator.Stop(graceCtx)
	batcher.Stop(graceCtx)
}
