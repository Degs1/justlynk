# JustLynk — Project Progress & Session Handoff

> **Session Handoff Protocol**
> Every new session **must** read this file together with [AGENTS.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AGENTS.md) first before writing any code.
> - Check **Current Status Summary** and **Master Build Checklist** to know the active phase/slice.
> - Consult the linked `docs/` and `docs/stitch/` references for exact schemas, endpoints, and visual tokens.
> - At the end of every milestone or session, update **Current Status Summary**, tick completed items in **Master Build Checklist**, note any decisions/blockers in **Open Notes / Pre-Flight Items**, and append a new entry under **Session Log**.

---

## Current Status Summary

- **Current Stage:** `Full MVP + Backend Pentest & Hardening Complete — Ready for GitHub Push, Local Real-Device Testing & Official Cloud Deploy`
- **Last Updated:** `2026-12-24`
- **Next Up:** `Push repo to https://github.com/Degs1/justlynk, test locally with real ESP32 hardware, then provision Official Cloud (TLS/HTTPS/MQTTS, strong JWT_SECRET, TRUSTED_PROXIES, ALLOWED_ORIGINS)`
- **Active Blockers:** None.

---

## Locked Context & Guardrails

### Strict Architectural & Product Rules
1. **Cloud-Only Connectivity:** Never add LAN direct connection, mDNS discovery, Bluetooth provisioning, or local gateway as a primary communication path.
2. **OAuth-Only Auth:** Never build email/password forms, password reset, or password hashing. Primary MVP auth is Google OAuth (`id_token` → JustLynk JWT: 15m `access_token` + 30d rotating `refresh_token`).
3. **Server Selection First:** Flutter must always read `baseUrl` dynamically from the active server configuration (`Official Cloud` or `Self-Hosted`), including before login.
4. **Protocol Adapter Pattern:** Telemetry, variable update, automation, and event logging business logic must NOT be coupled to MQTT. All protocols (`mqtt`, `http`, `ws`) route through unified `InternalTelemetry` and `CommandRouter`.
5. **Security & One-Time Secrets:** Device secrets (`jk_dev_<32-byte-base62>`) and project keys (`jk_prj_<32-byte-base62>`) are returned raw **once** on create/rotate. MongoDB stores only SHA-256 `hash` + `last4` (for masked UI like `jk_dev_••••8f3a`).
6. **Strict Schema & API Adherence:** Collection names, JSON fields, endpoints, and readable+ULID ID prefixes (`usr_`, `prj_`, `dev_`, `var_`, `dsh_`, `aut_`, `evt_`, `rtk_`) must match [DB_SCHEMA.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/DB_SCHEMA.md) and [API_CONTRACT.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/API_CONTRACT.md) verbatim.
7. **Resource Limits (ENV-configurable):** Official Cloud defaults: 5 projects, 10 devices/project, 30 variables/project, 20 widgets/dashboard, 10 automations/project. Self-Hosted defaults: unlimited. Single-owner (`owner_id`) for MVP.

### Locked Tech Stack
- **Backend (Go 1.23+):**
  - HTTP Router: `github.com/go-chi/chi/v5`
  - MongoDB Driver: `go.mongodb.org/mongo-driver/v2/mongo`
  - WebSocket: `github.com/coder/websocket` (or `gorilla/websocket`)
  - Embedded MQTT Broker: `github.com/mochi-mqtt/server/v2`
  - JWT & OIDC: `github.com/golang-jwt/jwt/v5` + `google.golang.org/api/idtoken`
  - ID Generation: `github.com/oklog/ulid/v2`
  - Logging: standard library `log/slog`
- **Database (MongoDB 7+):** 9 collections — `users`, `refresh_tokens`, `projects`, `devices`, `variables`, `dashboards`, `telemetry_history` (Time Series, 30-day default TTL `expireAfterSeconds: 2592000`), `automations`, `event_logs` (30-day default TTL `expireAfterSeconds: 2592000`).
- **Mobile (Flutter 3.x — Android Priority):**
  - State Management: `flutter_riverpod`
  - Routing: `go_router`
  - HTTP Client: `dio` (dynamic `baseUrl` + auto-refresh JWT interceptor)
  - WebSocket: `web_socket_channel`
  - OAuth: `google_sign_in`
  - Secure Storage: `flutter_secure_storage` (JWT & server URL)
  - Charts: `fl_chart`
- **Device Simulator:** Python `scripts/sim_device.py` supporting HTTP, MQTT, and WebSocket modes.

### Cross-Doc Alignment Notes
- **`access_mode` mapping:** DB/API enum values `rw`, `telemetry_only`, `command_only` map to UI labels **Bidirectional**, **Device → Cloud**, and **Cloud → Device**.
- **OAuth Providers:** Google OAuth is MVP Must-Have per [AGENTS.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AGENTS.md); GitHub appears as optional in [PRD.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/PRD.md), [API_CONTRACT.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/API_CONTRACT.md), and the Stitch `sign_in_oauth` screen.
- **Design Tokens (from [justlynk_design_system.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/stitch/justlynk_design_system.md)):**
  - **Dark Theme (Default):** Background `#090909`, Surface 1 `#111111`, Surface 2 `#191919`, Surface 3 `#222222`, Border `#2B2B2B`, Primary Text `#F5F5F5`, Secondary `#A1A1AA`, Muted `#71717A`.
  - **Light Theme:** Background `#F8F9FA`, Surface 1 `#FFFFFF`, Surface 2 `#F1F3F5`, Surface 3 `#E9ECEF`, Border `#E4E4E7`, Outline `#D4D4D8`, Primary Text `#09090B`, Secondary `#52525B`, Muted `#71717A`.
  - **Accent Color:** Default `#FFFFFF` (on dark) / `#18181B` (on light); customizable by user (e.g. Electric Lime `#A3E635` shown in Stitch). Keep interface monochrome outside accent usage.
  - **Semantic Colors (independent of accent):** Success `#22C55E` / `#15803D`, Warning `#F59E0B` / `#B45309`, Error `#EF4444` / `#DC2626`, Info `#3B82F6` / `#2563EB`, Neutral `#52525B`.
  - **Typography:** `Inter` for UI/headings + `Spline Sans Mono` (tabular numerals) for telemetry values, IDs, and code/topic config.
  - **Liquid Glass Usage:** Subtle blur & translucent borders **only** on floating bottom nav, floating actions, bottom sheets, modals, and contextual overlays. Keep data cards, lists, forms, and settings on solid surfaces.
  - **Navigation:** 4 global floating tabs (`Live`, `Projects`, `Templates`, `Settings`) + 7 project-level sections (`Dashboard`, `Activity`, `Devices`, `Variables`, `Automations`, `Event Logs`, `Project Settings`).
  - **Delivery Guarantees:** Telemetry at-most-once (last-known value stored on `variables`); Commands at-least-once with ACK (`DEVICE_OFFLINE` if target offline).

---

## Documentation & Google Stitch Reference Index

### Core Docs
- [AGENTS.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AGENTS.md) — Architectural guardrails, locked stack, monorepo folder structure.
- [docs/PRD.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/PRD.md) — Product scope (v1.1), functional requirements (`FR-001`–`FR-020`), NFRs, locked technical decisions.
- [docs/DESIGN.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/DESIGN.md) — Product design specification (v1.0), screen specs, 12-widget system, builder & navigation rules.
- [docs/DB_SCHEMA.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/DB_SCHEMA.md) — MongoDB collections, document shapes, enums, indexes, and TTL policies.
- [docs/API_CONTRACT.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/API_CONTRACT.md) — REST endpoints, `/ws/app` contract, and MQTT/HTTP/WS device protocol adapters.
- [docs/BUILD_PLAN.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/BUILD_PLAN.md) — Vertical-slice execution plan (Phase 0 + Slices 1–7).
- [docs/stitch/justlynk_design_system.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/stitch/justlynk_design_system.md) — Canonical YAML design tokens (colors, typography, spacing, radii, motion).
- [docs/stitch/design_6f91ec.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/stitch/design_6f91ec.md) — Alternate Stitch export of the design specification.

### Google Stitch Screen References (30 folders under `docs/stitch/`)
Each folder contains `screen.png` and `code.html`.

- **Auth & Server (4):**
  - `splash_server_check`
  - `server_selection` *(inspected)*
  - `sign_in_oauth` *(inspected)*
  - `oauth_verification_error`
- **Global Tabs & Theme (6):**
  - `live` *(inspected)*
  - `live_light_theme` *(inspected)*
  - `projects` *(inspected)*
  - `templates`
  - `settings`
  - `accent_color` *(inspected)*
- **Project Core & Builder (9):**
  - `project_dashboard` *(inspected)*
  - `dashboard_builder` *(inspected)*
  - `project_devices`
  - `project_variables`
  - `project_activity`
  - `project_automations`
  - `project_event_logs`
  - `project_settings`
  - `automation_rule_builder`
- **Modals & Bottom Sheets (6):**
  - `create_project_bottom_sheet`
  - `create_variable_bottom_sheet`
  - `register_device_secret_reveal` *(inspected)*
  - `template_preview_bottom_sheet`
  - `widget_library`
  - `widget_configuration`
- **Design States (5):**
  - `empty_states`
  - `loading_states`
  - `offline_states`
  - `error_states`
  - `confirmation_dialogs`

