package domain

import "time"

// User matches the `users` collection in docs/DB_SCHEMA.md.
type User struct {
	ID            string          `bson:"_id" json:"id"`
	Email         string          `bson:"email" json:"email"`
	Name          string          `bson:"name" json:"name"`
	AvatarURL     string          `bson:"avatar_url" json:"avatar_url"`
	OAuthProvider string          `bson:"oauth_provider" json:"oauth_provider"`
	OAuthSubject  string          `bson:"oauth_subject" json:"-"`
	Preferences   UserPreferences `bson:"preferences" json:"preferences"`
	FCMTokens     []string        `bson:"fcm_tokens" json:"-"`
	CreatedAt     time.Time       `bson:"created_at" json:"created_at"`
	UpdatedAt     time.Time       `bson:"updated_at" json:"updated_at"`
}

type UserPreferences struct {
	Theme       string `bson:"theme" json:"theme"`
	AccentColor string `bson:"accent_color" json:"accent_color"`
	TempUnit    string `bson:"temp_unit" json:"temp_unit"`
	PushEnabled bool   `bson:"push_enabled" json:"push_enabled"`
}

// RefreshToken matches the `refresh_tokens` collection in docs/DB_SCHEMA.md.
type RefreshToken struct {
	ID         string    `bson:"_id" json:"id"`
	UserID     string    `bson:"user_id" json:"user_id"`
	TokenHash  string    `bson:"token_hash" json:"-"`
	DeviceInfo string    `bson:"device_info" json:"device_info"`
	ExpiresAt  time.Time `bson:"expires_at" json:"expires_at"`
	Revoked    bool      `bson:"revoked" json:"revoked"`
	CreatedAt  time.Time `bson:"created_at" json:"created_at"`
}

// Project matches the `projects` collection in docs/DB_SCHEMA.md.
type Project struct {
	ID              string          `bson:"_id" json:"id"`
	OwnerID         string          `bson:"owner_id" json:"owner_id"`
	Name            string          `bson:"name" json:"name"`
	Description     string          `bson:"description" json:"description"`
	Icon            string          `bson:"icon" json:"icon"`
	ProjectKey      ProjectKey      `bson:"project_key" json:"project_key"`
	Settings        ProjectSettings `bson:"settings" json:"settings"`
	LastTelemetryAt *time.Time      `bson:"last_telemetry_at,omitempty" json:"last_telemetry_at,omitempty"`
	CreatedAt       time.Time       `bson:"created_at" json:"created_at"`
	UpdatedAt       time.Time       `bson:"updated_at" json:"updated_at"`
}

type ProjectKey struct {
	Hash      string    `bson:"hash" json:"-"`
	Last4     string    `bson:"last4" json:"last4"`
	Scopes    []string  `bson:"scopes" json:"scopes"`
	CreatedAt time.Time `bson:"created_at" json:"created_at"`
}

type ProjectSettings struct {
	AllowedProtocols  []string `bson:"allowed_protocols" json:"allowed_protocols"`
	OfflineTimeoutSec int      `bson:"offline_timeout_sec" json:"offline_timeout_sec"`
}

// Device matches the `devices` collection in docs/DB_SCHEMA.md.
type Device struct {
	ID             string     `bson:"_id" json:"id"`
	ProjectID      string     `bson:"project_id" json:"project_id"`
	OwnerID        string     `bson:"owner_id" json:"owner_id"`
	Name           string     `bson:"name" json:"name"`
	HardwareTag    string     `bson:"hardware_tag" json:"hardware_tag"`
	SecretHash     string     `bson:"secret_hash" json:"-"`
	SecretLast4    string     `bson:"secret_last4" json:"secret_last4"`
	Status         string     `bson:"status" json:"status"` // "online" | "offline"
	ActiveProtocol *string    `bson:"active_protocol,omitempty" json:"active_protocol,omitempty"`
	LastSeenAt     *time.Time `bson:"last_seen_at,omitempty" json:"last_seen_at,omitempty"`
	CreatedAt      time.Time  `bson:"created_at" json:"created_at"`
}

// Variable matches the `variables` collection in docs/DB_SCHEMA.md.
type Variable struct {
	ID            string    `bson:"_id" json:"id"`
	ProjectID     string    `bson:"project_id" json:"project_id"`
	OwnerID       string    `bson:"owner_id" json:"owner_id"`
	Identifier    string    `bson:"identifier" json:"identifier"`
	Label         string    `bson:"label" json:"label"`
	DataType      string    `bson:"data_type" json:"data_type"`     // "float" | "integer" | "boolean" | "string"
	AccessMode    string    `bson:"access_mode" json:"access_mode"` // "rw" | "telemetry_only" | "command_only"
	Unit          string    `bson:"unit" json:"unit"`
	DefaultValue  any       `bson:"default_value" json:"default_value"`
	CurrentValue  any       `bson:"current_value" json:"current_value"`
	LastUpdatedBy string    `bson:"last_updated_by" json:"last_updated_by"`
	UpdatedAt     time.Time `bson:"updated_at" json:"updated_at"`
	CreatedAt     time.Time `bson:"created_at" json:"created_at"`
}

