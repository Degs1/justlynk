JustLynk — Product Requirements Document (PRD)

Version: 1.1

Status: Product Scope & Technical Decisions Locked

Product: JustLynk

Tagline: Connect. Monitor. Control.

1. Product Overview

1.1 Description

JustLynk adalah platform IoT berbasis cloud yang memungkinkan pengguna menghubungkan perangkat mikrokontroler, mengelola data sensor, memantau kondisi perangkat, dan mengontrol perangkat melalui dashboard yang dapat dikustomisasi.

JustLynk dirancang sebagai platform yang dapat digunakan oleh hobbyist maupun pengguna umum, dengan dukungan integrasi untuk developer melalui SDK dan protocol adapter.

Platform menyediakan infrastruktur cloud untuk komunikasi antara aplikasi pengguna dan perangkat IoT. Pengguna tidak perlu membangun backend IoT sendiri untuk mulai menggunakan platform.

1.2 Product Vision

Menyediakan platform IoT yang fleksibel, mudah digunakan, dan dapat dikembangkan melalui berbagai protokol komunikasi tanpa mengharuskan pengguna terikat pada satu jenis hardware atau protokol.

1.3 Target Users

IoT Hobbyists: Pengguna yang membuat proyek IoT menggunakan ESP32, ESP8266, Arduino, dan perangkat sejenis.

Developers: Pengguna yang membutuhkan API, SDK, dan integrasi protokol untuk proyek IoT.

General Users: Pengguna yang ingin memantau dan mengontrol perangkat melalui dashboard tanpa harus memahami infrastruktur backend.

2. Product Goals

Tujuan utama JustLynk:

Mempermudah pembuatan dan pengelolaan proyek IoT.

Menyediakan dashboard yang dapat dikustomisasi berdasarkan kebutuhan proyek.

Memisahkan pengelolaan data sensor dari tampilan dashboard melalui sistem variables.

Mendukung komunikasi perangkat melalui beberapa protokol.

Menyediakan infrastruktur cloud sebagai penghubung antara perangkat dan aplikasi.

Mendukung official cloud maupun deployment self-hosted.

Menyediakan sistem kontrol perangkat secara real-time atau mendekati real-time.

2.1 Non-Goals

Hal-hal berikut tidak termasuk dalam tujuan utama MVP:

Koneksi langsung antara aplikasi mobile dan perangkat melalui LAN.

Device discovery otomatis melalui mDNS.

Sistem gateway lokal sebagai jalur komunikasi utama.

Pengembangan firmware secara langsung di dalam aplikasi.

Menggantikan IDE atau toolchain pemrograman mikrokontroler.

Menjadi platform hardware-specific yang hanya mendukung satu jenis board.

3. Platform and Deployment

3.1 Client Platform

Platform utama:

Android sebagai prioritas pengembangan pertama.

iOS sebagai platform berikutnya.

Web dan desktop dapat dipertimbangkan untuk pengembangan lanjutan.

3.2 Deployment Model

JustLynk mendukung dua model deployment:

Official Cloud

Pengguna menggunakan infrastruktur resmi JustLynk tanpa perlu mengelola server sendiri.

Self-Hosted

Pengguna dapat menjalankan server JustLynk sendiri dan menghubungkan aplikasi melalui custom server URL.

Aplikasi harus menyediakan mekanisme pemilihan server (termasuk sebelum login) agar pengguna dapat menggunakan official cloud atau server self-hosted.

4. Core Product Modules

JustLynk terdiri dari modul-modul berikut.

4.1 Projects

Project menjadi unit utama untuk mengelompokkan perangkat, variables, dashboard, automations, dan event logs.

Functional requirements:

Pengguna dapat membuat project (dari kosong atau dari template).

Pengguna dapat mengubah informasi project.

Pengguna dapat menghapus project.

Setiap project memiliki konfigurasi dan resource tersendiri.

Setiap project memiliki dashboard sendiri.

Setiap project dapat memiliki beberapa perangkat.

4.2 Dashboard

Dashboard merupakan antarmuka utama untuk memantau dan mengontrol perangkat IoT.

