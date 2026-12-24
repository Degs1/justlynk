# JustLynk Backend Security Pentest & Performance Audit Report

- **Tanggal:** `2026-12-24`
- **Target Audit:** Go Backend (`HTTP REST`, `/ws/app`, `/ws/device`, Embedded `Mochi-MQTT`), MongoDB 7, & `docker-compose.yml`
- **Environment:** Terisolasi di database sementara **`justlynk_audit_test`** (`HTTP_PORT=18080`, `MQTT_PORT=11883`, `PPROF_ADDR=127.0.0.1:16060`) — database produksi lokal `justlynk` & project `prj_j838qc` **tidak disentuh**.

---

## 1. Before vs After — Static Analysis & Security Scans

| Tool / Pemeriksaan | Baseline (Before) | Final (After) | Status |
|---|---|---|---|
| `govulncheck ./...` | **40 CVE stdlib (`go1.26.0`)** + 8 imported / 5 required module advisories | **`0 vulnerabilities`** (`go1.26.12` + `gorilla/websocket v1.5.3`, `x/crypto v0.62.0`, `x/net`, `grpc`) | PASS |
| `gosec -quiet -exclude-dir=cmd/mqttbench ./...` | **1 issue** (`G304 CWE-22` di `config.go:103`) | **`0 issues`** (`0` `#nosec`; `os.OpenRoot`, `pprof` di balik `//go:build pprof`, tidak ada literal secret) | PASS |
| `gitleaks dir . --redact` | **`0 leaks`** (284.08 MB scanned) | **`0 leaks`** | PASS |
| `CGO_ENABLED=1 go test -race -count=1 ./...` | `6/6` paket test pass | **`7/7` paket test pass (`0` data race)** incl. suite pentest HTTP/WS/MQTT | PASS |

---

## 2. Daftar Celah Keamanan yang Ditemukan & Ditutup

