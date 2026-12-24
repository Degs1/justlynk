# JustLynk — AI Coding Agent Guardrails (`AGENTS.md`)

Baca file ini bersama [PROGRESS.md](./PROGRESS.md) (status terbaru & handoff lintas sesi), [AUDIT_REPORT.md](./AUDIT_REPORT.md) (hasil pentest & benchmark), [docs/PRD.md](./docs/PRD.md), [docs/DESIGN.md](./docs/DESIGN.md), [docs/DB_SCHEMA.md](./docs/DB_SCHEMA.md), dan [docs/API_CONTRACT.md](./docs/API_CONTRACT.md) sebelum menulis kode apa pun.

## 1. Strict Product & Architectural Rules

- **Cloud-Only Connectivity:** JANGAN pernah menambahkan fitur LAN direct connection, mDNS discovery, Bluetooth provisioning, atau local gateway sebagai jalur komunikasi utama.
- **OAuth-Only Auth:** JANGAN membuat form email/password, reset password, atau penyimpanan password hash. Autentikasi user hanya via Google OAuth (`id_token` → JustLynk JWT).
- **Server Selection First:** Aplikasi Flutter harus selalu membaca `baseUrl` secara dinamis dari konfigurasi server aktif (Official Cloud atau Self-Hosted), termasuk sebelum login.
- **Protocol Adapter Pattern:** Logika bisnis telemetry, update variable, automation, dan event logging TIDAK boleh terikat pada MQTT. Semua protokol (`mqtt`, `http`, `ws`) wajib masuk melalui `InternalTelemetry` dan `CommandRouter`.
- **Security:** Secret perangkat (`jk_dev_...`) dan project key (`jk_prj_...`) hanya dikembalikan satu kali saat dibuat/dirotasi. Di MongoDB hanya simpan `sha256` hash + `last4`. Jangan pernah mempercayai `X-Forwarded-For` tanpa `TRUSTED_PROXIES`, jangan menggabungkan CORS `*` dengan `Allow-Credentials: true`, dan jaga `pprof` tetap di balik build tag `//go:build pprof`.
- **Strict Schema Adherence:** Nama collection, field JSON, prefix ID, dan endpoint wajib mengikuti `DB_SCHEMA.md` dan `API_CONTRACT.md` secara persis.

## 2. Locked Tech Stack & Packages

### Backend (Go `1.26.12+`)
- HTTP Router: `github.com/go-chi/chi/v5`
- MongoDB Driver: `go.mongodb.org/mongo-driver/v2/mongo`
- WebSocket: `github.com/coder/websocket`
- Embedded MQTT Broker: `github.com/mochi-mqtt/server/v2` (memudahkan deployment Self-Hosted single-binary tanpa perlu setup broker terpisah)
- JWT & OIDC Verification: `github.com/golang-jwt/jwt/v5` + `google.golang.org/api/idtoken`
- ID Generation: `github.com/oklog/ulid/v2`
- Logging: Standard library `log/slog`

### Mobile App (Flutter 3.x — Android Priority)
- State Management: `flutter_riverpod`
- Routing: `go_router`
- HTTP Client: `dio` (dengan interceptor auto-refresh JWT & dynamic `baseUrl`, `ref.read(serverConfigProvider)` agar `Dio` tidak ter-dispose)
- WebSocket: `web_socket_channel`
- OAuth: `google_sign_in`
- Secure Storage: `flutter_secure_storage` (untuk JWT, server URL, & preferensi theme/accent/Liquid Glass)
- Charts: `fl_chart`
- Notifications: Native Android `MethodChannel('dev.justlynk.justlynk/notifications')` (zero extra pub deps)
- UI System: Token di `lib/core/theme/app_theme.dart` dan komponen reusable (`GlassCard`, `StatusPill`, `FloatingNavBar`, `ProjectSubNav`, `UserAvatar`, `JustLynkLogo`).

## 3. Monorepo Folder Structure

```text
justlynk/
├── README.md                # Dokumentasi lengkap, arsitektur, & panduan ESP32
├── PROGRESS.md              # Status lintas sesi & log perkembangan
├── AGENT_AUDIT.md           # Checklist pentest & optimasi backend
├── AUDIT_REPORT.md          # Laporan Before vs After pentest & load test
├── AGENTS.md                # Guardrails ini
├── docker-compose.yml       # Hardened MongoDB 7 + single-binary backend stack
├── .env.example             # Template konfigurasi environment
├── docs/
│   ├── PRD.md
│   ├── DESIGN.md
│   ├── DB_SCHEMA.md
│   ├── API_CONTRACT.md
│   ├── BUILD_PLAN.md
│   ├── assets/              # Adaptive logo assets untuk README (dark/light)
│   └── stitch/              # 30 screen referensi Google Stitch
├── backend/
│   ├── cmd/
│   │   ├── server/          # main.go + pprof build-tag files
│   │   └── mqttbench/       # Pure-stdlib Go MQTT load benchmarker
│   ├── internal/
│   │   ├── config/          # Env loader (os.OpenRoot) & security validation
│   │   ├── database/        # MongoDB pool, Time Series schema & indexes
│   │   ├── domain/          # Structs & ULID/SHA-256 helpers
│   │   ├── auth/            # Google OIDC, HS256 JWT, cached DeviceAuthenticator + neg-cache
│   │   ├── security/        # Rate limiter, TrustedProxy ClientIP, KeyedMutex, WS Origin, coercion
│   │   ├── httpapi/         # Chi router, handlers & security audit integration tests
│   │   ├── realtime/        # App WebSocket hub (/ws/app) + CSWSH & conn/rate caps
│   │   ├── adapters/
│   │   │   ├── mqtt/        # Mochi-MQTT embedded adapter + ACL + hijack guard + TLS + active kick
│   │   │   ├── httpingest/  # HTTP ingest adapter + pre-auth fail limit
│   │   │   └── wsdevice/    # WebSocket device adapter + active kick
│   │   ├── engine/          # TelemetryEngine (schema cache), Batcher, CommandRouter, AutomationEvaluator
│   │   └── worker/          # Offline device timeout detector
│   └── Dockerfile           # Multi-stage golang:1.26.12-alpine -> alpine:3.21 non-root
├── mobile/
│   ├── assets/images/       # Official JL logo mark PNG (accent-tinted via BlendMode.srcIn)
│   └── lib/
│       ├── core/            # Theme, config/health, network, notifications, realtime, router, widgets
│       └── features/        # auth, live, projects, dashboard, devices, variables, activity,
│                            # automations, logs, templates, notifications, settings
└── scripts/
    ├── sim_device.py        # Virtual ESP32 simulator (HTTP / MQTT / WS)
    └── audit/
        └── k6_http_ws.js    # k6 mixed HTTP + WebSocket load script
```
