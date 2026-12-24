package httpapi

import (
	"net/http"
	"strings"
)

// TemplateVariableSpec describes a variable created when a project is seeded from a template.
type TemplateVariableSpec struct {
	Identifier   string `json:"identifier"`
	Label        string `json:"label"`
	DataType     string `json:"data_type"`
	AccessMode   string `json:"access_mode"`
	Unit         string `json:"unit,omitempty"`
	DefaultValue any    `json:"default_value"`
}

// TemplateWidgetSpec describes a dashboard widget seeded from a template.
type TemplateWidgetSpec struct {
	Type        string         `json:"type"`
	Label       string         `json:"label"`
	VariableKey string         `json:"variable_key"`
	W           int            `json:"w"`
	H           int            `json:"h"`
	Config      map[string]any `json:"config,omitempty"`
}

// ServerTemplate defines a built-in project template matching the mobile app catalog.
type ServerTemplate struct {
	ID               string                 `json:"id"`
	Name             string                 `json:"name"`
	ShortDescription string                 `json:"short_description"`
	FullDescription  string                 `json:"full_description"`
	Category         string                 `json:"category"`
	Protocols        []string               `json:"protocols"`
	HardwareBadge    string                 `json:"hardware_badge"`
	Icon             string                 `json:"icon"`
	Featured         bool                   `json:"featured"`
	Variables        []TemplateVariableSpec `json:"variables"`
	Widgets          []TemplateWidgetSpec   `json:"widgets"`
}

