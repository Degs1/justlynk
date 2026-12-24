# Checklist Pentest & Optimasi Backend IoT JustLynk (Go: HTTP, WS, MQTT + MongoDB 7)

## Aturan Main Agent
- [x] Jalankan **HANYA** di environment lokal/staging dengan dummy device & database testing (`justlynk_audit_test`).
- [x] Jangan langsung refactor sebelum mengambil angka **baseline** (security scan + load test).
- [x] Terapkan pola: **1 perbaikan → jalankan ulang tes → catat hasil Before/After**.
- [x] Semua test yang sudah ada (Go backend & Flutter mobile) wajib tetap pass setelah perubahan.

---

## Tooling Referensi Lokal (Windows)
| Kebutuhan | Command |
|---|---|
| Dependency CVE scan | `cd backend; go run golang.org/x/vuln/cmd/govulncheck@latest ./...` |
| Go SAST | `cd backend; go run github.com/securego/gosec/v2/cmd/gosec@latest -quiet -exclude-dir=cmd/mqttbench ./...` |
| Secret scan (tanpa `.git`) | `gitleaks dir . --redact` |
| Race detector | `cd backend; $env:CGO_ENABLED="1"; go test -race -count=1 ./...` *(memakai `C:\MinGW\bin\gcc.exe` `x86_64-w64-mingw32`)* |
| Load test HTTP + WS | `k6 run scripts/audit/k6_http_ws.js` |
| Load test MQTT | Custom lightweight Go MQTT benchmarker (`backend/cmd/mqttbench/main.go`) |

---

## Fase 1: Static Analysis, Secret Hygiene, Concurrency & Infra Hardening
- [x] Jalankan `govulncheck ./...` dan selesaikan vulnerability yang terdeteksi (upgrade ke `go 1.26.12` + `gorilla/websocket v1.5.3` + `x/crypto v0.62.0` → **`0 vulnerabilities`**).
- [x] Jalankan `gosec -quiet -exclude-dir=cmd/mqttbench ./...` (perbaiki `G304` dengan `os.OpenRoot`, `G108` dengan `//go:build pprof`, `G101` hapus hardcoded secret → **`0 issues`**).
- [x] Jalankan `gitleaks dir . --redact` (**`0 leaks`** pada 284.08 MB).
- [x] Jalankan `CGO_ENABLED=1 go test -race -count=1 ./...` (**`7/7` paket PASS, `0` data race**).
- [x] Pastikan semua handler & worker menerima `context.Context` untuk pembatalan bersih & graceful shutdown.
- [x] **Infra, `.env`, & `pprof` Isolation:** Validasi `JWT_SECRET`, bind MongoDB `27017` ke `127.0.0.1`, tambah `mem_limit`/`pids_limit`/`no-new-privileges:true`, isolasi `pprof` di build tag `//go:build pprof` & loopback.

---

## Fase 2: Pentest per Protokol & Business Logic JustLynk

### A. HTTP / REST API & MongoDB Security
- [x] **BOLA / IDOR Test:** Matriks 21 endpoint `/api/v1/projects/{pid}/*` antar User A & User B — semua ditolak `404`/`403` (`security_audit_test.go`).
- [x] **Auth, JWT & Refresh Token Replay Race:** Uji missing/expired/tampered/`alg: none`/wrong-sig (`401`) & 10× concurrent `POST /auth/refresh` (atomic `FindOneAndUpdate` → tepat `1× 200`, `9× 401`).
- [x] **Rate-Limit Bypass via `X-Forwarded-For` Spoofing:** Hapus `middleware.RealIP`, hanya percaya forwarding header dari `TRUSTED_PROXIES`.
- [x] **NoSQL / BSON Operator & ReDoS Injection:** Penolakan map operator JSON pada coercion + batas panjang `?q=` (`<= 128` rune, `regexp.QuoteMeta`).
- [x] **Payload Caps & Timeouts:** `http.MaxBytesReader` (`64KB`/`256KB`), REST timeout `15s`, rate limiting aktif.
- [x] **TOCTOU Quota Race & Automation Backpressure:** Striped `KeyedMutex` (64 stripe) — 15× concurrent `POST /projects` limit `3` → tepat `3× 201`, `12× 403`.
- [x] **CORS & Security Headers:** Allowlist `ALLOWED_ORIGINS`, tanpa `*` + `Allow-Credentials: true`, header `nosniff`/`DENY`/`no-referrer`.