Functional requirements:

Pengguna dapat membuat dashboard pada project.

Pengguna dapat menambahkan berbagai widget.

Pengguna dapat mengatur posisi dan ukuran widget.

Pengguna dapat menghubungkan widget dengan variables.

Dashboard dapat menampilkan data dari perangkat secara real-time.

Widget kontrol dapat mengirim perintah ke perangkat.

Konfigurasi dashboard disimpan pada server.

4.3 Dashboard Builder

Dashboard Builder merupakan mode khusus untuk mengatur dashboard.

Functional requirements:

Menambahkan widget dari widget library.

Menghapus widget.

Mengatur posisi widget.

Mengatur ukuran widget.

Mengubah konfigurasi widget.

Menghubungkan widget dengan variable.

Menyimpan perubahan dashboard.

Sistem layout menggunakan grid sebagai dasar penempatan widget. Ukuran widget mendukung preset dan pengaturan manual dengan grid snapping.

4.4 Widget System

Widget merupakan komponen visual dan interaktif yang digunakan untuk menampilkan atau mengontrol variables.

Widget

Fungsi

Value

Menampilkan nilai variable

Gauge

Menampilkan nilai dalam bentuk indikator

Chart

Menampilkan data historis

Switch

Kontrol ON/OFF

Slider

Mengirim nilai dalam rentang tertentu

Button

Mengirim perintah

LED

Indikator status

Label

Menampilkan teks

Temperature

Menampilkan nilai temperatur

Joystick

Kontrol input multidirectional

Image

Menampilkan gambar

Map

Menampilkan informasi lokasi

4.5 Variables

Variables menjadi sistem penghubung antara data perangkat dengan widget. Setiap variable memiliki identifier unik dalam konteks project.

Functional requirements:

Pengguna dapat membuat, mengubah, dan menghapus variable.

Variable memiliki identifier unik untuk digunakan oleh perangkat.

Variable memiliki tipe data (boolean, integer, float, string) dan mode akses (rw, telemetry_only, command_only).

Variable dapat dihubungkan dengan satu atau beberapa widget.

Data telemetry dari perangkat memperbarui nilai variable; perintah dari widget diteruskan melalui variable yang sesuai.

4.6 Devices

Devices digunakan untuk mengelola perangkat fisik yang terhubung ke project.

Functional requirements:

Pengguna dapat mendaftarkan perangkat ke project tertentu.

Setiap perangkat memiliki identitas unik dan kredensial autentikasi.

Pengguna dapat melihat status koneksi perangkat secara real-time.

Pengguna dapat merotasi dan mencabut kredensial perangkat.

Sistem dapat menerima telemetry dari perangkat dan mengirim perintah ke perangkat.

4.7 Activity

Activity menampilkan ringkasan aktivitas dan statistik pada tingkat project (bukan analitik global):

Aktivitas telemetry & distribusi protokol.

Perubahan status perangkat.

Aktivitas komunikasi & ringkasan aktivitas project.

4.8 Automations

Automations memungkinkan pengguna membuat tindakan otomatis berdasarkan kondisi tertentu (IF → THEN):

Menjalankan tindakan ketika nilai variable melewati batas.

Mengirim notifikasi ketika perangkat offline.

Mengubah nilai variable berdasarkan kondisi tertentu dengan dukungan cooldown.

4.9 Event Logs

Event Logs menyediakan catatan kejadian yang berkaitan dengan project dengan timestamp dan informasi sumber kejadian:

connected, disconnected, telemetry, command, automation, auth_failure, error.

4.10 Project Settings

Mengelola informasi project, kredensial project, preferensi protokol adapter & offline timeout, serta penghapusan project.

5. Primary User Flow

Select Server & Sign In (OAuth): Pengguna memilih Official Cloud atau Self-Hosted, lalu masuk menggunakan Google OAuth.

Create Project: Pengguna membuat project baru (kosong atau via Template).

Customize Dashboard: Pengguna membuka Dashboard Builder dan menambahkan widget.