var builtInTemplates = []ServerTemplate{
	{
		ID:               "tpl_greenhouse",
		Name:             "Smart Greenhouse Kit",
		ShortDescription: "Automated irrigation & climate monitoring",
		FullDescription:  "Monitor temperature, humidity, and soil moisture with automated water pump control.",
		Category:         "Agriculture",
		Protocols:        []string{"mqtt", "http", "ws"},
		HardwareBadge:    "ESP32",
		Icon:             "leaf",
		Featured:         true,
		Variables: []TemplateVariableSpec{
			{Identifier: "temperature", Label: "Temperature", DataType: "float", AccessMode: "telemetry_only", Unit: "°C", DefaultValue: 27.4},
			{Identifier: "soil_moisture", Label: "Soil Moisture", DataType: "float", AccessMode: "rw", Unit: "%", DefaultValue: 64.0},
			{Identifier: "pump_status", Label: "Water Pump", DataType: "boolean", AccessMode: "rw", DefaultValue: true},
			{Identifier: "fan_rpm", Label: "Fan RPM", DataType: "integer", AccessMode: "command_only", Unit: "%", DefaultValue: int64(70)},
			{Identifier: "grow_light", Label: "Grow Light", DataType: "boolean", AccessMode: "rw", DefaultValue: true},
		},
		Widgets: []TemplateWidgetSpec{
			{Type: "temperature", Label: "Temperature", VariableKey: "temperature", W: 1, H: 1, Config: map[string]any{"unit": "°C", "trend": "+0.4 °C / 1h"}},
			{Type: "gauge", Label: "Soil Moisture", VariableKey: "soil_moisture", W: 1, H: 1, Config: map[string]any{"unit": "%", "min": 0, "max": 100}},
			{Type: "switch", Label: "Water Pump", VariableKey: "pump_status", W: 1, H: 1},
			{Type: "led", Label: "Grow Light", VariableKey: "grow_light", W: 1, H: 1},
			{Type: "chart", Label: "Climate Trend", VariableKey: "temperature", W: 2, H: 1},
			{Type: "slider", Label: "Fan Speed", VariableKey: "fan_rpm", W: 2, H: 1, Config: map[string]any{"unit": "%", "min": 0, "max": 100}},
		},
	},
	{
		ID:               "tpl_power_monitor",
		Name:             "Home Power Monitor",
		ShortDescription: "Gauge, Chart, Value · Voltage/Current/Watt",
		FullDescription:  "Track household line voltage, live current draw, and total wattage with a remote breaker toggle.",
		Category:         "Energy",
		Protocols:        []string{"mqtt", "http"},
		HardwareBadge:    "ESP32",
		Icon:             "bolt",
		Variables: []TemplateVariableSpec{
			{Identifier: "voltage", Label: "Line Voltage", DataType: "float", AccessMode: "telemetry_only", Unit: "V", DefaultValue: 221.4},
			{Identifier: "current_a", Label: "Current Draw", DataType: "float", AccessMode: "telemetry_only", Unit: "A", DefaultValue: 4.8},
			{Identifier: "wattage", Label: "Power Usage", DataType: "integer", AccessMode: "telemetry_only", Unit: "W", DefaultValue: int64(1062)},
			{Identifier: "breaker_on", Label: "Main Relay", DataType: "boolean", AccessMode: "rw", DefaultValue: true},
		},
		Widgets: []TemplateWidgetSpec{
			{Type: "gauge", Label: "Line Voltage", VariableKey: "voltage", W: 1, H: 1, Config: map[string]any{"unit": "V", "min": 180, "max": 250}},
			{Type: "value", Label: "Power Usage", VariableKey: "wattage", W: 1, H: 1, Config: map[string]any{"unit": "W", "led_label": "Load Active"}},
			{Type: "chart", Label: "Load Trend", VariableKey: "wattage", W: 2, H: 1},
			{Type: "switch", Label: "Main Relay", VariableKey: "breaker_on", W: 1, H: 1},
		},
	},
	{
		ID:               "tpl_water_tank",
		Name:             "Water Tank Level Control",
		ShortDescription: "Gauge, Switch, LED · Ultrasonic · Auto pump",
		FullDescription:  "Read ultrasonic water tank level continuously and automate refill pump control with overflow warning LED.",
		Category:         "Smart Home",
		Protocols:        []string{"mqtt"},
		HardwareBadge:    "ESP8266",
		Icon:             "droplet",
		Variables: []TemplateVariableSpec{
			{Identifier: "tank_level", Label: "Tank Level", DataType: "integer", AccessMode: "telemetry_only", Unit: "%", DefaultValue: int64(72)},
			{Identifier: "pump_relay", Label: "Refill Pump", DataType: "boolean", AccessMode: "rw", DefaultValue: false},
			{Identifier: "overflow_led", Label: "Overflow Alert", DataType: "boolean", AccessMode: "telemetry_only", DefaultValue: false},
		},
		Widgets: []TemplateWidgetSpec{
			{Type: "gauge", Label: "Tank Level", VariableKey: "tank_level", W: 1, H: 1, Config: map[string]any{"unit": "%", "min": 0, "max": 100, "warn_below": 20}},
			{Type: "switch", Label: "Refill Pump", VariableKey: "pump_relay", W: 1, H: 1},
			{Type: "led", Label: "Overflow Alert", VariableKey: "overflow_led", W: 1, H: 1},
			{Type: "button", Label: "Prime Pump", VariableKey: "pump_relay", W: 1, H: 1, Config: map[string]any{"command_value": true}},
		},
	},
	{
		ID:               "tpl_rc_rover",
		Name:             "RC Rover Controller",
		ShortDescription: "Joystick, Image stream, GPS Map pin",
		FullDescription:  "Low-latency WebSocket cockpit for wheeled rovers with directional joystick, live camera feed, and GPS tracking.",
		Category:         "Robotics",
		Protocols:        []string{"ws"},
		HardwareBadge:    "ESP32-CAM",
		Icon:             "compass",
		Variables: []TemplateVariableSpec{
			{Identifier: "drive_vector", Label: "Drive Vector", DataType: "string", AccessMode: "command_only", DefaultValue: "0,0"},
			{Identifier: "cam_stream", Label: "Camera Snapshot", DataType: "string", AccessMode: "telemetry_only", DefaultValue: ""},
			{Identifier: "gps_coords", Label: "Rover Location", DataType: "string", AccessMode: "telemetry_only", DefaultValue: "-6.2088, 106.8456"},
			{Identifier: "horn_btn", Label: "Signal Horn", DataType: "boolean", AccessMode: "command_only", DefaultValue: false},
		},
		Widgets: []TemplateWidgetSpec{
			{Type: "image", Label: "Camera Feed", VariableKey: "cam_stream", W: 2, H: 1},
			{Type: "joystick", Label: "Drive Control", VariableKey: "drive_vector", W: 2, H: 2},
			{Type: "map", Label: "GPS Pin", VariableKey: "gps_coords", W: 2, H: 1},
			{Type: "button", Label: "Signal Horn", VariableKey: "horn_btn", W: 1, H: 1},
		},
	},
	{
		ID:               "tpl_room_climate",
		Name:             "Room Climate & Air Quality",
		ShortDescription: "Temperature, Chart, Alert automation",
		FullDescription:  "Keep indoor spaces healthy with continuous temperature, relative humidity, and CO2 monitoring.",
		Category:         "Smart Home",
		Protocols:        []string{"mqtt"},
		HardwareBadge:    "ESP32",
		Icon:             "home",
		Variables: []TemplateVariableSpec{
			{Identifier: "temperature", Label: "Room Temp", DataType: "float", AccessMode: "telemetry_only", Unit: "°C", DefaultValue: 24.6},
			{Identifier: "co2_ppm", Label: "CO2 Level", DataType: "integer", AccessMode: "telemetry_only", Unit: "ppm", DefaultValue: int64(612)},
			{Identifier: "humidity", Label: "Humidity", DataType: "integer", AccessMode: "telemetry_only", Unit: "%", DefaultValue: int64(54)},
			{Identifier: "air_alert", Label: "Vent Alert", DataType: "boolean", AccessMode: "telemetry_only", DefaultValue: false},
		},
		Widgets: []TemplateWidgetSpec{
			{Type: "temperature", Label: "Room Temp", VariableKey: "temperature", W: 1, H: 1, Config: map[string]any{"unit": "°C", "trend": "Optimal"}},
			{Type: "value", Label: "CO2 Level", VariableKey: "co2_ppm", W: 1, H: 1, Config: map[string]any{"unit": "ppm", "led_label": "Good Air"}},
			{Type: "chart", Label: "Climate History", VariableKey: "temperature", W: 2, H: 1},
			{Type: "led", Label: "Vent Alert", VariableKey: "air_alert", W: 1, H: 1},
		},
	},
}

