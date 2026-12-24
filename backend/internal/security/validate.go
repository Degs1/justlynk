package security

import (
	"fmt"
	"math"
	"regexp"
	"strconv"
	"strings"
)

var variableIdentifierRe = regexp.MustCompile(`^[a-z][a-z0-9_]{0,47}$`)

var validDataTypes = map[string]bool{
	"float":   true,
	"integer": true,
	"boolean": true,
	"string":  true,
}

var validAccessModes = map[string]bool{
	"rw":             true,
	"telemetry_only": true,
	"command_only":   true,
}

var validProtocols = map[string]bool{
	"mqtt": true,
	"http": true,
	"ws":   true,
}

var validWidgetTypes = map[string]bool{
	"value":       true,
	"gauge":       true,
	"chart":       true,
	"switch":      true,
	"slider":      true,
	"button":      true,
	"led":         true,
	"label":       true,
	"temperature": true,
	"joystick":    true,
	"image":       true,
	"map":         true,
}

func ValidVariableIdentifier(s string) bool {
	return variableIdentifierRe.MatchString(s)
}

func ValidDataType(s string) bool {
	return validDataTypes[s]
}

func ValidAccessMode(s string) bool {
	return validAccessModes[s]
}

func ValidProtocol(s string) bool {
	return validProtocols[s]
}

func ValidWidgetType(s string) bool {
	return validWidgetTypes[s]
}

// CoerceVariableValue validates and normalizes raw telemetry/command payloads to match data_type.
func CoerceVariableValue(dataType string, raw any) (any, error) {
	switch dataType {
	case "float":
		switch v := raw.(type) {
		case float64:
			if math.IsNaN(v) || math.IsInf(v, 0) {
				return nil, fmt.Errorf("invalid float value")
			}
			return v, nil
		case int:
			return float64(v), nil
		case int64:
			return float64(v), nil
		case string:
			f, err := strconv.ParseFloat(strings.TrimSpace(v), 64)
			if err != nil || math.IsNaN(f) || math.IsInf(f, 0) {
				return nil, fmt.Errorf("cannot parse %q as float", v)
			}
			return f, nil
		default:
			return nil, fmt.Errorf("expected float value")
		}

	case "integer":
		switch v := raw.(type) {
		case float64:
			if math.IsNaN(v) || math.IsInf(v, 0) {
				return nil, fmt.Errorf("invalid integer value")
			}
			return int64(math.Round(v)), nil
		case int:
			return int64(v), nil
		case int64:
			return v, nil
		case string:
			i, err := strconv.ParseInt(strings.TrimSpace(v), 10, 64)
			if err != nil {
				return nil, fmt.Errorf("cannot parse %q as integer", v)
			}
			return i, nil
		default:
			return nil, fmt.Errorf("expected integer value")
		}

	case "boolean":
		switch v := raw.(type) {
		case bool:
			return v, nil
		case string:
			switch strings.ToLower(strings.TrimSpace(v)) {
			case "true", "1", "on":
				return true, nil
			case "false", "0", "off":
				return false, nil
			default:
				return nil, fmt.Errorf("cannot parse %q as boolean", v)
			}
		case float64:
			return v != 0, nil
		default:
			return nil, fmt.Errorf("expected boolean value")
		}

	case "string":
		if raw == nil {
			return "", nil
		}
		s := fmt.Sprintf("%v", raw)
		if len(s) > 2048 {
			return nil, fmt.Errorf("string value exceeds 2048 bytes")
		}
		return s, nil

	default:
		return nil, fmt.Errorf("unsupported data_type: %s", dataType)
	}
}