Create Variables: Pengguna membuat variables beserta identifier dan tipe datanya.

Bind Widgets: Pengguna menghubungkan widget ke variable (misal Gauge → temperature, Switch → pump_status).

Register Device & Credentials: Pengguna mendaftarkan perangkat dan menyalin one-time device secret.

Connect Device & Exchange Data: Perangkat terhubung via MQTT/HTTP/WebSocket, mengirim telemetry, dan menerima command secara real-time.

6. Communication Architecture

6.1 Cloud-Only Connectivity

Seluruh komunikasi aplikasi dan perangkat dilakukan melalui server JustLynk. Aplikasi mobile tidak melakukan koneksi langsung ke perangkat melalui LAN sebagai jalur komunikasi utama.

6.2 Protocol Adapter

JustLynk menggunakan sistem protocol adapter agar backend tidak bergantung pada satu protokol komunikasi. Protokol awal: MQTT, HTTP, dan WebSocket. Setiap adapter menerjemahkan pesan ke format internal JustLynk yang seragam.

6.3 SDK

SDK disediakan untuk membantu developer menangani autentikasi, koneksi ke server, pengiriman telemetry, penerimaan perintah, penggunaan variable identifier, dan auto-reconnect.

7. Backend Architecture

7.1 Technology Stack

Component

Technology

Backend

Go

Database

MongoDB

Mobile Application

Flutter

Communication

Protocol Adapter

Initial Protocols

MQTT, HTTP, WebSocket

7.2 Real-Time Data

Sistem meneruskan perubahan nilai variable, status perangkat, dan event logs secara real-time ke aplikasi melalui WebSocket (/ws/app) tanpa refresh manual.

8. Authentication and Authorization

Sistem membedakan autentikasi pengguna dengan autentikasi perangkat.

8.1 User Authentication (OAuth Only)

Autentikasi pengguna menggunakan OAuth 2.0 / OIDC (prioritas utama: Google Sign-In; opsional: GitHub). Aplikasi tidak menyimpan password pengguna.

Flutter melakukan native Google Sign-In untuk memperoleh id_token.

Aplikasi mengirim id_token ke endpoint server aktif (POST /api/v1/auth/oauth) pada Official Cloud maupun Self-Hosted.

Server memverifikasi signature token terhadap JWKS provider, membuat akun otomatis pada login pertama, lalu menerbitkan pasangan JustLynk JWT (access_token 15 menit + refresh_token 30 hari).

8.2 Project and Device Credentials

Kredensial memiliki scope akses yang jelas dan tidak memberikan akses tanpa batas.

Kredensial sensitif hanya ditampilkan satu kali saat dibuat atau dirotasi.

Secret disimpan dalam bentuk hash di database dan dapat dicabut (revoke) atau dirotasi kapan saja.

9. Functional Requirements Summary

ID

Requirement

Priority

FR-001

User authentication (OAuth)

Must

FR-002

Project management

Must

FR-003

Dashboard management

Must

FR-004

Dashboard Builder

Must

FR-005

Widget management

Must

FR-006

Variable management

Must

FR-007

Device registration

Must

FR-008

Device authentication

Must

FR-009

Cloud device connectivity

Must

FR-010

Telemetry processing

Must

FR-011

Variable synchronization

Must

FR-012

Device command handling

Must

FR-013

MQTT adapter

Must

FR-014

HTTP adapter

Must

FR-015

WebSocket adapter

Must

FR-016

Event Logs

Should

FR-017

Activity

Should

FR-018

Automations

Should

FR-019

Self-hosted server support

Must

FR-020

Official Cloud support

Must

10. Non-Functional Requirements

Performance: Update dashboard real-time tanpa refresh manual; latency telemetry device → dashboard < 300 ms (p95); minimal 500 concurrent device connections per single instance Go (1 vCPU / 1 GB RAM).

Reliability: Menangani perangkat disconnect/reconnect dengan graceful; kegagalan koneksi tidak merusak konfigurasi project; menolak command yang tidak valid.

