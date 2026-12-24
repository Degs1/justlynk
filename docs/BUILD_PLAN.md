# JustLynk — Execution Build Plan (`BUILD_PLAN.md`)

Gunakan pendekatan Vertical Slice (backend + mobile berjalan end-to-end per tahap) agar setiap fitur bisa langsung dites tanpa menumpuk bug.

> **Status:** Seluruh Phase 0 & Slices 1–7 serta pass Pentest/Hardening backend telah **selesai & terverifikasi**. Lihat [PROGRESS.md](../PROGRESS.md) dan [AUDIT_REPORT.md](../AUDIT_REPORT.md) untuk detail terbaru.

## Phase 0 — Local Environment & Core Skeleton
- [x] Buat `docker-compose.yml` untuk MongoDB 7+ lokal (sekaligus cikal bakal Self-Hosted stack).
- [x] Bootstrap `backend/` (Go module, `chi`, koneksi MongoDB + auto-create indexes & Time Series collection dari `DB_SCHEMA.md`).
- [x] Bootstrap `mobile/` (Flutter, `riverpod`, `go_router`, `dio`, `app_theme.dart`, komponen `GlassCard`, `StatusPill`, dan `FloatingNavBar` dari `DESIGN.md`).

## Slice 1 — Server Selection & Google OAuth
- [x] Backend: `GET /api/v1/server/info`, `POST /api/v1/auth/oauth`, `POST /api/v1/auth/refresh`, `POST /api/v1/auth/logout`, JWT auth middleware.
- [x] Mobile: Splash & Session Check, Server Selection (Official Cloud vs Self-Hosted + Test Connection), Unified OAuth Sign-In Page, OAuth Verification/Error State.
- [x] Test: Login dengan Google → token tersimpan di `flutter_secure_storage` → restart app langsung masuk ke Live Page.

## Slice 2 — Projects, Variables, & Devices CRUD
- [x] Backend: CRUD `/projects`, `/variables`, `/devices` (termasuk SHA-256 secret hashing, one-time reveal, rotate, dan revoke).
- [x] Mobile: Projects Page, Create Project Sheet, Project Settings, Variables Page (+ Create/Edit Sheet), Devices Page (+ Register & One-Time Secret Reveal Modal).
- [x] Test: Buat project → buat variable `temperature` & `pump_status` → register device → salin `dev_...` dan `jk_dev_...`.

## Slice 3 — First End-to-End Real-Time Loop (HTTP Adapter + App WS)
- [x] Backend:
  - `engine/telemetry.go` (validasi tipe data, update `variables.current_value`, insert `telemetry_history`, broadcast ke App WS).
  - `adapters/httpingest` (`POST /api/v1/ingest/telemetry` + piggyback pending commands).
  - `realtime/hub.go` (`/ws/app` subscribe & broadcast).
- [x] Simulator: Buat `scripts/sim_device.py` yang mengirim dummy `temperature` & `soil_moisture` tiap 2 detik via HTTP.
- [x] Mobile: Live Page & Project Dashboard dasar dengan widget interaktif (Value/Temperature, Gauge, Switch, Chart, Slider, dll.).
- [x] Test: Jalankan `sim_device.py` → angka di Flutter berubah otomatis tanpa refresh → tekan Switch di Flutter → `sim_device.py` menerima command.

## Slice 4 — Dashboard Builder & Full 12-Widget System
- [x] Backend: `GET`/`PUT /projects/:pid/dashboard`, `GET /variables/:key/history`.
- [x] Mobile: Dashboard Builder (grid snap, drag/resize), Widget Library (12 widget), Widget Configuration (variable binding + live preview), implementasi sisa widget (Gauge, Chart, Slider, Button, LED, Label, Joystick, Image, Map).

## Slice 5 — MQTT & WebSocket Device Adapters
- [x] Backend:
  - `adapters/mqtt` menggunakan `mochi-mqtt` embedded (auth via `device_id` + `device_secret`, routing topic `justlynk/{pid}/{did}/telemetry` & `.../command`).
  - `adapters/wsdevice` (`/ws/device`).
  - `worker/offline_detector.go` untuk mengubah status device menjadi `offline` saat melewati `offline_timeout_sec`.
- [x] Simulator: Tambahkan mode `--protocol mqtt` dan `--protocol ws` di `scripts/sim_device.py`.

## Slice 6 — Activity, Event Logs, Automations, & Templates
- [x] Backend: Event logger terintegrasi di semua engine, endpoint `/activity`, `/logs` (+ live tail di `/ws/app`), `/automations` (+ event-driven evaluator dengan cooldown), dan `/templates`.
- [x] Mobile: Activity Page, Event Logs Page (filter + Live Tail + cursor pagination), Automations Page (+ Rule Builder Sheet), Templates Page (+ Preview Sheet).

## Slice 7 — Polish, Design States, & Self-Hosted Packaging
- [x] Mobile: Implementasi penuh 7 Design States (Empty, Loading Skeleton, Offline Banner & Stale Widgets, Error, Confirmation Dialogs, Light Theme, Custom Accent Color) + Global Settings + Notifications Center.
- [x] Deployment: Finalisasi `backend/Dockerfile` dan `docker-compose.yml` agar pengguna Self-Hosted bisa menjalankan JustLynk hanya dengan `docker compose up -d`.

## Post-MVP — Pentest, Load Testing & Hardening
- [x] Static analysis (`govulncheck`, `gosec`, `gitleaks`, `go test -race`) & `k6` + Go MQTT benchmarker (`AUDIT_REPORT.md`).
- [x] Upgrade `go 1.26.12`, fix `X-Forwarded-For` spoofing, atomic refresh token rotation, TOCTOU quota locks, CSWSH `Origin`, active MQTT/WS session revocation, in-memory variable schema cache, dan N+1 aggregation fix.
