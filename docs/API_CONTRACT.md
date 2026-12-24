JustLynk — API & Protocol Contract (v1)

Dokumen ini mengunci kontrak REST API, WebSocket real-time untuk aplikasi Flutter, serta format pesan untuk 3 Protocol Adapter perangkat (MQTT, HTTP, WebSocket).

1. Conventions & Error Envelope

Base URL: https://<host>/api/v1 (Official Cloud: https://api.justlynk.cloud/api/v1)

Auth Header (Mobile App): Authorization: Bearer <access_token>

Standard Error Response:

{
  "error": {
    "code": "DEVICE_OFFLINE",
    "message": "Target device is currently offline",
    "details": {}
  }
}


2. Server Discovery & OAuth Endpoints (Public)

GET /server/info

Digunakan oleh Splash Screen dan Server Selection (Test Connection).

{
  "name": "JustLynk Official Cloud",
  "version": "1.0.0",
  "deployment": "official_cloud",
  "oauth_providers": ["google", "github"],
  "endpoints": {
    "ws_app": "wss://api.justlynk.cloud/ws/app",
    "mqtt_tls": "mqtts://mqtt.justlynk.cloud:8883",
    "ws_device": "wss://api.justlynk.cloud/ws/device"
  }
}


POST /auth/oauth

Request:

{
  "provider": "google",
  "id_token": "<google_oidc_id_token>",
  "device_info": "Android 16 · Xiaomi"
}


Response 200 OK:

{
  "access_token": "<jwt>",
  "refresh_token": "<opaque_token>",
  "expires_in": 900,
  "is_new_user": false,
  "user": {
    "id": "usr_01JFX9K2M...",
    "email": "alex@example.com",
    "name": "Alex Mercer",
    "avatar_url": "https://..."
  }
}


POST /auth/refresh & POST /auth/logout

POST /auth/refresh — Body { "refresh_token": "..." } → menerbitkan access_token dan refresh_token baru (token rotation).

POST /auth/logout — Body { "refresh_token": "..." } → mencabut sesi.

3. Core App REST Endpoints (Protected — Bearer JWT)

Module / Screen

Method & Path

Fungsi Utama

Live Page

GET /live

Mengembalikan 1 project dengan last_telemetry_at terbaru + ringkasan widget, device online, dan 5 activity terakhir

Projects

GET /projects?q=&sort=

List project milik user + jumlah device online



POST /projects

Buat project baru (name, description, icon, opsional template_id)



GET /projects/:pid

Detail project



PATCH /projects/:pid

Update nama, deskripsi, protocol toggles, offline timeout



POST /projects/:pid/key/rotate

Rotasi project key (return raw secret 1x)



DELETE /projects/:pid

Hapus project beserta seluruh resource turunannya

Dashboard

GET /projects/:pid/dashboard

Ambil layout grid + array widgets + nilai variable terkini



PUT /projects/:pid/dashboard

Simpan seluruh perubahan dari Dashboard Builder

Variables

GET /projects/:pid/variables?type=&q=

List variables + current_value + jumlah widget terhubung



POST /projects/:pid/variables

Buat variable baru (identifier, label, data_type, access_mode, unit, default_value)



PATCH /projects/:pid/variables/:vid

Update metadata variable



DELETE /projects/:pid/variables/:vid

Hapus variable



GET /projects/:pid/variables/:key/history?range=24h

Data historis untuk widget Chart (1h, 6h, 24h, 7d)

Commands

POST /projects/:pid/variables/:key/command

Kirim nilai kontrol ({ "value": true }) ke perangkat via adapter aktif

Devices

GET /projects/:pid/devices

List perangkat & status online/offline



POST /projects/:pid/devices

Register device → return raw device_secret 1x + quick connect config



POST /projects/:pid/devices/:did/rotate-secret

Generate secret pengganti (langsung cabut secret lama)



DELETE /projects/:pid/devices/:did

Cabut akses & hapus device

Activity

GET /projects/:pid/activity?range=24h

Metrik scoped 1 project (telemetry_count, command_count, protocol_split, series[], recent_events[])

Automations

GET /projects/:pid/automations

List rule automation



POST /projects/:pid/automations

Buat rule IF → THEN baru



PATCH /projects/:pid/automations/:aid

Edit rule atau toggle enabled: true/false



DELETE /projects/:pid/automations/:aid

Hapus rule

Event Logs

GET /projects/:pid/logs?type=&q=&cursor=&limit=50

Cursor-paginated event logs

Templates

GET /templates?category=&q=

Daftar template bawaan server

User Prefs

GET /me & PATCH /me/preferences

Sync theme, custom accent color, unit, dan FCM token

4. Mobile App Real-Time WebSocket (/ws/app)

Dipakai oleh Live Page, Project Dashboard, dan Event Logs (Live Tail).

Connect: wss://<host>/ws/app?token=<access_token>

Client → Server (Subscribe Project):

{ "type": "subscribe", "project_id": "prj_7k29xm", "channels": ["variables", "devices", "logs"] }


Client → Server (Fast Command dari Switch/Slider/Joystick):

{ "type": "command", "req_id": "c_101", "project_id": "prj_7k29xm", "variable": "pump_status", "value": true }


Server → Client Events:

// 1. Variable updated
{ "type": "var_update", "project_id": "prj_7k29xm", "variable": "temperature", "value": 27.4, "device_id": "dev_9f4a21c", "ts": "2026-12-23T08:19:56Z" }

// 2. Device status changed
{ "type": "device_status", "project_id": "prj_7k29xm", "device_id": "dev_9f4a21c", "status": "online", "protocol": "mqtt", "ts": "2026-12-23T08:19:56Z" }

// 3. Command acknowledgment / failure
{ "type": "cmd_ack", "req_id": "c_101", "status": "delivered" }

// 4. Live tail event log
{ "type": "event_log", "event": { "id": "evt_01", "type": "telemetry", "source_name": "ESP32-Greenhouse-01", "message": "temperature=27.4", "ts": "2026-12-23T08:19:56Z" } }


5. Device Protocol Adapters (Unified Internal Message)

Semua adapter menerjemahkan pesan masuk menjadi satu Go struct internal yang seragam sebelum diproses Telemetry Engine:

type InternalTelemetry struct {
    ProjectID string
    DeviceID  string
    Protocol  string         // "mqtt" | "http" | "ws"
    Values    map[string]any // key = variable identifier
    Timestamp time.Time
}


A. MQTT Adapter (mqtts://<host>:8883)

Auth: Username = <device_id>, Password = <device_secret>

Publish Telemetry: justlynk/{project_id}/{device_id}/telemetry

{ "temperature": 27.4, "soil_moisture": 64 }


Subscribe Command: justlynk/{project_id}/{device_id}/command

{ "cmd_id": "c_101", "variable": "pump_status", "value": true }


B. HTTP Adapter (https://<host>/api/v1/ingest)

Auth Headers: X-Device-ID: dev_9f4a21c dan X-Device-Secret: jk_dev_...

Send Telemetry: POST /api/v1/ingest/telemetry

{ "values": { "temperature": 27.4, "soil_moisture": 64 } }


Response (200 OK) — piggyback pending commands:

{
  "ok": true,
  "commands": [
    { "cmd_id": "c_101", "variable": "pump_status", "value": true }
  ]
}


C. WebSocket Device Adapter (wss://<host>/ws/device)

Auth Headers (handshake): X-Device-ID & X-Device-Secret

Device → Server: { "type": "telemetry", "values": { "joystick_x": 0.8, "joystick_y": -0.2 } }

Server → Device: { "type": "command", "cmd_id": "c_101", "variable": "pump_status", "value": true }