Security: Koneksi terenkripsi (TLS/HTTPS/MQTTS/WSS); autentikasi perangkat wajib; isolasi resource per owner_id; secret di-hash dan mendukung revoke.

Scalability: Arsitektur modular memungkinkan penambahan protocol adapter baru tanpa mengubah core backend.

11. MVP Scope

Must Have: OAuth auth, Project CRUD, Dashboard & Builder, Basic widgets, Variables, Device registration & credentials, Cloud connectivity, Telemetry ingestion, Real-time dashboard updates, Basic device control, MQTT/HTTP/WebSocket adapters, Official Cloud & Self-Hosted server selection.

Should Have: Activity, Event Logs, Basic automations, Historical chart data, Templates.

12. Acceptance Criteria

MVP dinyatakan memenuhi kebutuhan dasar apabila seluruh alur dari pemilihan server, OAuth sign-in, pembuatan project, penyusunan dashboard & variable, registrasi device, pengiriman telemetry via adapter, pembaruan dashboard real-time, hingga pengiriman command ke device berjalan end-to-end dengan isolasi data antar pengguna.

13. Important Product Constraints

Backend menggunakan Go; Database utama menggunakan MongoDB; Mobile menggunakan Flutter.

Komunikasi perangkat menggunakan cloud sebagai perantara (bukan direct LAN/mDNS).

Menggunakan protocol adapter (MQTT bukan satu-satunya protokol).

Official Cloud dan Self-Hosted tetap didukung penuh.

Variable menjadi penghubung utama antara data perangkat dan widget.

Project menjadi unit utama pengelolaan resource.

14. Locked Technical Decisions (v1.1)

ID & Credential Format:

Resource ID menggunakan prefix readable + ULID/nanoid: usr_, prj_, dev_, var_, dsh_, aut_, evt_, rtk_.

Project Key: jk_prj_<32-byte-base62> (scope: telemetry:write, command:read).

Device Secret: jk_dev_<32-byte-base62> (scope: terbatas pada 1 device_id dan project_id).

Semua secret disimpan sebagai hash SHA-256 bersama 4 karakter terakhir (last4) untuk masking UI (jk_dev_••••8f3a).

Skema Telemetry Historis: Menggunakan MongoDB Time Series Collection (telemetry_history) dengan metaField: "meta" (project_id, device_id, variable_key, protocol) dan timeField: "ts".

Retensi Data: Default TTL 30 hari (expireAfterSeconds: 2592000) untuk telemetry_history dan event_logs. Dapat diubah via DATA_RETENTION_DAYS pada Self-Hosted.

Delivery Guarantee:

Telemetry: At-most-once (MQTT QoS 0 / HTTP) dengan last-known value tersimpan di dokumen variables.

Command: At-least-once (MQTT QoS 1) dengan status ACK. Jika device offline, server mengembalikan error DEVICE_OFFLINE.

SDK Reconnect & Buffering: Exponential backoff (1s → 2s → 4s → max 30s) dengan ring buffer opsional di sisi SDK (maksimal 50 pesan).

Resource Limits (Configurable via ENV):

Official Cloud (Free Tier): maks 5 projects, 10 devices/project, 30 variables/project, 20 widgets/dashboard, 10 automations/project.

Self-Hosted: Unlimited secara default.

Ownership (MVP): Single-owner (owner_id pada projects). Kolaborasi multi-user disiapkan untuk fase pasca-MVP.

Automation Engine: Event-driven evaluator di backend Go yang dipicu saat variable berubah nilai atau heartbeat device timeout, dilengkapi cooldown_sec.

15. Document Governance

PRD.md — Apa yang dibangun, mengapa, dan batasan produk.

DESIGN.md — Desain visual, komponen UI, typography, warna, spacing, dan animasi.

DB_SCHEMA.md — Struktur MongoDB collections, tipe data, dan indexes.

API_CONTRACT.md — Kontrak REST API, App WebSocket, dan Device Protocol Adapters.

AGENTS.md — Aturan arsitektur, pilihan library, dan guardrails untuk AI coding agent.

BUILD_PLAN.md — Urutan eksekusi vertical slice dan setup lokal.