### B. WebSocket (`/ws/app` & `/ws/device`)
- [x] **Origin Check (CSWSH) Mobile-Safe:** Kosong (mobile/device) diizinkan; browser `Origin` di luar allowlist ditolak (`403`).
- [x] **`http.Server.WriteTimeout` vs Koneksi WS Panjang:** `WriteTimeout: 0` global + per-route timeout `15s` khusus REST `/api/v1`.
- [x] **Auth Handshake & Isolasi Tenant:** JWT/device secret diverifikasi sebelum upgrade, cek owner `subscribe`/`command`, active kick di `/ws/device`.
- [x] **Proteksi DoS & Zombie Connection:** `SetReadLimit(16KB)`, ping/pong `30s`, write timeout `5s`.
- [x] **Connection & Message Rate Limit:** Maks `16` koneksi `/ws/app` per user (`429`) + limit `20 msg/s` burst `40` per koneksi.

### C. Embedded Mochi-MQTT (`:1883` / `:8883`)
- [x] **Autentikasi Broker:** Anonymous login mati, kredensial unik per device (`SHA-256` constant-time).
- [x] **Pre-Auth Brute-Force & Negative-Lookup Flood Protection:** Negative cache `10s` (maks `20.000` entri) + rate limit auth gagal per-IP (`20/m` burst `20`).
- [x] **ACL & Isolasi Topic:** Exact-topic `telemetry` (write) & `command` (read); tolak cross-device/project & write-to-command.
- [x] **Wildcard Abuse:** Tolak `+`, `#`, `justlynk/#`, `$SYS/#`.
- [x] **ClientID Takeover & Active Kick:** Cegah pembajakan `ClientID` antar device + `cl.Stop` langsung saat secret rotasi / device dihapus / protokol dimatikan.
- [x] **Transport, Payload & Connection Cap:** Batas `16KB`, maks `64` field, `MAX_MQTT_CLIENTS=5000`, serta dukungan `StartTLS(:8883)`.

---

## Fase 3: Load Testing, Profiling & Optimasi (MongoDB 7)
- [x] **Baseline Metrics:** Tercatat di [AUDIT_REPORT.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AUDIT_REPORT.md).
- [x] **Load Test HTTP + WS (`k6`):** `30 HTTP VUs + 15 WS VUs × 10s` (`6.272` reqs, `32.026` WS msgs, `0` WS errors).
- [x] **Load Test MQTT (Go Benchmarker):** `150` device × `10s` (`6.000/6.000` pub OK, `588.27 msg/s`, `450/450` reconnect storm OK).
- [x] **Goroutine Leak Check:** Before `19 → 80 → 19`, After `33 → 94 → 33` (**`0` leak**).
- [x] **CPU & Heap Profiling / Hot-Path Optimization:** In-memory variable schema cache (`15s` TTL), eliminasi N+1 `GET /projects`, batcher `500`/`200ms`.
- [x] **MongoDB 7 Query Plan & Pool:** `.explain("executionStats")` terverifikasi `IXSCAN` di `projects`, `devices`, `variables`, `event_logs`; pool `MaxPoolSize=150`, `MaxConnecting=16`.

---

## Fase 4: Verifikasi & Laporan Akhir
- [x] Seluruh security integration test (HTTP, WS, MQTT) & `go test -race -count=1 ./...` hijau (`7/7`).
- [x] Re-benchmark skenario identik selesai & dibandingkan dengan baseline.
- [x] Ringkasan **Before vs After** ditulis di [AUDIT_REPORT.md](file:///C:/Users/USER/Documents/antigravity/JustLynk/AUDIT_REPORT.md).
- [ ] **Pre-Production Manual Checklist (User):** Rotasi `JWT_SECRET` (≥ 32 karakter acak) di `.env`, rotasi secret device testing `dev_pcisw13`, dan aktifkan TLS (`:443` / `:8883`) saat deploy ke server publik.