*(Note: 9 key screens visually inspected in Session 1; remaining 21 folders should be inspected when implementing their respective slices.)*

---

## Local Environment Readiness

| Tool | Status | Version / Details |
| --- | --- | --- |
| Go | OK | `go 1.26.12` (toolchain + `go.mod` & `Dockerfile` upgraded, `govulncheck` **0 vulns**) |
| Docker | **OK (Running)** | Docker Desktop `4.103.0` / Engine `29.10.2` / Compose `v5.8.1` — `justlynk-mongo` (`127.0.0.1:27017`) & `justlynk-backend` **healthy** |
| Python | OK | `3.13.17` |
| Audit Tools | OK | `k6 v2.4.0`, `gitleaks 8.30.1`, `MinGW-w64 gcc` (`C:\MinGW\bin\gcc.exe`) for `CGO_ENABLED=1 go test -race` |
| Git | Ready (not initialized) | `C:\Program Files\Git\cmd\git.exe` — ready to push to `https://github.com/Degs1/justlynk` |
| Flutter SDK | OK | `Flutter 3.50.4 · Dart 3.14.4` at `C:\Users\USER\develop\flutter\bin` (note: uses `package:material_ui/material_ui.dart`) |
| Android SDK | OK | `C:\Android\Sdk` (Platforms 33, 34, 35, 36; Build-Tools 33–36; CMake 3.22.1 cached) |
| ADB Device | OK | `Infinix_X6833B` (`102752538O003592`, LineageOS `X6833B`) — switched from `M2101K7BNY` (`KVGQGE7XX8TOINLZ`) |

---

## Master Build Checklist (Synced with `docs/BUILD_PLAN.md`)

### Phase 0 — Local Environment & Core Skeleton
- [x] Buat `docker-compose.yml` untuk MongoDB 7+ lokal (sekaligus cikal bakal Self-Hosted stack). *(Ditambah `.env.example` & `.gitignore`; runtime `docker compose up -d` menunggu Docker Desktop/Engine & Compose plugin terpasang.)*
- [x] Bootstrap `backend/` (Go module, `chi`, koneksi MongoDB + auto-create indexes & Time Series collection dari `DB_SCHEMA.md`). *(`go mod tidy`, `go vet ./...`, `go test -v ./...`, `go build ./...` pass; `go.mod` upgraded to `go 1.26.0` by `google.golang.org/api v0.319.0`, `Dockerfile` matched to `golang:1.26-alpine`.)*
- [x] Bootstrap `mobile/` (Flutter, `riverpod`, `go_router`, `dio`, `app_theme.dart`, komponen `GlassCard`, `StatusPill`, `FloatingNavBar`, dan `ProjectSubNav` dari `DESIGN.md`). *(Verified on Redmi Note 10S `M2101K7BNY` via ADB — `flutter analyze` 0 issues, `flutter test` pass, arm64 APK installed & visually checked.)*

### Slice 1 — Server Selection & Google OAuth
- [x] Backend: `GET /api/v1/server/info`, `POST /api/v1/auth/oauth`, `POST /api/v1/auth/refresh`, `POST /api/v1/auth/logout`, JWT auth middleware. *(Strict OAuth-only via Google OIDC `idtoken.Validate`, HS256 JWT + single-use SHA-256 refresh token rotation, `API_CONTRACT.md` error envelope, `GET /api/v1/me` starter check.)*
- [x] Mobile: Splash & Session Check, Server Selection (Official Cloud vs Self-Hosted + Test Connection), Unified OAuth Sign-In Page, OAuth Verification/Error State. *(Verified on Redmi Note 10S `M2101K7BNY` via ADB — `flutter analyze` 0 issues, 4/4 widget tests pass, all auth screens visually checked against Stitch; `kDebugMode`-only preview button included for frontend-first exploration without backend.)*
- [x] Test: Login dengan Google → token tersimpan di `flutter_secure_storage` → restart app langsung masuk ke Live Page. *(Verified on `M2101K7BNY` against live Docker `justlynk-backend`: `POST /api/v1/auth/oauth` `200`, relog session persists cleanly.)*

### Slice 2 — Projects, Variables, & Devices CRUD
- [x] Backend: CRUD `/projects`, `/variables`, `/devices` (termasuk SHA-256 secret hashing, one-time reveal, rotate, dan revoke). *(Strict `owner_id` IDOR guards, ENV `LIMIT_MAX_*` quota enforcement, `DeviceAuthenticator` cache invalidation on rotate/delete/protocol toggle, plus `GET /api/v1/live`.)*
- [x] Mobile: Projects Page, Create Project Sheet, Project Settings, Variables Page (+ Create/Edit Sheet), Devices Page (+ Register & One-Time Secret Reveal Modal). *(Verified on Redmi Note 10S `M2101K7BNY` via ADB — `flutter analyze` 0 issues, 8/8 widget tests pass, visually checked `Projects`, `Create Project Sheet`, `Devices`, `Variables`, and `Project Settings` against Stitch; fixed `showJustLynkSheet` `useRootNavigator: true` so sheets float cleanly above `FloatingNavBar`.)*
- [x] Test: Buat project → buat variable `temperature` & `pump_status` → register device → salin `dev_...` dan `jk_dev_...`. *(Verified live via `prj_j838qc` & `dev_pcisw13` on `M2101K7BNY` against Docker MongoDB 7.)*

### Slice 3 — First End-to-End Real-Time Loop (HTTP Adapter + App WS)
- [x] Backend: `engine/telemetry.go` (validasi tipe data, update `variables.current_value`, insert `telemetry_history`, broadcast ke App WS). *(Upgraded with `TelemetryBatcher`: bounded `16384` history channel flushed via unordered `InsertMany` every 250ms/200 pts + coalesced `BulkWrite` every 300ms for high concurrency.)*
- [x] Backend: `adapters/httpingest` (`POST /api/v1/ingest/telemetry` + piggyback pending commands). *(Cached `DeviceAuthenticator` 60s TTL + `crypto/subtle` constant-time SHA-256 + per-device token-bucket limiter + 64KB cap.)*
- [x] Backend: `realtime/hub.go` (`/ws/app` subscribe & broadcast). *(Owner-checked subscribe, bounded `cap 64` per-client send queue, non-blocking broadcast, fast `command` -> `cmd_ack`.)*
- [x] Simulator: Buat `scripts/sim_device.py` yang mengirim dummy `temperature` & `soil_moisture` tiap 2 detik via HTTP. *(Zero external dependencies, prints piggybacked commands.)*
- [x] Mobile: Live Page & Project Dashboard dasar dengan 6 widget interaktif (`Temperature`, `Gauge`, `Switch`, `Value+LED`, `fl_chart` `Chart`, `Slider`), sinkronisasi state real-time `/ws/app` + command `ACK`/`DEVICE_OFFLINE`, dan mode `Simulate`. *(Verified on Redmi Note 10S `M2101K7BNY` via ADB — `flutter analyze` 0 issues, 11/11 widget tests pass, visually matched `docs/stitch/project_dashboard/screen.png`.)*
- [x] Test: Jalankan `sim_device.py` → angka di Flutter berubah otomatis tanpa refresh → tekan Switch di Flutter → `sim_device.py` menerima command. *(Verified all 3 adapters HTTP `200`/`1–3ms`, WS `101`, & MQTT `1883`; live 2-way MQTT loop confirmed `pump_status=false`, `fan_rpm=34`, `fan_rpm=100` received with `cmd_id`s in simulator logs and `3–5ms` backend latency.)*

### Slice 4 — Dashboard Builder & Full 12-Widget System
- [x] Backend: `GET`/`PUT /projects/:pid/dashboard`, `GET /variables/:key/history`. *(Strict 12-widget enum validation, layout bounds 1–2, `LIMIT_MAX_WIDGETS_PER_DASHBOARD` + safety cap 60, `3000`-row scan cap downsampled to `<= 300` points.)*
- [x] Mobile: Dashboard Builder (grid snap, drag/resize, undo/redo, save), Widget Library (12 widget), Widget Configuration (variable binding + live preview), implementasi sisa widget (`Button`, `LED`, `Label`, `Joystick`, `Image`, `Map`). *(Verified on Redmi Note 10S `M2101K7BNY` via ADB — `flutter analyze` 0 issues, 15/15 widget tests pass, visually matched `dashboard_builder`, `widget_library`, and `widget_configuration` Stitch screens.)*

### Slice 5 — MQTT & WebSocket Device Adapters
- [x] Backend: `adapters/mqtt` menggunakan `mochi-mqtt` embedded (auth via `device_id` + `device_secret`, routing topic `justlynk/{pid}/{did}/telemetry` & `.../command`). *(Strict exact-topic ACL isolation rejecting wildcards/cross-tenant/write-to-command, `16KB` cap, per-device rate limit, inline-publish loop guard, live `CommandRouter` hook.)*
- [x] Backend: `adapters/wsdevice` (`/ws/device`). *(Handshake header auth, single active socket per device, bounded `cap 32` outbound queue, `16KB` read limit, live `CommandRouter` hook.)*
- [x] Backend: `worker/offline_detector.go` untuk mengubah status device menjadi `offline` saat melewati `offline_timeout_sec`. *(15s sweep, bulk update, `disconnected` event logs, `/ws/app` `device_status` broadcast.)*
- [x] Simulator: Tambahkan mode `--protocol mqtt` dan `--protocol ws` di `scripts/sim_device.py`. *(Pure Python stdlib zero-dep HTTP, WebSocket RFC-6455, and MQTT 3.1.1 QoS 0 with async command readers.)*