// Dashboard matches the `dashboards` collection in docs/DB_SCHEMA.md.
type Dashboard struct {
	ID          string            `bson:"_id" json:"id"`
	ProjectID   string            `bson:"project_id" json:"project_id"`
	OwnerID     string            `bson:"owner_id" json:"owner_id"`
	GridColumns int               `bson:"grid_columns" json:"grid_columns"`
	Widgets     []DashboardWidget `bson:"widgets" json:"widgets"`
	UpdatedAt   time.Time         `bson:"updated_at" json:"updated_at"`
}

type DashboardWidget struct {
	ID          string         `bson:"id" json:"id"`
	Type        string         `bson:"type" json:"type"`
	Label       string         `bson:"label" json:"label"`
	VariableID  string         `bson:"variable_id" json:"variable_id"`
	VariableKey string         `bson:"variable_key" json:"variable_key"`
	Layout      WidgetLayout   `bson:"layout" json:"layout"`
	Config      map[string]any `bson:"config,omitempty" json:"config,omitempty"`
}

type WidgetLayout struct {
	X int `bson:"x" json:"x"`
	Y int `bson:"y" json:"y"`
	W int `bson:"w" json:"w"`
	H int `bson:"h" json:"h"`
}

// TelemetryPoint matches the `telemetry_history` Time Series collection in docs/DB_SCHEMA.md.
type TelemetryPoint struct {
	TS    time.Time     `bson:"ts" json:"ts"`
	Meta  TelemetryMeta `bson:"meta" json:"meta"`
	Value any           `bson:"value" json:"value"`
}

type TelemetryMeta struct {
	ProjectID   string `bson:"project_id" json:"project_id"`
	DeviceID    string `bson:"device_id" json:"device_id"`
	VariableKey string `bson:"variable_key" json:"variable_key"`
	Protocol    string `bson:"protocol" json:"protocol"` // "mqtt" | "http" | "ws"
}

// Automation matches the `automations` collection in docs/DB_SCHEMA.md.
type Automation struct {
	ID              string             `bson:"_id" json:"id"`
	ProjectID       string             `bson:"project_id" json:"project_id"`
	OwnerID         string             `bson:"owner_id" json:"owner_id"`
	Name            string             `bson:"name" json:"name"`
	Enabled         bool               `bson:"enabled" json:"enabled"`
	CooldownSec     int                `bson:"cooldown_sec" json:"cooldown_sec"`
	Trigger         AutomationTrigger  `bson:"trigger" json:"trigger"`
	Actions         []AutomationAction `bson:"actions" json:"actions"`
	RunCount        int                `bson:"run_count" json:"run_count"`
	LastTriggeredAt *time.Time         `bson:"last_triggered_at,omitempty" json:"last_triggered_at,omitempty"`
	CreatedAt       time.Time          `bson:"created_at" json:"created_at"`
}

type AutomationTrigger struct {
	Type        string `bson:"type" json:"type"` // "variable_condition" | "device_status"
	VariableKey string `bson:"variable_key,omitempty" json:"variable_key,omitempty"`
	Operator    string `bson:"operator,omitempty" json:"operator,omitempty"` // eq, neq, gt, gte, lt, lte
	Threshold   any    `bson:"threshold,omitempty" json:"threshold,omitempty"`
	DeviceID    string `bson:"device_id,omitempty" json:"device_id,omitempty"`
	Status      string `bson:"status,omitempty" json:"status,omitempty"` // online | offline
	DurationSec int    `bson:"duration_sec,omitempty" json:"duration_sec,omitempty"`
}

type AutomationAction struct {
	Type        string `bson:"type" json:"type"` // "set_variable" | "push_notification"
	VariableKey string `bson:"variable_key,omitempty" json:"variable_key,omitempty"`
	Value       any    `bson:"value,omitempty" json:"value,omitempty"`
	Message     string `bson:"message,omitempty" json:"message,omitempty"`
}

// EventLog matches the `event_logs` collection in docs/DB_SCHEMA.md.
type EventLog struct {
	ID         string         `bson:"_id" json:"id"`
	ProjectID  string         `bson:"project_id" json:"project_id"`
	Type       string         `bson:"type" json:"type"`
	SourceType string         `bson:"source_type" json:"source_type"`
	SourceName string         `bson:"source_name" json:"source_name"`
	Message    string         `bson:"message" json:"message"`
	Payload    map[string]any `bson:"payload,omitempty" json:"payload,omitempty"`
	TS         time.Time      `bson:"ts" json:"ts"`
}

// InternalTelemetry is the unified message emitted by all protocol adapters
// (mqtt, http, ws) per AGENTS.md & docs/API_CONTRACT.md.
type InternalTelemetry struct {
	ProjectID string
	DeviceID  string
	Protocol  string // "mqtt" | "http" | "ws"
	Values    map[string]any
	Timestamp time.Time
}

// DeviceCommand is the unified command envelope routed by CommandRouter to any adapter.
type DeviceCommand struct {
	CmdID    string `json:"cmd_id"`
	Variable string `json:"variable"`
	Value    any    `json:"value"`
}
