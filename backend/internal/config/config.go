package config

import (
	"bufio"
	"crypto/rand"
	"encoding/base64"
	"errors"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

// Config holds all runtime settings loaded from environment variables (and optional .env).
type Config struct {
	MongoURI         string
	MongoDB          string
	MongoMaxPoolSize uint64

	DeploymentMode  string // "official_cloud" | "self_hosted"
	ServerName      string
	ServerVersion   string
	HTTPPort        string
	MQTTPort        string
	MQTTSPort       string
	MQTTTLSCertFile string
	MQTTTLSKeyFile  string
	MaxMQTTClients  int

	JWTSecret           string
	AccessTokenTTLMin   int
	RefreshTokenTTLDays int
	GoogleOAuthClientID string

	TrustedProxies []string
	AllowedOrigins []string

	PublicWSAppURL    string
	PublicWSDeviceURL string
	PublicMQTTURL     string

	DataRetentionDays int

	LimitMaxProjects              int
	LimitMaxDevicesPerProject     int
	LimitMaxVariablesPerProject   int
	LimitMaxWidgetsPerDashboard   int
	LimitMaxAutomationsPerProject int
}

// Load reads an optional .env file from path (ignoring missing file) and parses env vars.
func Load(envFiles ...string) Config {
	for _, path := range envFiles {
		loadDotEnv(path)
	}

	mode := getEnv("DEPLOYMENT_MODE", "self_hosted")
	defaultName := "JustLynk Self-Hosted"
	if mode == "official_cloud" {
		defaultName = "JustLynk Official Cloud"
	}

	httpPort := getEnv("HTTP_PORT", "8080")
	maxPool := getEnvInt("MONGO_MAX_POOL_SIZE", 150)
	if maxPool < 10 {
		maxPool = 10
	}
	maxMQTT := getEnvInt("MAX_MQTT_CLIENTS", 5000)
	if maxMQTT < 10 {
		maxMQTT = 10
	}

	jwtSecret := getEnv("JWT_SECRET", "")
	jwtMissing := jwtSecret == ""
	if jwtMissing && mode != "official_cloud" {
		buf := make([]byte, 32)
		if _, err := rand.Read(buf); err == nil {
			jwtSecret = base64.RawURLEncoding.EncodeToString(buf)
		}
	}

	return Config{
		MongoURI:         getEnv("MONGO_URI", "mongodb://justlynk:justlynk_dev_pass@localhost:27017/justlynk?authSource=admin"),
		MongoDB:          getEnv("MONGO_DB", "justlynk"),
		MongoMaxPoolSize: uint64(maxPool),

		DeploymentMode:  mode,
		ServerName:      getEnv("SERVER_NAME", defaultName),
		ServerVersion:   getEnv("SERVER_VERSION", "1.0.0"),
		HTTPPort:        httpPort,
		MQTTPort:        getEnv("MQTT_PORT", "1883"),
		MQTTSPort:       getEnv("MQTTS_PORT", "8883"),
		MQTTTLSCertFile: getEnv("MQTT_TLS_CERT_FILE", ""),
		MQTTTLSKeyFile:  getEnv("MQTT_TLS_KEY_FILE", ""),
		MaxMQTTClients:  maxMQTT,

		JWTSecret:           jwtSecret,
		AccessTokenTTLMin:   getEnvInt("ACCESS_TOKEN_TTL_MIN", 15),
		RefreshTokenTTLDays: getEnvInt("REFRESH_TOKEN_TTL_DAYS", 30),
		GoogleOAuthClientID: getEnv("GOOGLE_OAUTH_CLIENT_ID", ""),

		TrustedProxies: splitCSV(os.Getenv("TRUSTED_PROXIES")),
		AllowedOrigins: splitCSV(os.Getenv("ALLOWED_ORIGINS")),

		PublicWSAppURL:    getEnv("PUBLIC_WS_APP_URL", "ws://localhost:"+httpPort+"/ws/app"),
		PublicWSDeviceURL: getEnv("PUBLIC_WS_DEVICE_URL", "ws://localhost:"+httpPort+"/ws/device"),
		PublicMQTTURL:     getEnv("PUBLIC_MQTT_URL", "mqtt://localhost:"+getEnv("MQTT_PORT", "1883")),

		DataRetentionDays: getEnvInt("DATA_RETENTION_DAYS", 30),

		LimitMaxProjects:              getEnvInt("LIMIT_MAX_PROJECTS", 0),
		LimitMaxDevicesPerProject:     getEnvInt("LIMIT_MAX_DEVICES_PER_PROJECT", 0),
		LimitMaxVariablesPerProject:   getEnvInt("LIMIT_MAX_VARIABLES_PER_PROJECT", 0),
		LimitMaxWidgetsPerDashboard:   getEnvInt("LIMIT_MAX_WIDGETS_PER_DASHBOARD", 0),
		LimitMaxAutomationsPerProject: getEnvInt("LIMIT_MAX_AUTOMATIONS_PER_PROJECT", 0),
	}
}

// ValidateSecurity verifies critical secrets before serving traffic.
// Fails fast in `official_cloud` mode and returns actionable warnings in `self_hosted`.
func (c Config) ValidateSecurity() (warnings []string, err error) {
	isWeak := len(c.JWTSecret) < 32 || strings.Contains(strings.ToLower(c.JWTSecret), "change-me")
	if isWeak {
		if c.DeploymentMode == "official_cloud" {
			return nil, errors.New("JWT_SECRET must be at least 32 random bytes and not a placeholder in official_cloud mode")
		}
		warnings = append(warnings, "JWT_SECRET is shorter than 32 bytes or uses a placeholder; rotate to >=32 random bytes before production")
	}
	if c.DeploymentMode == "official_cloud" && c.MQTTTLSCertFile == "" {
		warnings = append(warnings, "MQTT_TLS_CERT_FILE is not set; enable TLS (:8883) before exposing MQTT publicly")
	}
	return warnings, nil
}

func getEnv(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}

func getEnvInt(key string, fallback int) int {
	raw := strings.TrimSpace(os.Getenv(key))
	if raw == "" {
		return fallback
	}
	n, err := strconv.Atoi(raw)
	if err != nil {
		return fallback
	}
	return n
}

func splitCSV(raw string) []string {
	if strings.TrimSpace(raw) == "" {
		return nil
	}
	parts := strings.Split(raw, ",")
	out := make([]string, 0, len(parts))
	for _, p := range parts {
		if trimmed := strings.TrimSpace(p); trimmed != "" {
			out = append(out, trimmed)
		}
	}
	return out
}

func loadDotEnv(path string) {
	clean := filepath.Clean(path)
	base := filepath.Base(clean)
	if base != ".env" && !strings.HasSuffix(base, ".env") {
		return
	}
	dir := filepath.Dir(clean)
	root, err := os.OpenRoot(dir)
	if err != nil {
		return
	}
	defer root.Close()

	f, err := root.Open(base)
	if err != nil {
		return
	}
	defer f.Close()

	scanner := bufio.NewScanner(f)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		idx := strings.IndexByte(line, '=')
		if idx <= 0 {
			continue
		}
		k := strings.TrimSpace(line[:idx])
		v := strings.Trim(strings.TrimSpace(line[idx+1:]), `"'`)
		if k != "" && os.Getenv(k) == "" {
			_ = os.Setenv(k, v)
		}
	}
}