### Slice 6 — Activity, Event Logs, Automations, & Templates
- [x] Backend: Event logger terintegrasi di semua engine, endpoint `/activity`, `/logs` (+ live tail di `/ws/app`), `/automations` (+ event-driven evaluator dengan cooldown), dan `/templates`. *(Async `AutomationEvaluator` bounded queue `cap 4096` + cooldown guard, `GET /projects/{pid}/logs` cursor-paginated, `GET /projects/{pid}/activity` 12-bucket aggregation + `protocol_split`, `/automations` CRUD, `GET /templates` 5 built-in templates + `template_id` seeding in `POST /projects`, and `PATCH /me/preferences`. Verified `go mod tidy`, `go vet ./...`, 6/6 test packages PASS, `go build`.)*
- [x] Mobile: Activity Page, Event Logs Page (filter + Live Tail), Automations Page (+ Rule Builder Sheet), Templates Page (+ Preview Sheet). *(Verified on Redmi Note 10S `M2101K7BNY` via ADB — `flutter analyze` 0 issues, 21/21 widget tests pass, visually matched all 6 Stitch screens; wired live dashboard command/telemetry events into `Activity` & `Event Logs`, and added swipe-to-dismiss on the floating `ACK` toast.)*

### Slice 7 — Polish, Design States, & Self-Hosted Packaging
- [x] Mobile: Implementasi penuh 7 Design States (Empty, Loading Skeleton, Offline Banner & Stale Widgets, Error, Confirmation Dialogs, Light Theme, Custom Accent Color) + Global Settings. *(Verified on Redmi Note 10S `M2101K7BNY` via ADB — `flutter analyze` 0 issues, 26/26 widget tests pass, visually matched `settings`, `accent_color`, `empty_states`, `loading_states`, `offline_states`, `error_states`, `confirmation_dialogs`, and `Light Theme`.)*
- [x] Deployment: Finalisasi `backend/Dockerfile` dan `docker-compose.yml` agar pengguna Self-Hosted bisa menjalankan JustLynk hanya dengan `docker compose up -d`. *(Enabled `backend` service with `env_file` optional fallback, `depends_on: mongo (service_healthy)`, ports `8080/1883/8883`, and `/healthz` healthcheck; BOTH `justlynk-mongo` and `justlynk-backend` built & verified `healthy`.)*

---

## Open Notes / Pre-Flight Items

1. **GitHub Push (`https://github.com/Degs1/justlynk`):** `.git` is not initialized yet. Verify `.env` is ignored by `.gitignore` and `gitleaks dir . --redact` reports `0 leaks` before pushing.
2. **Real Hardware Local Testing:** Deploy locally with `docker compose up -d --build` (already running & healthy on this laptop) and connect a physical ESP32 using the MQTT/HTTP/WS examples in [README.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/README.md).
3. **Pre-Production / Official Cloud Checklist:**
   - Rotate `JWT_SECRET` in `.env` to `>= 32` random bytes (`official_cloud` fails fast otherwise).
   - Rotate the test device secret for `dev_pcisw13` before production.
   - Put a TLS reverse proxy (Caddy/Nginx/Cloudflare) in front of `:8080` for HTTPS/WSS.
   - Set `TRUSTED_PROXIES`, `ALLOWED_ORIGINS`, `MQTT_TLS_CERT_FILE`, & `MQTT_TLS_KEY_FILE` (`:8883`), and close plaintext `:1883` externally.
4. **Windows Docker CLI quirk:** If `docker compose` fails with `docker-credential-desktop` not found in `PATH`, use a minimal `DOCKER_CONFIG` with `{"auths":{},"cliPluginsExtraDirs":["C:\\Users\\USER\\.docker\\cli-plugins"]}` and `DOCKER_HOST=npipe:////./pipe/dockerDesktopLinuxEngine`.

---

## Session Log

