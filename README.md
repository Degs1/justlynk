<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./docs/assets/logo-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="./docs/assets/logo-light.png">
  <img alt="JustLynk Logo" src="./docs/assets/logo-dark.png" width="112" height="112">
</picture>

# JustLynk

**Connect. Monitor. Control.**  
Cloud-native, multi-protocol IoT dashboard & device control platform — built with **Go**, **MongoDB 7**, embedded **Mochi-MQTT**, and **Flutter**.

[![Go](https://img.shields.io/badge/Go-1.26.12-00ADD8?style=flat-square&logo=go&logoColor=white)](https://go.dev/)
[![Flutter](https://img.shields.io/badge/Flutter-3.x_Android-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)
[![MongoDB](https://img.shields.io/badge/MongoDB-7_Time_Series-47A248?style=flat-square&logo=mongodb&logoColor=white)](https://www.mongodb.com/)
[![MQTT](https://img.shields.io/badge/MQTT-Embedded_Mochi-660066?style=flat-square&logo=eclipsemosquitto&logoColor=white)](https://github.com/mochi-mqtt/server)
[![CVEs](https://img.shields.io/badge/govulncheck-0_vulnerabilities-22C55E?style=flat-square)](./AUDIT_REPORT.md)
[![SAST](https://img.shields.io/badge/gosec-0_issues-22C55E?style=flat-square)](./AUDIT_REPORT.md)

[Features](#-features) · [Architecture](#-architecture) · [Quick Start](#-quick-start-self-hosted-with-docker) · [Mobile App](#-mobile-app-flutter) · [Connect Devices](#-connecting-devices) · [Security](#-security--performance) · [Docs](#-documentation)

</div>

---

## ✨ Features

| Feature | Description |
| --- | --- |
| **Cloud-First, Multi-Protocol** | Unified device ingestion & 2-way command routing over **MQTT** (`:1883` / `:8883`), **HTTP REST**, and **WebSocket** (`/ws/device`) — zero LAN/Bluetooth lock-in. |
| **12-Widget Drag & Drop Builder** | Snap-to-grid dashboard builder with corner resize, undo/redo, live preview, and 12 widgets: Value, Gauge, Chart (`fl_chart`), Switch, Slider, Button, LED, Label, Temperature, Joystick, Image, and Map. |
| **Server Selection First** | Switch dynamically between **Official Cloud** and any **Self-Hosted** JustLynk instance right from the pre-login screen with live `/api/v1/server/info` ping checks. |
| **OAuth-Only & One-Time Secrets** | Zero passwords stored. Users sign in via **Google OIDC** (`id_token` → short-lived JWT + atomic rotating refresh token). Device secrets (`jk_dev_...`) & project keys (`jk_prj_...`) are shown **once** and stored as SHA-256 hash + `last4`. |
| **Automations, Logs & Alerts** | Async event-driven automation rules (`eq/neq/gt/gte/lt/lte`, cooldown guard), cursor-paginated event logs with live tail, activity charts, project templates, and native Android heads-up notifications. |
| **Single-Binary Self-Hosted** | Embedded Mochi-MQTT broker + Go HTTP/WS server in one Docker image. Deploy anywhere with `docker compose up -d --build`. |

---

## 🏗 Architecture

```mermaid
flowchart LR
    ESP["ESP32 / IoT Devices"] -->|"MQTT :1883 / :8883"| MQTT["Mochi-MQTT Adapter"]
    ESP -->|"POST /api/v1/ingest/telemetry"| HTTP["HTTP Ingest Adapter"]
    ESP -->|"WSS /ws/device"| WSD["WS Device Adapter"]

    MQTT --> ENG["TelemetryEngine & CommandRouter"]
    HTTP --> ENG
    WSD --> ENG

    ENG -->|"In-Memory Batcher"| DB[("MongoDB 7 (Time Series)")]
    ENG -->|"Async Cooldown Queue"| AUTO["AutomationEvaluator"]
    ENG -->|"Real-Time Broadcast"| HUB["App WS Hub (/ws/app)"]
    HUB <--> APP["Flutter Mobile App"]
```

All protocols share the exact same `InternalTelemetry` and `CommandRouter` pipeline — business logic, variable validation, automation rules, and event logging stay 100% protocol-agnostic.

---

## 🚀 Quick Start (Self-Hosted with Docker)

### Prerequisites
- [Docker Engine](https://docs.docker.com/get-docker/) + Docker Compose v2
- *(Optional)* Google Cloud OAuth Client IDs (Web + Android) for mobile sign-in

### 1. Clone & Configure Environment
```bash
git clone https://github.com/Degs1/justlynk.git
cd justlynk
cp .env.example .env
```

Edit `.env` and set at minimum:
- `JWT_SECRET` — generate a strong 32+ byte random string:
  ```bash
  openssl rand -base64 48
  ```
- `GOOGLE_OAUTH_CLIENT_ID` — your Google Cloud **Web Application** OAuth Client ID (exposed safely to the app via `GET /api/v1/server/info`).
- `MONGO_ROOT_PASSWORD` — change from the local dev default before exposing to a server.

### 2. Start the Stack
```bash
docker compose up -d --build
```

### 3. Verify Services
```bash
docker compose ps
curl http://localhost:8080/healthz
# Expected: {"status":"ok"}

curl http://localhost:8080/api/v1/server/info
```

Default ports:
- **HTTP REST & WebSocket (`/ws/app`, `/ws/device`):** `8080`
- **Embedded MQTT Broker (Plaintext):** `1883`
- **Embedded MQTT Broker (TLS, when cert/key configured):** `8883`
- **MongoDB 7:** bound strictly to `127.0.0.1:27017`

---

## 🔐 Google OAuth Setup

JustLynk uses **OAuth-only authentication** (no email/password database).

1. Open [Google Cloud Console](https://console.cloud.google.com/) → **APIs & Services → Credentials**.
2. Create an OAuth Client ID of type **Web application** and paste its ID into `.env` as `GOOGLE_OAUTH_CLIENT_ID`.
3. Create an OAuth Client ID of type **Android**:
   - **Package name:** `dev.justlynk.justlynk`
   - **SHA-1 certificate fingerprint:** get your debug SHA-1 with:
     ```bash
     cd mobile/android && ./gradlew signingReport
     ```
   *(The Android Client ID does **not** go into `.env` — Google Play Services verifies it automatically via package name + SHA-1.)*

---

## 📱 Mobile App (Flutter)

### Prerequisites
- Flutter 3.x (Android target)
- Android SDK + physical Android device (or emulator)

### Build & Run
```bash
cd mobile
flutter pub get
flutter build apk --debug --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

### Connecting to Your Local Server
- **Via Wi-Fi / LAN IP:** In the app's **Server Selection → Self-Hosted**, enter `http://<YOUR_LAPTOP_IP>:8080` *(cleartext HTTP to RFC1918 LAN IPs is permitted in `debug` builds only; release builds enforce HTTPS)*.
- **Via USB cable (`adb reverse`):**
  ```bash
  adb reverse tcp:8080 tcp:8080
  adb reverse tcp:1883 tcp:1883
  ```
  Then enter `http://localhost:8080` in Server Selection.

### First Flow Inside the App
1. **Sign In** with Google.
2. Open **Projects → Create Project** (or start from **Templates**).
3. Under **Variables**, create keys like `temperature` (`float`, `telemetry_only`), `soil_moisture` (`float`, `rw`), and `pump_status` (`boolean`, `rw`).
4. Under **Devices → Register Device**, copy your `dev_...` ID and one-time `jk_dev_...` secret.
5. Connect your ESP32 or run the Python simulator below to watch telemetry update live!

---

## 🔌 Connecting Devices

### 1. Virtual ESP32 Simulator (No Hardware Needed)
Zero-dependency Python 3 script supporting all 3 protocols:

```bash
# MQTT (recommended for lowest latency 2-way control)
python scripts/sim_device.py --protocol mqtt \
  --mqtt-host localhost --mqtt-port 1883 \
  --project-id prj_xxxxxx --device-id dev_xxxxxxx --secret jk_dev_xxxxxxxx

# HTTP REST (with piggybacked command delivery)
python scripts/sim_device.py --protocol http \
  --base-url http://localhost:8080 \
  --project-id prj_xxxxxx --device-id dev_xxxxxxx --secret jk_dev_xxxxxxxx

# WebSocket (/ws/device)
python scripts/sim_device.py --protocol ws \
  --ws-url ws://localhost:8080/ws/device \
  --project-id prj_xxxxxx --device-id dev_xxxxxxx --secret jk_dev_xxxxxxxx
```

### 2. Real ESP32 — MQTT (`PubSubClient` + `ArduinoJson`)
- **Username:** `dev_xxxxxxx`
- **Password:** `jk_dev_xxxxxxxx`
- **Publish Topic:** `justlynk/{project_id}/{device_id}/telemetry`
- **Subscribe Topic:** `justlynk/{project_id}/{device_id}/command`

```cpp
#include <WiFi.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>

const char* WIFI_SSID   = "YOUR_WIFI";
const char* WIFI_PASS   = "YOUR_WIFI_PASSWORD";

const char* MQTT_HOST   = "192.168.1.12";   // Your JustLynk server IP or domain
const int   MQTT_PORT   = 1883;             // Use 8883 with WiFiClientSecure for TLS
const char* PROJECT_ID  = "prj_xxxxxx";
const char* DEVICE_ID   = "dev_xxxxxxx";
const char* DEVICE_SEC  = "jk_dev_xxxxxxxx";

WiFiClient espClient;
PubSubClient mqtt(espClient);
String telemetryTopic = String("justlynk/") + PROJECT_ID + "/" + DEVICE_ID + "/telemetry";
String commandTopic   = String("justlynk/") + PROJECT_ID + "/" + DEVICE_ID + "/command";

void onCommand(char* topic, byte* payload, unsigned int length) {
  JsonDocument doc;
  if (deserializeJson(doc, payload, length) == DeserializationError::Ok) {
    const char* var = doc["variable"];
    if (strcmp(var, "pump_status") == 0) {
      bool on = doc["value"].as<bool>();
      Serial.printf("Command -> pump_status = %s\n", on ? "ON" : "OFF");
      // digitalWrite(RELAY_PIN, on ? HIGH : LOW);
    }
  }
}

void ensureConnected() {
  while (!mqtt.connected()) {
    String clientId = String("esp32_") + DEVICE_ID;
    if (mqtt.connect(clientId.c_str(), DEVICE_ID, DEVICE_SEC)) {
      mqtt.subscribe(commandTopic.c_str());
    } else {
      delay(2000);
    }
  }
}

void setup() {
  Serial.begin(115200);
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  while (WiFi.status() != WL_CONNECTED) delay(300);
  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setCallback(onCommand);
}

void loop() {
  ensureConnected();
  mqtt.loop();

  static unsigned long lastPub = 0;
  if (millis() - lastPub >= 2000) {
    lastPub = millis();
    JsonDocument doc;
    doc["temperature"] = 27.4;
    doc["soil_moisture"] = 64.0;
    char buf[128];
    serializeJson(doc, buf);
    mqtt.publish(telemetryTopic.c_str(), buf);
  }
}
```

### 3. HTTP REST Ingest
```bash
curl -X POST http://localhost:8080/api/v1/ingest/telemetry \
  -H "Content-Type: application/json" \
  -H "X-Device-ID: dev_xxxxxxx" \
  -H "X-Device-Secret: jk_dev_xxxxxxxx" \
  -d '{"values":{"temperature":27.4,"soil_moisture":64}}'
```
Response includes any queued commands for polling/low-power devices:
```json
{
  "ok": true,
  "accepted": 2,
  "commands": [
    { "cmd_id": "c_5q5bxt", "variable": "pump_status", "value": true }
  ]
}
```

### 4. WebSocket Device Adapter (`/ws/device`)
Connect with headers `X-Device-ID` and `X-Device-Secret`:
- Send telemetry: `{"type":"telemetry","values":{"temperature":27.4}}`
- Receive command: `{"type":"command","cmd_id":"c_...","variable":"pump_status","value":true}`

---

## 🛡 Security & Performance

JustLynk underwent a full 4-phase audit (`govulncheck`, `gosec`, `gitleaks`, `go test -race`, `k6`, custom Go MQTT benchmarker, and `pprof` leak checks). See [AUDIT_REPORT.md](./AUDIT_REPORT.md) for full Before vs After numbers.

| Metric | Result |
| --- | --- |
| `govulncheck ./...` | **0 vulnerabilities** (`go 1.26.12`) |
| `gosec` (production code) | **0 issues** (`0` `#nosec`) |
| `gitleaks dir . --redact` | **0 secret leaks** |
| `go test -race -count=1 ./...` | **7/7 packages PASS, 0 data races** (incl. BOLA/IDOR, JWT, replay race, TOCTOU quota race, CSWSH, MQTT ACL/hijack) |
| MQTT Load (`150` devices + 3× reconnect storm) | **6,000/6,000** pub OK (`588 msg/s`), connect `p95` **9.44 ms**, **450/450** storm OK |
| `k6` Mixed HTTP + WS (`30` HTTP + `15` WS VUs) | HTTP `p95` **4.91 ms**, **32,026** WS msgs, **0 WS errors** |
| Goroutine Leak Check (`idle → peak → +15s`) | `33 → 94 → 33` (**0 leak**) |

Key defenses built in:
- Atomic refresh-token rotation (`FindOneAndUpdate`) & `Cache-Control: no-store`.
- Strict `owner_id` scoping on every REST route and `/ws/app` subscription.
- Trusted-proxy-only `ClientIP` (prevents `X-Forwarded-For` rate-limit spoofing).
- Striped `KeyedMutex` preventing parallel quota-bypass TOCTOU races.
- Mobile-safe CSWSH `Origin` validation, per-user WS cap, & frame rate limits.
- Embedded MQTT exact-topic ACL isolation (`+`, `#`, `$SYS/#` denied), `ClientID` takeover protection, pre-auth failure throttling, negative-lookup cache, & **active session kick** on secret rotate / delete / protocol toggle.
- `pprof` strictly isolated behind `//go:build pprof` (never compiled into production Docker builds).

---

## ⚙ Environment Variables

See [`.env.example`](./.env.example) for the complete template:

| Variable | Default | Notes |
| --- | --- | --- |
| `DEPLOYMENT_MODE` | `self_hosted` | `self_hosted` or `official_cloud` (fails fast if `JWT_SECRET` is weak) |
| `JWT_SECRET` | *(random in dev)* | **Required ≥32 random bytes** in production |
| `GOOGLE_OAUTH_CLIENT_ID` | `""` | Google **Web Application** OAuth Client ID |
| `MONGO_PORT` / `MONGO_MAX_POOL_SIZE` | `27017` / `150` | MongoDB bound to `127.0.0.1` in Compose |
| `TRUSTED_PROXIES` | `""` | Comma-separated proxy IPs/CIDRs allowed to set `X-Forwarded-For` |
| `ALLOWED_ORIGINS` | `""` | Comma-separated browser origins allowed for CORS & WebSockets |
| `MQTT_TLS_CERT_FILE` / `MQTT_TLS_KEY_FILE` | `""` | Enables MQTTS listener on `:8883` when both are set |
| `MAX_MQTT_CLIENTS` | `5000` | Maximum concurrent MQTT client sessions |
| `LIMIT_MAX_*` | `0` *(unlimited)* | Cloud quotas (`5 / 10 / 30 / 20 / 10` on Official Cloud) |
| `DATA_RETENTION_DAYS` | `30` | TTL for `telemetry_history` & `event_logs` |

---

## ☁ Production / Official Cloud Checklist

Before deploying publicly:
1. Set `DEPLOYMENT_MODE=official_cloud` and rotate `JWT_SECRET` to `>= 32` random bytes.
2. Put a TLS reverse proxy (Caddy / Nginx / Cloudflare) in front of `:8080` for **HTTPS** & **WSS**.
3. Configure `TRUSTED_PROXIES`, `ALLOWED_ORIGINS`, `PUBLIC_WS_APP_URL`, `PUBLIC_WS_DEVICE_URL`, and `PUBLIC_MQTT_URL`.
4. Mount TLS certificates for **MQTTS `:8883`** and close plaintext `:1883` at your firewall.
5. Use a strong `MONGO_ROOT_PASSWORD` and keep `27017` internal only.

---

## 📚 Documentation

- [PROGRESS.md](./PROGRESS.md) — Current build status & cross-session handoff log
- [AGENTS.md](./AGENTS.md) — Architectural guardrails & locked tech stack
- [AUDIT_REPORT.md](./AUDIT_REPORT.md) — Full pentest & load benchmark report (Before vs After)
- [AGENT_AUDIT.md](./AGENT_AUDIT.md) — Executed audit checklist
- [docs/PRD.md](./docs/PRD.md) — Product requirements (`FR-001`–`FR-020`)
- [docs/DESIGN.md](./docs/DESIGN.md) — UI/UX design specification & 12-widget system
- [docs/DB_SCHEMA.md](./docs/DB_SCHEMA.md) — MongoDB 7 collections, indexes & TTL policies
- [docs/API_CONTRACT.md](./docs/API_CONTRACT.md) — REST, `/ws/app`, MQTT, HTTP & WS contracts
- [docs/BUILD_PLAN.md](./docs/BUILD_PLAN.md) — Vertical-slice execution plan
