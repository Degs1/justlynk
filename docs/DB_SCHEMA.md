JustLynk — MongoDB Schema Specification

Dokumen ini menjadi acuan tunggal struktur dokumen dan index MongoDB untuk backend Go dan serialisasi model di Flutter.

1. users

{
  "_id": "usr_01JFX9K2M...",
  "email": "alex@example.com",
  "name": "Alex Mercer",
  "avatar_url": "https://lh3.googleusercontent.com/...",
  "oauth_provider": "google",
  "oauth_subject": "110248495921238986420",
  "preferences": {
    "theme": "dark",
    "accent_color": "#A3E635",
    "temp_unit": "C",
    "push_enabled": true
  },
  "fcm_tokens": ["fcm_token_android_1"],
  "created_at": "2026-12-23T08:00:00Z",
  "updated_at": "2026-12-23T08:00:00Z"
}


Indexes:

{ "oauth_provider": 1, "oauth_subject": 1 } (unique)

{ "email": 1 } (unique)

2. refresh_tokens

{
  "_id": "rtk_01JFX9...",
  "user_id": "usr_01JFX9K2M...",
  "token_hash": "<sha256_hex>",
  "device_info": "Android 16 · Xiaomi",
  "expires_at": "2027-01-22T08:00:00Z",
  "revoked": false,
  "created_at": "2026-12-23T08:00:00Z"
}


Indexes:

{ "token_hash": 1 } (unique)

{ "expires_at": 1 } (TTL expireAfterSeconds: 0)

3. projects

{
  "_id": "prj_7k29xm",
  "owner_id": "usr_01JFX9K2M...",
  "name": "Smart Greenhouse",
  "description": "Automated hydroponic & soil monitoring setup",
  "icon": "leaf",
  "project_key": {
    "hash": "<sha256_hex>",
    "last4": "8f3a",
    "scopes": ["telemetry:write", "command:read"],
    "created_at": "2026-12-23T08:00:00Z"
  },
  "settings": {
    "allowed_protocols": ["mqtt", "http", "ws"],
    "offline_timeout_sec": 60
  },
  "last_telemetry_at": "2026-12-23T08:15:00Z",
  "created_at": "2026-12-23T08:00:00Z",
  "updated_at": "2026-12-23T08:15:00Z"
}


Indexes:

{ "owner_id": 1, "last_telemetry_at": -1 } (untuk Live Page mengambil project dengan telemetry terbaru)

4. devices

{
  "_id": "dev_9f4a21c",
  "project_id": "prj_7k29xm",
  "owner_id": "usr_01JFX9K2M...",
  "name": "ESP32-Greenhouse-01",
  "hardware_tag": "ESP32",
  "secret_hash": "<sha256_hex>",
  "secret_last4": "zT5b",
  "status": "online",
  "active_protocol": "mqtt",
  "last_seen_at": "2026-12-23T08:19:56Z",
  "created_at": "2026-12-23T08:00:00Z"
}


Enum status: "online" | "offline"

Enum active_protocol: "mqtt" | "http" | "ws" | null

Indexes:

{ "project_id": 1 }

{ "secret_hash": 1 } (unique)

{ "status": 1, "last_seen_at": 1 } (untuk background worker offline timeout)

5. variables

{
  "_id": "var_01JFX...",
  "project_id": "prj_7k29xm",
  "owner_id": "usr_01JFX9K2M...",
  "identifier": "soil_moisture",
  "label": "Soil Moisture",
  "data_type": "float",
  "access_mode": "rw",
  "unit": "%",
  "default_value": 0.0,
  "current_value": 64.0,
  "last_updated_by": "dev_9f4a21c",
  "updated_at": "2026-12-23T08:19:56Z",
  "created_at": "2026-12-23T08:00:00Z"
}


Enum data_type: "float" | "integer" | "boolean" | "string"

Enum access_mode: "rw" | "telemetry_only" | "command_only"

Indexes:

{ "project_id": 1, "identifier": 1 } (unique)

6. dashboards

Satu dokumen per project untuk MVP (struktur mendukung multi-dashboard di masa depan).

{
  "_id": "dsh_01JFX...",
  "project_id": "prj_7k29xm",
  "owner_id": "usr_01JFX9K2M...",
  "grid_columns": 2,
  "widgets": [
    {
      "id": "wdg_01",
      "type": "gauge",
      "label": "Soil Moisture",
      "variable_id": "var_01JFX...",
      "variable_key": "soil_moisture",
      "layout": { "x": 1, "y": 0, "w": 1, "h": 1 },
      "config": {
        "unit": "%",
        "min": 0,
        "max": 100,
        "decimals": 0,
        "warn_below": 30
      }
    }
  ],
  "updated_at": "2026-12-23T08:10:00Z"
}


Enum widgets[].type: "value" | "gauge" | "chart" | "switch" | "slider" | "button" | "led" | "label" | "temperature" | "joystick" | "image" | "map"

Indexes:

{ "project_id": 1 } (unique)

7. telemetry_history (MongoDB Time Series Collection)

Collection Options: timeseries: { timeField: "ts", metaField: "meta", granularity: "seconds" }, expireAfterSeconds: 2592000 (30 hari default).

{
  "ts": "2026-12-23T08:19:56Z",
  "meta": {
    "project_id": "prj_7k29xm",
    "device_id": "dev_9f4a21c",
    "variable_key": "soil_moisture",
    "protocol": "mqtt"
  },
  "value": 64.0
}


Indexes:

{ "meta.project_id": 1, "meta.variable_key": 1, "ts": -1 }

8. automations

{
  "_id": "aut_01JFX...",
  "project_id": "prj_7k29xm",
  "owner_id": "usr_01JFX9K2M...",
  "name": "Auto-Water Dry Soil",
  "enabled": true,
  "cooldown_sec": 300,
  "trigger": {
    "type": "variable_condition",
    "variable_key": "soil_moisture",
    "operator": "lt",
    "threshold": 35
  },
  "actions": [
    {
      "type": "set_variable",
      "variable_key": "pump_status",
      "value": true
    }
  ],
  "run_count": 14,
  "last_triggered_at": "2026-12-23T06:10:00Z",
  "created_at": "2026-12-23T08:00:00Z"
}


Trigger type:

"variable_condition" (operator: eq, neq, gt, gte, lt, lte)

"device_status" (status: online | offline, duration_sec)

Action type: "set_variable" | "push_notification"

Indexes:

{ "project_id": 1, "enabled": 1 }

9. event_logs

{
  "_id": "evt_01JFX...",
  "project_id": "prj_7k29xm",
  "type": "command",
  "source_type": "user",
  "source_name": "Dashboard",
  "message": "pump_status -> true",
  "payload": { "variable": "pump_status", "value": true },
  "ts": "2026-12-23T08:14:08Z"
}


Enum type: "connected" | "disconnected" | "telemetry" | "command" | "automation" | "auth_failure" | "error"

Indexes:

{ "project_id": 1, "ts": -1 }

{ "project_id": 1, "type": 1, "ts": -1 }

{ "ts": 1 } (TTL expireAfterSeconds: 2592000)