### Session 1 — 2026-12-23
- **Focus:** Project onboarding, context loading, and progress tracking setup.
- **Completed:**
  - Read [AGENTS.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AGENTS.md), [PRD.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/PRD.md), [DESIGN.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/DESIGN.md), [DB_SCHEMA.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/DB_SCHEMA.md), [API_CONTRACT.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/API_CONTRACT.md), and [BUILD_PLAN.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/BUILD_PLAN.md).
  - Read [justlynk_design_system.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/stitch/justlynk_design_system.md) and [design_6f91ec.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/stitch/design_6f91ec.md), inventoried all 30 Google Stitch screen folders in `docs/stitch/`, and visually inspected 9 key screens (`live`, `live_light_theme`, `projects`, `project_dashboard`, `dashboard_builder`, `server_selection`, `sign_in_oauth`, `register_device_secret_reveal`, `accent_color`).
  - Checked local dev environment (`go 1.25.5`, `docker 29.9.3`, `python 3.13.17`, `git` OK; `.git` uninitialized; `flutter` not found in `PATH`).
  - Created `PROGRESS.md` as the persistent cross-session handoff and checklist tracker.
  - Checked Docker daemon/Compose availability: only standalone `docker.exe` CLI (`29.9.3`) is present; Docker Desktop, `docker compose` plugin, and `docker_engine` daemon are not installed/running.
  - Created [docker-compose.yml](file:///C:/Users/USER/Documents/antigravity/JustLynk/docker-compose.yml) (MongoDB 7 + commented `backend` Self-Hosted template), [.env.example](file:///C:/Users/USER/Documents/antigravity/JustLynk/.env.example), and [.gitignore](file:///C:/Users/USER/Documents/antigravity/JustLynk/.gitignore).
  - Recorded user preference to focus on **Frontend-first (`mobile/`)** after Flutter SDK is set up.
  - Detected Flutter SDK (`3.50.4` / Dart `3.14.4` with `material_ui`), Android SDK (`C:\Android\Sdk`), and connected phone `M2101K7BNY` (`KVGQGE7XX8TOINLZ`, Android 13 API 33, `1080×2400 @ 440dpi`).
  - Bootstrapped `mobile/` (`dev.justlynk.justlynk`, Android platform) and installed locked packages (`flutter_riverpod 3.5.0`, `go_router 18.2.1`, `dio 5.11.1`, `web_socket_channel 3.0.3`, `google_sign_in 7.2.0`, `flutter_secure_storage 11.2.0`, `fl_chart 1.3.2`, `google_fonts 9.0.0`).
  - Implemented `core/theme/app_tokens.dart`, `core/theme/app_theme.dart` (Dark/Light + customizable accent Riverpod controller), `core/config/server_config.dart`, `core/network/dio_client.dart`, `core/network/ws_client.dart`, `core/router/app_router.dart`, and core widgets (`justlynk_logo.dart`, `glass_card.dart`, `status_pill.dart`, `floating_nav_bar.dart`, `project_sub_nav.dart`, `app_buttons.dart`).
  - Created Phase 0 interactive preview shell (`features/live/live_screen.dart` matching Stitch `live/screen.png`, `features/settings/settings_screen.dart` with live Dark/Light & accent controls, plus placeholders for `projects` and `templates`).
  - Verified `flutter analyze` (**0 issues**), `flutter test` (**pass**), and `flutter build apk --debug --target-platform android-arm64` (**success**, `app-debug.apk` built; SDK 35/36 & Build-Tools 36 now cached).
  - Attempted `adb -s KVGQGE7XX8TOINLZ install -r app-debug.apk` → initially hit MIUI `INSTALL_FAILED_USER_RESTRICTED`; after user enabled USB install settings, APK installed & launched cleanly on `M2101K7BNY`.
  - Visually inspected **Live** and **Settings** screenshots via ADB (`screencap` + `adb input tap` tab switching confirmed working!).
  - Fixed slight height mismatch between `Temperature` and `Soil Moisture` cards in `features/live/live_screen.dart` (`IntrinsicHeight` + equal bottom slot height), re-ran `flutter analyze` (**0 issues**), rebuilt arm64 APK (**34.4s cached**), reinstalled, and re-verified pixel-perfect alignment via screenshot.
  - **Slice 1 (Frontend) completed:**
    - Added `core/widgets/oauth_icons.dart` (`GoogleMarkIcon`, `GitHubMarkIcon`), `core/widgets/monochrome_progress_bar.dart`, updated `core/config/server_config.dart` (`shortLabel`, `ensureHydrated()`), and upgraded `core/network/dio_client.dart` with HTTP 401 single-retry token rotation against `POST /auth/refresh`.
    - Implemented `features/auth/domain/auth_models.dart`, `features/auth/data/auth_repository.dart` (`GET /api/v1/server/info`, `POST /auth/oauth`, `POST /auth/logout`, secure session helpers), and `features/auth/presentation/auth_controller.dart` (Riverpod 3 + `google_sign_in 7.2.0` `GoogleSignIn.instance.initialize()/authenticate()` + `kDebugMode`-only preview session).
    - Implemented all 4 Slice 1 Stitch screens: `splash_screen.dart`, `server_selection_screen.dart`, `sign_in_screen.dart` (strictly OAuth-only, zero password fields), and `oauth_verification_screen.dart` (verifying + error/retry states), wired `app_router.dart` (`initialLocation: '/splash'`), and linked **Server** + **Account & Session (Sign Out)** in `settings_screen.dart`.
    - Fixed `SignInScreen` short-viewport overflow using `LayoutBuilder` + `SingleChildScrollView` + `ConstrainedBox(minHeight)` + `Column(mainAxisAlignment: spaceBetween)` (zero `Spacer`/`IntrinsicHeight`).
    - Verified `flutter analyze` (**0 issues**), `flutter test` (**4/4 passed**), arm64 APK rebuild (**30.3s**), and live ADB visual inspection of **Sign-In**, **Server Selection (Cloud + Self-Hosted expanded)**, and **OAuth Error/Retry** screens on `M2101K7BNY`.
  - **Slice 2 (Frontend) completed:**
    - Added `core/utils/id_generator.dart` (`prj_`, `dev_`, `var_`, `jk_prj_<32-base62>`, `jk_dev_<32-base62>`) and `core/widgets/justlynk_controls.dart` (`JustLynkSwitch`, `JustLynkTextField`, `JustLynkSearchField`, `showJustLynkSheet`, `showJustLynkConfirmDialog`, `copyWithFeedback`).
    - Implemented **Projects** (`features/projects/domain/project_models.dart`, `projects_controller.dart`, `projects_screen.dart`, `create_project_sheet.dart`, `project_settings_view.dart`, `project_shell_screen.dart`).
    - Implemented **Variables** (`features/variables/domain/variable_models.dart`, `variables_controller.dart`, `project_variables_view.dart`, `create_variable_sheet.dart` — strictly aligned with `rw` | `telemetry_only` | `command_only`).
    - Implemented **Devices** (`features/devices/domain/device_models.dart`, `devices_controller.dart`, `project_devices_view.dart`, `register_device_sheet.dart`, `device_secret_reveal_modal.dart` — non-dismissible one-time `jk_dev_...` reveal with MQTT/HTTP/WS quick-connect snippets and mandatory confirmation checkbox).
    - Updated `app_router.dart` (`/projects/:pid?tab=...`), cleaned up `live_screen.dart` (wired `Open Project Dashboard` + shared `JustLynkSwitch`), removed temporary placeholder `features/projects/projects_screen.dart`, and expanded `test/widget_test.dart` to 8 tests.
    - Fixed real-device visual bug where `showModalBottomSheet` opened behind `FloatingNavBar` by setting `useRootNavigator: true` in `showJustLynkSheet`.
    - Verified `flutter analyze` (**0 issues**), `flutter test` (**8/8 passed**), arm64 APK rebuild (**30.6s**), and visually inspected `Live`, `Projects`, `Create Project Sheet` (fixed), `Devices`, `Variables`, and `Project Settings` on `M2101K7BNY` via ADB.
  - **Performance tuning (keyboard & tab-switch smoothness on Mali-G76):**
    - Removed full-height `BackdropFilter` from `showJustLynkSheet` (`justlynk_controls.dart`) and switched to opaque `#141414` / `#FFFFFF` sheet surface with `topSafe` padding + `RepaintBoundary` (fixed bleed-through & status bar overlap spotted in ADB keyboard-open screenshot).
    - Added `enableBlur` param to `GlassCard` (`glass_card.dart`), disabled blur on large form cards in `server_selection_screen.dart`, and wrapped blurred `FloatingNavBar` / `GlassCard` in `RepaintBoundary` with `blurSigma: 10`.
    - Set `resizeToAvoidBottomInset: false` + `RepaintBoundary` on `_GlobalAppShell` (`app_router.dart`) and `resizeToAvoidBottomInset: _section == ProjectSection.settings` on `project_shell_screen.dart` to stop background relayouts during keyboard animations.
    - Cached base `GoogleFonts` `TextStyle`s in `JustLynkTypography` (`app_theme.dart`) and triggered `preloadFonts()` during `SplashScreen`.
    - Re-verified `flutter analyze` (**0 issues**), `flutter test` (**8/8 passed**), arm64 rebuild (**30.2s**), and ADB keyboard-open screenshot (`perf_keyboard_fixed.png` clean & crisp).
  - **Slice 3 (Frontend) completed:**
    - Added `features/dashboard/domain/dashboard_models.dart` (all 12 locked `WidgetType` enums matching `DB_SCHEMA.md`, `displayName` field avoids enum collision with `WidgetType.label`), `dashboard_controller.dart`, and extended `variables_controller.dart` (`updateVariableValue` + `grow_light_v`, `fan_pwm`, and secondary project variables).
    - Added `core/realtime/realtime_controller.dart` (`/ws/app` frame parser for `var_update`/`cmd_ack`/`event_log`, optimistic `sendCommand` with `ACK` & `DEVICE_OFFLINE` banner, plus optional 2.5s `Simulate` telemetry loop).
    - Added `features/dashboard/presentation/widgets/dashboard_widgets.dart` (`TemperatureWidgetCard`, 270° `ArcGaugeWidgetCard` in `RepaintBoundary`, `SwitchWidgetCard`, `ValueLedWidgetCard`, `fl_chart` `HistoryChartWidgetCard` with `1H`/`6H`/`24H`, and `SliderWidgetCard`).
    - Implemented `features/dashboard/presentation/project_dashboard_view.dart`, wired into `project_shell_screen.dart`, and fully synced `features/live/live_screen.dart` with live project/variable/device/realtime providers.
    - Verified `flutter analyze` (**0 issues**), `flutter test` (**11/11 passed**), arm64 APK rebuild (**30.9s**), and live ADB visual inspection of synced **Live** and **Project Dashboard** (all 6 widgets pixel-matched to `docs/stitch/project_dashboard/screen.png`).
  - **Slice 4 (Frontend) completed:**
    - Extended `dashboard_models.dart` with catalog metadata (`libraryGroup`, `defaultW`, `defaultH`, `sizeLabel`, `shortDescription`, `isNumericType`) and added `saveDashboard(...)` with automatic 2-col layout normalization in `dashboard_controller.dart`.
    - Implemented the remaining 6 widget cards in `widgets/extra_widgets.dart` (`ButtonWidgetCard`, `LedWidgetCard`, `LabelWidgetCard`, interactive `JoystickWidgetCard`, `ImageWidgetCard`, `MapWidgetCard`) and wired all 12 locked widget types into `project_dashboard_view.dart`.
    - Built `widget_library_sheet.dart` (12-widget 2-column catalog with miniature previews, search, and `All`/`Display`/`Control`/`Media & Location` filters), `widget_config_screen.dart` (live preview, variable dropdown + inline `+ Create New Variable`, display & layout controls, `Remove Widget`), and `dashboard_builder_screen.dart` (dotted snap canvas, `LongPressDraggable` reorder, inline contextual toolbar `Configure` / `1×1` `2×1` `2×2` / `↑` `↓` / `Delete`, empty `Snap slot · 1×1`, `Undo`/`Redo`, unsaved-changes guard, bottom Liquid Glass bar).
    - Wired `/projects/:pid/builder` in `app_router.dart` and connected the Edit Dashboard pencil icon in `project_shell_screen.dart`.
    - Verified `flutter analyze` (**0 issues**), `flutter test` (**15/15 passed**), arm64 APK rebuild (**30.2s**), and visually inspected `Dashboard Builder`, `Widget Library`, and `Widget Configuration` on `M2101K7BNY` via ADB.
    - **Builder resize polish (per user feedback):** Replaced arrow icon with classic 2-diagonal-line `ResizeGripIcon`, implemented interactive corner drag-to-resize (`_ImmediatePanGestureRecognizer` on `40×40` hit area) snapping across `1×1`, `1×2`, `2×1`, `2×2` with haptic snap feedback, live `$w×$h` pill preview, and Undo/Redo integration. Added `1×2` preset in toolbar & `WidgetConfigScreen` plus tall-card `minHeight: 210` in `ProjectDashboardView`. Re-verified `flutter analyze` (**0 issues**), **16/16 tests pass**, and confirmed live ADB corner-drag resize (`1×1 → 2×1` with automatic grid reflow + `Snap slot · 1×1`).
    - **Slice 4 UX refinements (per user feedback):**
      - Replaced the inline top `ACK` / `DEVICE_OFFLINE` banner in `project_dashboard_view.dart` with a floating bottom overlay pill (`_FloatingCommandToast` using `IgnorePointer` + `AnimatedSlide` + `AnimatedOpacity`, opaque blended crimson surface for errors, shadow, status icon, and mono badge) — **zero widget layout shift**.
      - Upgraded corner drag-to-resize in `dashboard_builder_screen.dart` with lower snap thresholds (`44dp` X / `38dp` Y), live animated `150ms Cubic(0.2, 0, 0, 1)` width & height preview (`2×* → 1×*` shrinks live to half width over a dashed `Release for 1×H` ghost outline; `1×* → 2×*` renders a full-row `_ExpansionGhostOverlay` with primary border & pill badge above sibling cards).
      - Avoided `LayoutBuilder` inside `IntrinsicHeight` by computing `contentWidth` once around `ListView` and passing `availableWidth` directly to `_EditableWidgetTile`.
      - Fixed a real-device gesture drop bug caught via ADB testing: calling `widget.onTap()` in `_onResizeStart` moved the inline toolbar above the grabbed card and dropped the drag mid-gesture; fixed by deferring `_selectedId` change to `_onResizeEnd` and adding `ValueKey('tile_${model.id}')` to `_EditableWidgetTile`.
      - Re-verified `flutter analyze` (**0 issues**), **16/16 widget tests pass**, rebuilt arm64 debug APK (**30.5s**), and visually confirmed on `M2101K7BNY` via ADB: floating zero-shift `ACK` pill (`pump_status = false ACK`), live `2×1 → 1×1` shrink mid-drag + release on `Temp & Humidity`, and live `1×1 → 2×1` ghost expansion mid-drag + release on `Temperature`.
  - **Floating toast swipe-to-dismiss + Slice 6 (Frontend) completed:**
    - Added `dismissCommandToast()` in `core/realtime/realtime_controller.dart` and wrapped `_FloatingCommandToast` in horizontal `Dismissible` (`project_dashboard_view.dart`) so users can swipe left/right to dismiss `ACK` / `DEVICE_OFFLINE` immediately.
    - **Event Logs + Live Tail (`features/logs/`):** Added `event_log_models.dart` (strict `DB_SCHEMA.md` §9 enum values + `evt_` IDs), `event_logs_controller.dart` (6 seeded Stitch logs for `prj_7k29xm` + secondary project logs, `Live`/`Paused` tail toggle), and `project_event_logs_view.dart` (search, Live pill, 8 filter chips, crimson `AUTH_FAIL` highlight). Wired `realtime_controller.dart` so dashboard commands & simulated telemetry stream straight into `Event Logs` and `Activity`.
    - **Project Activity (`features/activity/`):** Built `project_activity_view.dart` with `24H`/`7D`/`30D` range switcher, 2×2 KPI grid (live telemetry/command deltas, online device count, protocol split pills), 12-bar monochrome `Telemetry Traffic` chart in `RepaintBoundary`, `Recent Activity` feed, and `View full Event Logs` link.
    - **Automations & Rule Builder (`features/automations/`):** Added `automation_models.dart` (strict `DB_SCHEMA.md` §8 enums & `aut_` IDs), `automations_controller.dart` (3 seeded Stitch rules), `project_automations_view.dart` (`IF`/`THEN` monospace strips, enable toggles, `+ New Rule`), and full-screen `automation_rule_builder_screen.dart` (create/edit, cooldown cycler, `Variable Condition` / `Device Status` trigger, multi-action `Set Variable` / `Push Notification`, live natural-language summary, delete confirm dialog).
    - **Templates & Preview Sheet (`features/templates/`):** Added `template_models.dart`, `templates_controller.dart` (5 built-in templates), `template_preview_sheet.dart` (2×2 live preview, included widgets, pre-configured variables, one-tap `Use This Template` instantiating project + variables + dashboard), and `presentation/templates_screen.dart` (search, category chips, featured card, protocol-badged list). Replaced old placeholder & updated `app_router.dart` and `project_shell_screen.dart` (removed `_SectionPlaceholder`).
    - Added 5 widget tests in `mobile/test/widget_test.dart` (swipe-dismiss toast, Activity range switch, Event Logs filter/Live tail, Automations toggle + Rule Builder create, Templates filter + preview + instantiate).
    - Verified `flutter analyze` (**0 issues**), `flutter test` (**21/21 passed**), arm64 APK rebuild (**30.7s**), and live ADB visual inspection of toast swipe-dismiss, `Activity`, `Event Logs`, `Automations`, `Rule Builder`, `Templates`, and `Template Preview Sheet` on `M2101K7BNY`.
  - **Slice 7 (Frontend) completed:**
    - Added reusable 7-Design-States kit in `core/widgets/design_states.dart` (`JustLynkEmptyCard` centered/compact, `SkeletonBox` + `DashboardSkeletonView` in `RepaintBoundary`, `CloudOfflineBanner`, `StaleFooterBadge`, `OfflinePausedBadge`, `ServerUnreachableCard`, `InlineCommandErrorCard`).
    - Added `showTypedConfirmDialog` (keeps destructive action disabled until exact project name matches, keyboard-safe `SingleChildScrollView`) and `showRevokeConfirmSheet` to `core/widgets/justlynk_controls.dart`.
    - Added `features/settings/user_prefs_controller.dart` (`TemperatureUnit` `°C`/`°F` + `formatTemperature`, `pushNotifications`, `simulateOffline`, `simulateLoading`, `latencyMs`), `accent_color_sheet.dart` (live preview strip + semantic dots + 6-preset 2-col grid), `sdk_docs_sheet.dart` (copyable MQTT/HTTP/WS snippets per `API_CONTRACT.md`), and `design_states_showcase_screen.dart` (interactive preview + live offline/skeleton dashboard simulators).
    - Upgraded `features/settings/settings_screen.dart` to match `docs/stitch/settings/screen.png` (Profile card, Server Connection with live latency, grouped Appearance / Preferences / Developer & About cards, `°C`/`°F` toggle, Theme picker sheet, Accent sheet, Sign Out confirm).
    - Wired states into live screens: `dashboard_widgets.dart` (`isStale` / `disabledOffline`), `project_dashboard_view.dart` (loading skeleton, hero empty state, amber offline banner + stale/paused widgets, live `°C`/`°F` conversion), `project_settings_view.dart` (typed delete dialog + revoke sheet), `project_event_logs_view.dart` (`JustLynkEmptyCard` + `Reset Filters`), and `oauth_verification_screen.dart` (stops animated progress bar on error).
    - Added 5 Slice 7 widget tests in `mobile/test/widget_test.dart`; verified `flutter analyze` (**0 issues**), `flutter test` (**26/26 passed**), arm64 APK rebuild (**30.7s**), and live ADB visual inspection of `Settings (Dark & Light)`, `Accent Color`, `Design States Preview`, and `Typed Delete Dialog` on `M2101K7BNY`.
    - **Toggleable Liquid Glass refinement (per user feedback):**
      - Added `liquidGlassEnabled` (default `true`) to `JustLynkColors`, `AppTheme.dark/light`, `ThemeState`/`ThemeController` (`setLiquidGlass`/`toggleLiquidGlass`), and `main.dart`.
      - Wired all 5 overlay surfaces to respect `context.jl.liquidGlassEnabled`: `GlassCard` (`glass_card.dart`), `FloatingNavBar` (`floating_nav_bar.dart`), Builder floating toolbar (`dashboard_builder_screen.dart`), `_FloatingCommandToast` (`project_dashboard_view.dart`), and `showJustLynkSheet` (`justlynk_controls.dart` — automatically pauses blur while soft keyboard is open for 60fps). When OFF, all 5 skip `BackdropFilter` and fall back to clean lightweight semi-transparent surfaces with subtle shadows; data cards/forms/lists stay solid.
      - Added `Liquid Glass` toggle row under **Settings → Appearance** (`settings_screen.dart`) showing `Frosted blur on nav, sheets & overlays` vs `Lightweight transparent mode`.
      - Added widget test confirming `BackdropFilter` removal on `FloatingNavBar` when OFF; verified `flutter analyze` (**0 issues**), `flutter test` (**27/27 passed**), arm64 APK rebuild (**31.2s**), and side-by-side ADB screenshots (`lg_on.png`, `lg_sheet_on.png`, `lg_off.png`) on `M2101K7BNY`.
  - **Splash Screen cold-start bug fixed:**
    - Diagnosed via ADB cold-start capture (`splash_t3.png`): `Column` inside `SplashScreen` lacked `SizedBox(width: double.infinity)` so the entire stack aligned left instead of horizontally centered; Android `launch_background.xml` & `values/styles.xml` used white (`Theme.Light.NoTitleBar`) causing a white flash before dark `#090909`.
    - Fixed `splash_screen.dart`, `android/app/src/main/res/drawable/launch_background.xml`, `drawable-v21/launch_background.xml`, and `values/styles.xml` (`#090909` dark launch background); added `closeTo(400.0, 1.0)` centering assertion in `widget_test.dart`.
    - Verified `flutter analyze` (**0 issues**), `flutter test` (**27/27 passed**), arm64 APK reinstalled on `KVGQGE7XX8TOINLZ`, and cold-start screenshot (`sp_hit.png`) dead-center.
  - **Backend Go (`backend/`) Phase 0 & Slice 1 bootstrapped:**
    - Initialized `backend/go.mod` with locked stack (`go-chi/chi/v5`, `mongo-driver/v2/mongo`, `coder/websocket`, `mochi-mqtt/server/v2`, `golang-jwt/jwt/v5`, `google.golang.org/api/idtoken`, `oklog/ulid/v2`). Note: `google.golang.org/api v0.319.0` bumped `go.mod` to `go 1.26.0`; updated `backend/Dockerfile` to `golang:1.26-alpine`.
    - Implemented `internal/config/config.go`, `internal/domain/id.go` (ULID prefixes + 32-base62 `jk_dev_`/`jk_prj_` tokens with SHA-256 + `last4`), `internal/domain/models.go` (all 9 collections + `InternalTelemetry` / `DeviceCommand`), `internal/database/mongo.go` (driver v2 connection + idempotent `EnsureSchema` creating `telemetry_history` Time Series collection & all indexes from `DB_SCHEMA.md`).
    - Implemented Slice 1 Auth & HTTP API: `internal/auth/jwt.go`, `internal/auth/oidc.go`, `internal/auth/middleware.go`, `internal/httpapi/response.go`, `internal/httpapi/auth_handlers.go` (`GET /api/v1/server/info`, `POST /api/v1/auth/oauth`, `POST /api/v1/auth/refresh` rotating, `POST /api/v1/auth/logout`, protected `GET /api/v1/me`), `internal/httpapi/router.go`, `cmd/server/main.go`, and multi-stage `Dockerfile`.
    - Verified `go mod tidy`, `go vet ./...`, `go test -v ./...` (`auth`, `domain`, `httpapi` all PASS), and `go build ./...` (**0 errors**).
  - **Docker MongoDB 7 started + Scalable & Hardened Backend Slices 2 & 3 completed:**
    - Verified Docker Desktop `4.103.0` / Compose `v5.8.1` and started `justlynk-mongo` (`mongo:7`, healthy on `localhost:27017`). Tuned MongoDB driver pool (`MaxPoolSize: 100`, `MinPoolSize: 10`, `MaxConnIdleTime: 2m`, `ServerSelectionTimeout: 5s`).
    - **Security & Scalability primitives:** Added bounded token-bucket limiter (`internal/security/ratelimit.go`: Auth `20/m`, App API `120/m`, Device Ingest `5/s` burst `15`, max 50k keys with periodic eviction), security headers (`nosniff`, `DENY`, `no-referrer`), body size caps (`64KB` ingest / `256KB` API), strict input validators & coercion (`internal/security/validate.go`), and 60s-TTL `DeviceAuthenticator` cache (`internal/auth/device_auth.go`) with `subtle.ConstantTimeCompare` & instant invalidation on rotate/delete/protocol toggle.
    - **Slice 2 CRUD:** Implemented `projects_handlers.go` (`GET /live`, CRUD `/projects`, key rotate, cascade delete, `LIMIT_MAX_PROJECTS`), `variables_handlers.go` (CRUD `/variables`, regex + enum validation, `POST .../command`), and `devices_handlers.go` (CRUD `/devices`, one-time `jk_dev_...` + `quick_connect`, rotate secret). Strict `owner_id` scoping on every query against IDOR.
    - **Slice 3 Real-Time Loop:** Implemented `realtime/hub.go` (owner-checked `/ws/app` subscribe, non-blocking `cap 64` send queues, `cmd_ack`), `engine/batcher.go` (bounded `16384` history buffer -> unordered `InsertMany` every 250ms/200 pts + coalesced `BulkWrite` every 300ms + graceful shutdown flush), `engine/command_router.go` (HTTP piggyback queue `cap 32` + pluggable protocol hooks for Slice 5 MQTT/WS), `engine/telemetry.go`, `adapters/httpingest/handler.go`, and zero-dependency `scripts/sim_device.py`.
    - Verified `go vet ./...`, `go test -v ./...` (5 test packages PASS: `auth`, `domain`, `engine`, `httpapi`, `security`), `go build -o bin/justlynk-server.exe ./cmd/server`, `python scripts/sim_device.py --help`, AND live smoke test against `justlynk-mongo` confirming all 9 collections (including **`telemetry_history` type `timeseries`**), `/healthz`, `/api/v1/server/info`, `X-Content-Type-Options: nosniff`, and `401` on `/api/v1/projects`.
  - **Backend Slices 4 & 5 completed:**
    - **Slice 4:** Added `ValidWidgetType` (`internal/security/validate.go`), `dashboard_handlers.go` (`GET`/`PUT /projects/{pid}/dashboard` with strict 12-widget enum, layout bounds, quota & IDOR guards), and `HandleHistory` (`GET /projects/{pid}/variables/{key}/history?range=1h|6h|24h|7d` capped at 3000 rows & downsampled to `<= 300` points).
    - **Slice 5:** Implemented embedded `mochi-mqtt/server/v2` broker (`internal/adapters/mqtt/adapter.go` with cached `DeviceAuthenticator`, exact-topic ACL isolation, `16KB` payload limit, per-device rate limit, inline loop guard), `/ws/device` adapter (`internal/adapters/wsdevice/handler.go` with single active socket & `cap 32` send queue), `worker/offline_detector.go` (15s sweep honoring `offline_timeout_sec`, bulk offline update, `disconnected` event logs, `/ws/app` broadcast), wired all routes & `CommandRouter` hooks in `router.go`/`main.go`, and upgraded `scripts/sim_device.py` with zero-dep pure-stdlib `http`, `ws`, and `mqtt` modes.
    - Verified `go mod tidy`, `go vet ./...`, `go test -v ./...` (**6 test packages PASS** incl. `mqtt` ACL isolation & `dashboard` downsampling), `go build -o bin/justlynk-server.exe ./cmd/server`, `python scripts/sim_device.py --help`, and live smoke test confirming both HTTP `:18080` and embedded Mochi-MQTT `:11883` start cleanly against `justlynk-mongo`.
  - **Backend Slice 6 & Slice 7 (Docker Self-Hosted Stack) completed:**
    - Implemented async `AutomationEvaluator` (`backend/internal/engine/automation_evaluator.go`: bounded `cap 4096` queue, in-memory + persisted `LastTriggeredAt` cooldown guard, pure `CompareCondition` across float/int/bool/string for all 6 ops `eq/neq/gt/gte/lt/lte`, `set_variable` -> `CommandRouter.DispatchCommand`, `push_notification` -> structured event log, `run_count` increment, `/ws/app` `event_log` broadcast, graceful `Stop(ctx)`). Wired hooks into `engine/telemetry.go` (`SetEvaluator`) and `worker/offline_detector.go` (`SetOnOffline`).
    - Added Slice 6 HTTP handlers: `logs_handlers.go` (`GET /api/v1/projects/{pid}/logs` with `DB_SCHEMA.md` §9 type validation, `regexp.QuoteMeta(q)`, RFC3339 cursor pagination, limit `1..100`), `activity_handlers.go` (`GET /api/v1/projects/{pid}/activity?range=24h|7d|30d` with Mongo aggregations for `protocol_split` and 12-bucket `series`, plus latest 4 `recent_events`), `automations_handlers.go` (full owner-scoped CRUD with quota, cooldown `10..86400`, trigger/action validation, `aut_` ULID), `templates_handlers.go` (`GET /api/v1/templates?category=&q=` serving 5 built-in templates matching Flutter + exported `FindBuiltInTemplate`).
    - Extended `projects_handlers.go` (`POST /api/v1/projects` accepts optional `template_id` to seed variables & 2-col packed dashboard widgets) and `auth_handlers.go` (`PATCH /api/v1/me/preferences` validating theme, hex accent color, `C|F`, `push_enabled`, optional `$addToSet` `fcm_token`).
    - Wired all Slice 6 handlers, routes, and `AutomationEvaluator` lifecycle into `router.go` and `cmd/server/main.go`.
    - Added `engine/automation_evaluator_test.go` and `httpapi/templates_test.go`; verified `go mod tidy`, `go vet ./...`, `go test -v ./...` (**6/6 packages PASS**), and `go build -o bin/justlynk-server.exe ./cmd/server`.
    - Enabled `backend` service in `docker-compose.yml` (`depends_on: mongo: condition: service_healthy`, `env_file` with `required: false`, ports `8080/1883/8883`, `/healthz` healthcheck, default self-hosted env vars). Built & started full stack (`justlynk-mongo` + `justlynk-backend`, **both healthy**).
    - Verified live Dockerized endpoints: `GET :8080/healthz` (`200`, `nosniff`), `GET :8080/api/v1/server/info` (`200`), `GET :8080/api/v1/templates` unauth (`401`), and embedded Mochi-MQTT `:1883`.
  - **Google OAuth dynamic discovery wired end-to-end:**
    - Exposed public `google_client_id` (Web Client ID from `.env`) in `GET /api/v1/server/info` (`backend/internal/httpapi/auth_handlers.go`) + assertion in `server_info_test.go`. Rebuilt & restarted Docker `justlynk-backend` (`healthy`, confirmed `google_client_id` returned live).
    - Persisted `googleClientId` in Flutter `ServerInfoResult` (`auth_models.dart`), `ServerConfig` (`server_config.dart`), and `ServerSelectionScreen`; updated `AuthController.startOAuth` (`auth_controller.dart`) to dynamically initialize `GoogleSignIn.instance.initialize(serverClientId: ...)` from the active server (with `GOOGLE_SERVER_CLIENT_ID` dart-define fallback) and surface detailed `GoogleSignInException` / `DioException` messages.
    - Added debug-only `network_security_config.xml` + `src/debug/AndroidManifest.xml` allowing cleartext only for `localhost` / `127.0.0.1` so `adb reverse` works on Android 13 while release builds stay strictly HTTPS.
    - Verified `go vet ./...`, Go tests (**6/6 packages PASS**), `flutter analyze` (**0 issues**), `flutter test` (**27/27 passed**), rebuilt arm64 APK, installed on `KVGQGE7XX8TOINLZ`, and enabled `adb reverse tcp:8080 tcp:8080` + `tcp:1883 tcp:1883`.
  - **Real-device Google OAuth verified + full Flutter ↔ Live Backend REST & `/ws/app` wiring completed:**
    - Fixed `kDebugMode` RFC1918 LAN HTTP support (`auth_repository.dart` + `src/debug/res/xml/network_security_config.xml`) and prevented swallowed `ServerCheckException` in `auth_controller.dart`. Verified real Google OAuth login (`POST /api/v1/auth/oauth` `200`) & relog persistence on `M2101K7BNY`.
    - Added `isLiveBackendSessionProvider` (`auth_controller.dart`) to cleanly gate real backend sessions vs. offline preview/widget tests; added LAN-aware WS URL rewriting (`resolvedWsAppUrl`, `resolvedWsDeviceUrl`) in `server_config.dart`; disconnected WS on `signOut()`.
    - Created `mobile/lib/core/network/api_sync.dart` (error envelope extractors, relative/clock formatters, type coercion, and JSON mappers matching `backend/internal/domain/models.go` verbatim) and `mobile/lib/core/network/live_sync_controller.dart` (`syncProject` parallel hydration + `/ws/app` subscribe).
    - Wired all 7 feature controllers to live Go REST endpoints: `ProjectsController`, `VariablesController`, `DevicesController` (+ live `applyDeviceStatus`), `DashboardController` (values sync + `PUT /dashboard`), `EventLogsController` (`liveTailEnabled` gating), `AutomationsController`, and `UserPrefsController` (`GET /me` + `PATCH /me/preferences`).
    - Upgraded `RealtimeController` (`/ws/app` auto-reconnect 3s, handles `var_update`/`device_status`/`cmd_ack`/`event_log`, optimistic `sendCommand` -> `POST .../command` with revert on 409/error), wired `projectActivityProvider` in `ProjectActivityView` (`GET .../activity?range=24h|7d|30d`), and updated all UI sheets/screens for async mutations, loading spinners, error snackbars, pull-to-refresh (`ProjectsScreen`), and live template seeding (`template_id`).
    - Added `mobile/test/api_sync_test.dart`; verified `flutter analyze` (**0 issues**), `flutter test` (**30/30 passed**), rebuilt arm64 APK, installed to `KVGQGE7XX8TOINLZ`, and refreshed `adb reverse tcp:8080 tcp:8080` + `tcp:1883 tcp:1883`.
  - **Slice 2 & 3 End-to-End 2-Way Live Loop Verified (HTTP + WS + MQTT):**
    - Verified user's real live project (`prj_j838qc`) and registered device (`dev_pcisw13`, secret redacted) across all 3 device protocol adapters: HTTP (`POST /api/v1/ingest/telemetry` `200` `accepted=2` in `1–3ms`), WebSocket (`/ws/device` `101`), and embedded Mochi-MQTT (`1883`).
    - Fixed post-handshake read-timeout bug in `scripts/sim_device.py` (`sock.settimeout(None)` in both `run_ws` and `run_mqtt` so long-lived idle connections stay open).
    - Confirmed full 2-way MQTT control loop from physical phone `M2101K7BNY` → Go `CommandRouter` (`3–5ms`) → Mochi-MQTT → `sim_device.py`:
      - `pump_status = false` (`cmd_id: c_5q5bxt`)
      - `fan_rpm = 34` (`cmd_id: c_ynel7a`)
      - `fan_rpm = 100` (`cmd_id: c_r2uab7`)
    - Stopped live MQTT simulator daemon cleanly after verification.
  - **Pre-pentest mobile UX fixes & Infinix Note 30 deployment:**
    - Fixed `showJustLynkSheet` keyboard auto-dismiss bug when Liquid Glass is ON (`mobile/lib/core/widgets/justlynk_controls.dart`): kept `ClipRRect` → `Stack` → `[Positioned.fill(blur/empty), sheetBox(ValueKey)]` topology constant across keyboard open/close so `TextField` `FocusNode`s never unmount.
    - Removed `Design States Preview` row from `settings_screen.dart` (deleted unused `design_states_showcase_screen.dart`) and removed the debug `Preview workspace (UI mode)` button from `sign_in_screen.dart`.
    - Added reusable `UserAvatar` (`mobile/lib/core/widgets/user_avatar.dart`) rendering Google OAuth `avatar_url` with monochrome initials fallback across `LiveScreen`, `ProjectsScreen`, `TemplatesScreen`, and `SettingsScreen` (top bar + profile card).
    - Locked app orientation to portrait via `SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])` (`main.dart`) and `android:screenOrientation="portrait"` (`AndroidManifest.xml`).
    - Added regression tests (`widget_test.dart`); verified `flutter analyze` (**0 issues**), `flutter test` (**31/31 passed**), built arm64 APK, installed on **Infinix Note 30** (`102752538O003592`), and set `adb reverse tcp:8080 tcp:8080` + `tcp:1883 tcp:1883`.
    - **Liquid Glass GPU & modal keyboard optimization (per Infinix Note 30 feedback):**
      - Lowered blur sigma (`10–12` → `5.5–6`) with `tileMode: TileMode.clamp` and `clipBehavior: Clip.hardEdge` on `FloatingNavBar`, `GlassCard`, `_FloatingCommandToast`, Builder floating bar, and `showJustLynkSheet`; enriched specular top highlight gradients so glass looks crisp at ~4× lower GPU fill cost.
      - Disabled redundant GPU blur (`enableBlur: false`) on static solid-background `GlassCard`s in `SignInScreen`, `SplashScreen`, and `OAuthVerificationScreen`.
      - Extracted `_JustLynkSheetShell` (`justlynk_controls.dart`) caching `builder(context)` once inside `RepaintBoundary`, stabilizing `maxHeight` during keyboard slide-up, and deferring blur until `ModalRoute.animation` completes (`keyboard == 0`) while keeping constant 2-slot `Stack` topology.
      - Verified `flutter analyze` (**0 issues**), `flutter test` (**31/31 passed**), rebuilt arm64 APK, and reinstalled on **Infinix Note 30** (`102752538O003592`).
    - **Notifications Center + Pre-QC polish:**
      - Added `mobile/lib/features/notifications/notifications_controller.dart` (derives live notifications from `eventLogsControllerProvider` with project name enrichment + read-state tracking) and `notifications_sheet.dart` (`NotificationBellButton` with live badge dot + `Notifications` bottom sheet with `Mark all read`, paused-alerts banner linking to `/settings`, empty state, and deep-link to `/projects/:pid?tab=logs`).
      - Wired `NotificationBellButton` across all 4 global tabs (`LiveScreen`, `ProjectsScreen`, `TemplatesScreen`, `SettingsScreen`) — zero no-op `onPressed: () {}` buttons left in `mobile/lib`.
      - Added live section refresh on `ProjectSubNav` switch (`project_shell_screen.dart`), pull-to-refresh on `ProjectEventLogsView`, and dynamic `minY`/`maxY` bounds + empty/single-point guards in `HistoryChartWidgetCard` (`dashboard_widgets.dart`).
      - Verified `flutter analyze` (**0 issues**), `flutter test` (**32/32 passed**), rebuilt arm64 APK, and reinstalled on **Infinix Note 30** (`102752538O003592`).
    - **Infinix Note 30 QC Bug Fixes (5/5 resolved):**
      - **Theme/accent/Liquid Glass persistence:** Persisted `justlynk.theme.mode`, `justlynk.theme.accent`, and `justlynk.theme.liquid_glass` via `FlutterSecureStorage` in `ThemeController` (`mobile/lib/core/theme/app_theme.dart`) with race-safe `hydrate()` and `applyServerPreferences({theme, accentHex})` synced from `GET /me` (`user_prefs_controller.dart`).
      - **Light Mode modal contrast:** Darkened `JustLynkColors.light` (`onSurfaceVariant: #3F3F46`, `textMuted: #52525B`), softened modal `barrierColor` in Light Mode (`0.32`), and raised Light Mode sheet surface opacity (`Colors.white` alpha `0.92`/`0.98`).
      - **Continuous Liquid Glass blur in modals:** Removed entrance/keyboard gating on `_JustLynkSheetShell` (`justlynk_controls.dart`) so `BackdropFilter` (`sigma 6`, `TileMode.clamp`, `Clip.hardEdge`) stays continuously active during modal drag and soft keyboard input while preserving cached `RepaintBoundary` child and constant 2-slot `Stack` topology.
      - **Event Logs cursor pagination & virtualization:** Added `pageSize = 20`, `nextCursorByProject`, `loadingMoreProjects`, filtered `fetchForProject`, and `loadMoreForProject` in `event_logs_controller.dart`; converted `ProjectEventLogsView` (`project_event_logs_view.dart`) to lazy `ListView.builder` with debounced server-side search/filter, `Load older logs` button, and local pagination fallback.
      - **Native Android system notifications:** Added `POST_NOTIFICATIONS` permission (`AndroidManifest.xml`), zero-dependency `MethodChannel('dev.justlynk.justlynk/notifications')` in `MainActivity.kt` (`justlynk_alerts` `IMPORTANCE_HIGH` channel), Dart wrapper `device_notification_service.dart`, WS alert dispatch in `realtime_controller.dart` (offline, automation, disconnected, auth_failure, error), permission prompt on live launch (`live_screen.dart`) & toggle-ON (`user_prefs_controller.dart`), and a **`Test`** button in `NotificationsSheet`.
      - Added 3 regression tests (`widget_test.dart`); verified `flutter analyze` (**0 issues**), `flutter test` (**35/35 passed**), built arm64 APK (`35.9s`), installed on **Infinix Note 30** (`102752538O003592`), and refreshed `adb reverse tcp:8080 tcp:8080` + `tcp:1883 tcp:1883`.
    - **Infinix Note 30 QC Round 2 — 3 Bugs + 3 UI/UX Polish Items (6/6 resolved):**
      - **Real server reachability dot & ping `ms`:** Added `mobile/lib/core/config/server_health_controller.dart` (`ServerReachability`, `serverDotColor`, real `/api/v1/server/info` probe with 4s timeout in `auth_repository.dart`) and removed hardcoded green dots / fake `24 ms` across `SignInScreen`, `ServerSelectionScreen` (probes Official Cloud live on mount), and `SettingsScreen` (removed `latencyMs = 24` from `UserPrefsState`).
      - **Blocked dead-server entry & clear dialogs:** `ServerSelectionScreen._saveAndConnect` now always probes reachability before saving/navigating and opens a **"Failed to Connect to Server"** `AlertDialog` (`Close` / `Retry`) when unreachable; `SplashScreen` shows `ServerUnreachableCard` (`Retry` / `Switch Server`) instead of entering `/live` offline; `_GlobalAppShell` (`app_router.dart`) watches live health outages and surfaces a **"Server Unreachable"** dialog (`Switch Server` / `Retry`) wired with `ProjectsController.refreshFromBackend` & `LiveSyncCoordinator.syncProject`.
      - **Circular zoomed `UserAvatar`:** Wrapped profile images in explicit `ClipOval` + `Transform.scale(scale: 1.18)` with `foregroundDecoration` circular border (`user_avatar.dart`).
      - **Horizontal swipe tab navigation:** Upgraded global 4-tab shell (`app_router.dart`) to custom `StatefulShellRoute` + `PageView` (`_SwipeableGlobalBranches`) and project 7-section shell (`project_shell_screen.dart`) to `PageView` synchronized with auto-scrolling `ProjectSubNav` (`Scrollable.ensureVisible`).
      - **Removed remaining UI Preview button:** Deleted `Continue in UI Preview Mode` from `OAuthVerificationScreen` and unused `enterDebugPreviewSession()` from `AuthController`.
      - **Official JL logo cropped & accent-tinted:** Cropped the JL monogram cleanly from `docs/logo_pack.jpeg` into transparent RGBA `mobile/assets/images/justlynk_logo_mark.png`, regenerated all 5 Android `mipmap-*/ic_launcher.png` icons (`#090909` bg), registered asset in `pubspec.yaml`, and updated `JustLynkLogo` to tint dynamically with `context.jl.primary` (`BlendMode.srcIn`).
      - Added 4 new widget tests + updated harness (`widget_test.dart`); verified `flutter pub get`, `flutter analyze` (**0 issues**), `flutter test` (**39/39 passed**), built arm64 APK (`58.1s`), installed on **Infinix Note 30** (`102752538O003592`), and refreshed `adb reverse tcp:8080 tcp:8080` + `tcp:1883 tcp:1883`.
    - **Re-login `Dio` lifecycle fix, official Google "G" mark, & Android Adaptive Launcher Icon:**
      - **Fixed re-login `DioException (unknown)`:** Changed `dioClientProvider` (`dio_client.dart`) from `ref.watch(serverConfigProvider)` to `ref.read(serverConfigProvider)` so updating server config never disposes the `Dio` interceptor's `Ref` while `authRepositoryProvider` (now using `ref.watch(dioClientProvider)`) holds it. Added best-effort `GoogleSignIn.instance.signOut()` on logout and clearer network error reporting in `auth_controller.dart`.
      - **Official Google "G" vector:** Replaced rough stroke arc in `_GoogleMarkPainter` (`oauth_icons.dart`) with the canonical filled Google "G" silhouette matching `GitHubMarkIcon` scale.
      - **Android 8+ Adaptive Launcher Icon:** Generated 5-density `ic_launcher_foreground.png` inside safe zone from `justlynk_logo_mark.png`, added `values/ic_launcher_background.xml` (`#090909`), `mipmap-anydpi-v26/ic_launcher.xml` & `ic_launcher_round.xml` (with Android 13+ `<monochrome>` support), and `android:roundIcon` in `AndroidManifest.xml`.
      - Added `dioClientProvider` lifecycle regression test (`api_sync_test.dart`); verified `flutter analyze` (**0 issues**), `flutter test` (**40/40 passed**), built arm64 APK (`48.7s`, adaptive icons verified inside APK), installed on **Infinix Note 30** (`102752538O003592`), and refreshed `adb reverse tcp:8080 tcp:8080` + `tcp:1883 tcp:1883`.
    - **Eliminated blank frames on slow horizontal tab swipe:**
      - Set `preload: true` on all 4 global `StatefulShellBranch` routes (`/live`, `/projects`, `/templates`, `/settings`) and `allowImplicitScrolling: true` + `AutomaticKeepAliveClientMixin` (`_KeepAlivePage`) in `app_router.dart`.
      - Enabled `allowImplicitScrolling: true` + `AutomaticKeepAliveClientMixin` (`_KeepAliveSectionPage`) on all 7 `PageView` sections in `project_shell_screen.dart`.
      - Guarded `SettingsScreen.initState()` health check to skip redundant `/server/info` probe when already checked for the active `baseUrl`.
    - **Full Backend Security Pentest, Load Benchmark & Hardening Pass (`AGENT_AUDIT.md` → `AUDIT_REPORT.md`):**
      - **Fase 1:** Upgraded `go 1.26.0` → **`go 1.26.12`** (`go.mod` & `Dockerfile`), `gorilla/websocket v1.5.3`, `x/crypto v0.62.0` (`govulncheck` **40 stdlib + 13 module advisories → `0 vulnerabilities`**); fixed `gosec G304` (`os.OpenRoot`), isolated `pprof` behind `//go:build pprof` (`G108`), removed hardcoded `JWT_SECRET` literal (`G101`) → **`gosec: 0 issues`**, **`gitleaks: 0 leaks`**; hardened `docker-compose.yml` (`127.0.0.1:27017`, `mem_limit`, `pids_limit: 512`, `no-new-privileges:true`).
      - **Fase 2 (HTTP/WS/MQTT):** Removed `middleware.RealIP` in favor of `TRUSTED_PROXIES`-only `ClientIP`; converted `HandleRefresh` to atomic `FindOneAndUpdate` + `Cache-Control: no-store`; added 64-stripe `KeyedMutex` against TOCTOU quota races; capped `?q=` to `128` runes; added mobile-safe CSWSH `ValidateWSOrigin`, `WriteTimeout: 0` global + `15s` REST timeout, WS per-user cap (`16`) & frame rate limit (`20/s`); added negative-lookup cache (`10s`), pre-auth fail limiter (`20/m`), MQTT `ClientID` hijack guard, `MAX_MQTT_CLIENTS=5000`, `StartTLS(:8883)` hook, and **active session revocation** on both MQTT & `/ws/device`.
      - **Fase 3 & 4:** Added `15s` in-memory variable schema cache (`telemetry.go`), eliminated `GET /projects` N+1 loop via `$match`/`$group`, tuned MongoDB pool (`150` / `MaxConnecting=16`) + compound indexes, and tuned `TelemetryBatcher` (`500`/`200ms`). Verified `CGO_ENABLED=1 go test -race -count=1 ./...` (**`7/7` packages PASS, `0` data race**), MQTT connect `p95` **`11.96ms → 9.44ms` (-21.1%)**, `k6` HTTP `p95` **`5.51ms → 4.91ms` (-10.9%)**, **`0` goroutine leak** (`33 → 94 → 33`), dropped `justlynk_audit_test`, rebuilt live Docker stack (`healthy`), and wrote [AUDIT_REPORT.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AUDIT_REPORT.md).
    - **Session Handoff & GitHub Docs Sync (`2026-12-24`):**
      - Generated adaptive `256×256` transparent logo assets (`docs/assets/logo-dark.png` & `logo-light.png`) for GitHub Dark/Light Mode.
      - Authored modern, comprehensive [README.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/README.md) with adaptive logo, badges, Mermaid architecture diagram, Docker quick start, Google OAuth setup, Flutter build guide, real **ESP32 MQTT/HTTP/WS** code examples, security/benchmark summary, env reference, and production checklist.
      - Updated [AGENTS.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AGENTS.md), [PROGRESS.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/PROGRESS.md), [docs/BUILD_PLAN.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/docs/BUILD_PLAN.md), [.env.example](file:///C:/Users/USER/Documents/antigravity/JustLynk/.env.example), and [.gitignore](file:///C:/Users/USER/Documents/antigravity/JustLynk/.gitignore) (`*.apk`, `audit_fixtures*.json`).
- **Next Action:** Push repo to `https://github.com/Degs1/justlynk`, test locally with real ESP32 hardware, then deploy **Official Cloud** with TLS/HTTPS/MQTTS and rotated secrets.