// FindBuiltInTemplate returns a copy of the built-in template matching id.
func FindBuiltInTemplate(id string) (ServerTemplate, bool) {
	target := strings.TrimSpace(id)
	for _, tpl := range builtInTemplates {
		if tpl.ID == target {
			return tpl, true
		}
	}
	return ServerTemplate{}, false
}

type TemplatesHandlers struct{}

func NewTemplatesHandlers() *TemplatesHandlers {
	return &TemplatesHandlers{}
}

// HandleList serves GET /api/v1/templates?category=&q=.
func (h *TemplatesHandlers) HandleList(w http.ResponseWriter, r *http.Request) {
	category := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("category")))
	q := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("q")))
	if len([]rune(q)) > 128 {
		WriteError(w, http.StatusBadRequest, "INVALID_QUERY", "Search query exceeds 128 characters", nil)
		return
	}

	out := make([]ServerTemplate, 0, len(builtInTemplates))
	for _, tpl := range builtInTemplates {
		if category != "" && category != "all" && strings.ToLower(tpl.Category) != category {
			continue
		}
		if q != "" {
			hay := strings.ToLower(tpl.Name + " " + tpl.ShortDescription + " " + tpl.FullDescription + " " + tpl.Category + " " + tpl.HardwareBadge)
			if !strings.Contains(hay, q) {
				continue
			}
		}
		out = append(out, tpl)
	}

	WriteJSON(w, http.StatusOK, map[string]any{"templates": out})
}