### Fase 1 — Toolchain, Secrets & Container Hardening
1. **Upgrade Go `1.26.0` → `1.26.12`** di [go.mod](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/go.mod) & [Dockerfile](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/Dockerfile) + upgrade modul transitif rentan (`govulncheck` turun ke `0`).
2. **Path Traversal (`G304`) di loader `.env`** ([config.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/config/config.go)): Menggunakan `os.OpenRoot(dir)` + `root.Open(base)` dan menghapus literal `defaultDevJWTSecret`.
3. **Validasi Kekuatan `JWT_SECRET`** ([config.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/config/config.go)): Fail-fast di mode `official_cloud` jika `< 32` byte atau memakai placeholder; log warning di mode `self_hosted`.
4. **Isolasi `pprof`** ([pprof_enabled.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/cmd/server/pprof_enabled.go), [pprof_disabled.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/cmd/server/pprof_disabled.go)): Diisolasi di balik build tag `//go:build pprof` dan khusus `127.0.0.1` — binary produksi Docker **tidak** meng-compile `net/http/pprof`.
5. **Hardening `docker-compose.yml`** ([docker-compose.yml](file:///C:/Users/USER/Documents/antigravity/JustLynk/docker-compose.yml)): Port MongoDB `27017` di-bind khusus `127.0.0.1`, ditambah `mem_limit`, `pids_limit: 512`, dan `security_opt: ["no-new-privileges:true"]`.

### Fase 2A — HTTP / REST API & MongoDB
1. **Rate-Limit Bypass via `X-Forwarded-For` Spoofing** ([router.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/httpapi/router.go), [ratelimit.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/security/ratelimit.go)): Menghapus `middleware.RealIP` dan hanya mempercayai header `X-Forwarded-For` / `X-Real-IP` jika `r.RemoteAddr` cocok dengan `TRUSTED_PROXIES`.
2. **Refresh Token Replay Race** ([auth_handlers.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/httpapi/auth_handlers.go)): Mengganti `FindOne` + `UpdateOne` menjadi **atomic `FindOneAndUpdate`** + header `Cache-Control: no-store`. Terverifikasi 10 request paralel: **tepat 1× `200`, 9× `401`**.
3. **TOCTOU Quota Race** ([keyed_mutex.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/security/keyed_mutex.go)): Menambahkan 64-stripe `KeyedMutex` di `ProjectsHandlers`, `DevicesHandlers`, `VariablesHandlers`, dan `AutomationsHandlers`. Terverifikasi 15 request paralel dengan limit `3`: **tepat 3× `201`, 12× `403`**.
4. **ReDoS & Query Cap / CORS Hygiene:** Membatasi parameter `?q=` maks `128` rune (`400 INVALID_QUERY`) di `projects`, `variables`, `logs`, `templates`, serta memastikan CORS menghormati `ALLOWED_ORIGINS` dan tidak pernah menggabungkan `*` dengan `Allow-Credentials: true`.
5. **BOLA / IDOR Matrix (21 endpoint) & JWT Hardening (`alg: none`, tampered, wrong secret, missing):** Seluruhnya ditolak (`404`/`403`/`401`) di [security_audit_test.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/httpapi/security_audit_test.go).

### Fase 2B — WebSocket (`/ws/app` & `/ws/device`)
1. **Mobile-Safe CSWSH `CheckOrigin`** ([ratelimit.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/security/ratelimit.go), [hub.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/realtime/hub.go), [handler.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/adapters/wsdevice/handler.go)): Mengizinkan request tanpa `Origin` (Flutter mobile / ESP32), menolak `Origin` browser di luar allowlist (`403`).
2. **`http.Server.WriteTimeout` vs WS Idle:** Diubah ke `WriteTimeout: 0` pada `http.Server` ([main.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/cmd/server/main.go)) sambil menerapkan `middleware.Timeout(15s)` khusus route `/api/v1` REST.
3. **Batas Koneksi & Rate-Limit Frame WS:** Maks `16` koneksi `/ws/app` per `user_id` (`429`) dan rate limit pesan inbound `20 msg/s` burst `40` per koneksi.
4. **Active Session Kick:** `wsdevice.Handler.DisconnectDevice/DisconnectProject` langsung menutup socket saat secret dirotasi, device dihapus, atau protokol dinonaktifkan.

### Fase 2C — Embedded Mochi-MQTT (`:1883` / `:8883`)
1. **Negative Cache & Pre-Auth Fail Limiter** ([device_auth.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/auth/device_auth.go), [adapter.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/adapters/mqtt/adapter.go)): Negative cache `10s` (maks `20.000` entri) + rate limit percobaan auth gagal per-IP (`20/m` burst `20`) di MQTT, WS, & HTTP ingest.
2. **ClientID Hijack Guard, Connection Cap & Active Kick:** Menolak `ClientID` kosong/`>128` char atau milik `DeviceID` lain yang sedang aktif, membatasi `MAX_MQTT_CLIENTS` (default `5000`), dan langsung memutus (`cl.Stop`) sesi MQTT aktif saat kredensial dicabut/dirotasi.
3. **TLS `:8883` Hook:** Menambahkan `Adapter.StartTLS(port, certFile, keyFile)` (aktif otomatis bila `MQTT_TLS_CERT_FILE` & `MQTT_TLS_KEY_FILE` diisi).
4. **ACL Strict Isolation:** Verified exact-topic + penolakan wildcard `+`, `#`, `justlynk/#`, dan `$SYS/#`.

---

## 3. Before vs After — Load Test & Profiling (`k6` + `mqttbench` + `pprof`)

Beban identik: **`150` device MQTT (`4 msg/s` × `10s` + 3 gelombang reconnect storm)** + **`k6` (`30 HTTP VUs` + `15 WS VUs` × `10s`)**.

| Metrik | Baseline (Before) | Optimized (After) | Perubahan |
|---|---|---|---|
| MQTT Connected / Publish OK | `150/150` · `6.000/6.000` (`0` err) | `150/150` · `6.000/6.000` (`0` err) | Stabil `0%` error |
| MQTT Throughput | `588.08 msg/s` | **`588.27 msg/s`** | +0.03% |
| MQTT Connect `p50` | `7.12 ms` | **`6.95 ms`** | **-2.4%** |
| MQTT Connect `p95` | `11.96 ms` | **`9.44 ms`** | **-21.1%** |
| MQTT Connect `p99` | `12.39 ms` | **`10.34 ms`** | **-16.5%** |
| MQTT Reconnect Storm (3 waves) | `450/450` (`0` err) | **`450/450` (`0` err)** | Stabil `0%` error |
| `k6` HTTP Requests (`req/s`) | `6.219` (`459.88 req/s`) | **`6.272` (`462.93 req/s`)** | +0.7% |
| `k6` HTTP Latency `p50` | `1.09 ms` | **`1.08 ms`** | -0.9% |
| `k6` HTTP Latency `p95` | `5.51 ms` | **`4.91 ms`** | **-10.9%** |
| `k6` WS Messages (`0` WS errors) | `31.615` | **`32.026`** | **+1.3%** |
| Peak RAM (`justlynk-backend`) | `99.48 MB` | **`97.08 MB`** (`88.41 MB` post-15s) | **-2.4%** |
| Goroutine Leak Check (idle → peak → +15s) | `19 → 80 → 19` | **`33 → 94 → 33`** | **0 leak** *(+14 pool warm conns dari `SetMinPoolSize(10)`)* |

> **Catatan `http_fail_rate` ~98% di `k6`:** Seluruh `30` VU berjalan dari 1 IP (`127.0.0.1`), sehingga `apiLimiter` (`120/m` burst `40`) langsung mengembalikan **`429 RATE_LIMITED`** — membuktikan rate-limiter anti-spoof aktif menahan banjir dari 1 IP.

### Optimasi Performa Utama yang Diterapkan
- **In-memory variable schema cache** (`15s` TTL, invalidasi instan saat CRUD) di [telemetry.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/engine/telemetry.go) — menghilangkan query `db.variables.Find` di setiap paket telemetri.
- **Eliminasi N+1 `GET /api/v1/projects`** ([projects_handlers.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/httpapi/projects_handlers.go)) — mengganti `2×N` `CountDocuments` menjadi 1 agregasi `$match` + `$group`.
- **Compound Indexes & Pool Tuning MongoDB 7** ([mongo.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/database/mongo.go)): `SetMaxPoolSize(150)`, `SetMaxConnecting(16)`, index `{project_id, owner_id, status}` di `devices` dan `{owner_id, last_telemetry_at, updated_at}` di `projects`.
- **Time-series Batcher tuning** ([batcher.go](file:///C:/Users/USER/Documents/antigravity/JustLynk/backend/internal/engine/batcher.go)): `maxBatch: 500`, `200ms` flush tick (`12.578` point tersimpan dalam ~10s pada beban baseline).

---

## 4. Sisa Risiko / Tindakan Manual Sebelum Rilis Produksi
1. **Rotasi `JWT_SECRET` di `.env`:** Ganti nilai sekarang (22 karakter) dengan string acak `>= 32` byte (wajib sebelum mode `DEPLOYMENT_MODE=official_cloud`).
2. **Rotasi secret device testing `dev_pcisw13`:** Buat ulang secret dari app sebelum produksi karena pernah dipakai selama sesi debugging.
3. **Aktifkan TLS / Reverse Proxy:** Pasang reverse proxy TLS (Caddy/Nginx/Cloudflare) untuk HTTPS + WSS, isi `TRUSTED_PROXIES` dan `ALLOWED_ORIGINS`, serta isi `MQTT_TLS_CERT_FILE` / `MQTT_TLS_KEY_FILE` untuk port `:8883` (lalu tutup `:1883` plaintext di firewall produksi).
4. **Hapus akun/data testing** sebelum membuka akses publik.
