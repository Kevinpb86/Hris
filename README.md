# HRIS — Human Resource Information System

Sistem informasi SDM (*Human Resource Information System*) full-stack berbasis web dan mobile untuk pengelolaan **Karyawan**, **Absensi GPS**, **Pengajuan Cuti & Lembur**, **Approval Berjenjang**, **Payroll PDF**, dan **Employee Self-Service (ESS)** menggunakan **Golang (Gin + GORM)**, **Next.js (App Router + TypeScript + Tailwind CSS + Recharts)**, **Flutter**, dan **MySQL**.

---

## Fitur Utama

### Portal Web (`frontend/`) — HR Admin, Manager & Karyawan
* **Dashboard Analitik HR**: Ringkasan kehadiran harian, distribusi departemen, serta antrean persetujuan cepat.
* **Manajemen Karyawan**: Pencarian, filter departemen, serta tambah/edit profil karyawan lengkap beserta rekening bank payroll, NPWP, BPJS Kesehatan, dan BPJS Ketenagakerjaan.
* **Absensi, Lembur & Koreksi**: Check-in/out GPS + validasi radius geofencing kantor, pengaturan titik geofence (HR Admin), pengajuan lembur & koreksi absensi beserta pembatalan pengajuan berstatus pending.
* **Pengajuan & Kuota Cuti**: Saldo kuota cuti real-time untuk 4 kategori standar (**Cuti Tahunan**, **Cuti Sakit**, **Cuti Menikah**, **Cuti Penting**), upload surat/lampiran, dan pelacakan status approval.
* **Approval Berjenjang**: Persetujuan/penolakan Manager & HR Admin untuk cuti, lembur, dan koreksi absensi.
* **Payroll & Slip Gaji Pribadi**: Kalkulasi periode penggajian, perubahan status `draft` → `approved` → `paid`, cetak halaman, dan tombol **Unduh PDF** langsung dari server.
* **Info Perusahaan & Kalender Hari Libur**: Pengumuman HR dan kartu **Kalender Hari Libur** dengan modal kalender bulanan interaktif, tautan langsung **Google Calendar**, dan ekspor kalender **`.ics`**.
* **Profil & Keamanan Akun**: Upload/hapus **Foto Profil**, **Edit Profil** (nama lengkap, email login, nomor HP, bank, NPWP, BPJS), dan ubah password mandiri.

### Aplikasi Mobile (`mobile/`) — Employee Self-Service
* **Landing Profil Perusahaan Dinamis**: Mengambil metadata perusahaan, radius geofence, dan jadwal shift default dari `GET /api/v1/public/company-profile`.
* **Absensi GPS, Progres Shift & Selfie**: Progres jam kerja dinamis berdasarkan `default_shift`, validasi radius kantor secara real-time, unggah foto check-in/out, serta pengajuan lembur & koreksi absensi (filter `?mine=true` dan pembatalan koreksi pending).
* **Kuota & Pengajuan Cuti (Grid 2×2)**: Tampilan 4 kuota cuti seimbang (**Cuti Tahunan**, **Cuti Sakit**, **Cuti Menikah**, **Cuti Penting**) plus card **Hari Libur Nasional** dengan link **Buka Kalender** interaktif.
* **Slip Gaji Pribadi**: Toggle privasi nominal, filter status (`Semua`, `Dibayarkan`, `Disetujui`), rincian komponen pendapatan & potongan, serta tombol **Unduh PDF Slip Gaji**.
* **Profil, Keamanan & Kartu Akses Full-Screen**:
  * **Kartu Akses Karyawan (`DigitalIdCardScreen`)**: Layar full-screen vertikal bergaya Access Pass dengan animasi flip 3D ke sisi belakang untuk **QR Code ukuran besar** terverifikasi **HMAC-SHA256** (`GET /employees/me/id-card`) dan mode layar **Terang** saat scanning.
  * **Edit Profil Terpadu**: Modal edit mandiri untuk foto profil, email login, nama, nomor HP, rekening bank, NPWP, dan BPJS, serta **Ganti Password**.
  * **Sesi Login Aktif & Info HR**: Pantau daftar perangkat login aktif, cabut sesi perangkat lain (`Keluar Perangkat Lain`), baca feed **Notifikasi HRIS**, serta buka **Kalender Libur Nasional**.

---

## Arsitektur Proyek

```text
Hris/
├── docs/
│   └── API.md                     # Referensi lengkap REST API endpoints
├── backend/                       # REST API Golang 1.26 (Gin, GORM, JWT, RBAC, MySQL)
│   ├── cmd/
│   │   ├── api/main.go            # HTTP server entrypoint (:8080) & routing /api/v1
│   │   └── seed/main.go           # Seeder data demo & backfill kuota cuti
│   ├── internal/
│   │   ├── config/                # Konfigurasi environment
│   │   ├── database/              # Koneksi MySQL GORM
│   │   ├── handler/               # Auth, Employee, Attendance, Leave, ESS, Approval, Payroll, Notification, Upload
│   │   ├── middleware/            # JWT Auth + validasi sesi & Role RBAC
│   │   ├── model/                 # Model GORM (User, Employee, Payroll, UserSession, Notification, dll.)
│   │   ├── seed/                  # AutoMigrate + demo data idempoten
│   │   └── service/               # Payroll calculator, HMAC badge token, pure-Go PDF generator
│   └── migrations/                # Skema SQL MySQL (000001 s.d. 000004)
├── frontend/                      # Next.js 16 App Router + TypeScript + Tailwind CSS + Recharts
└── mobile/                        # Aplikasi Flutter (Android, Web, Desktop)
```

---

## Cara Menjalankan di Lokal

### 1. Siapkan Database MySQL
Pastikan MySQL/MariaDB lokal berjalan di port `3306`, lalu buat database:

```sql
CREATE DATABASE IF NOT EXISTS hris_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

Jalankan file migrasi SQL secara berurutan di folder [backend/migrations](backend/migrations):
1. [000001_init_schema.up.sql](backend/migrations/000001_init_schema.up.sql) — skema inti karyawan, absensi, cuti, approval, dan payroll.
2. [000002_office_geofence.up.sql](backend/migrations/000002_office_geofence.up.sql) — lokasi kantor dan validasi radius geofencing.
3. [000003_ess_features.up.sql](backend/migrations/000003_ess_features.up.sql) — lembur, koreksi absensi, pengumuman, hari libur, serta biodata rekening/NPWP/BPJS.
4. [000004_ess_sync_features.up.sql](backend/migrations/000004_ess_sync_features.up.sql) — profil perusahaan, `user_sessions`, `notifications`, dan `device_tokens`.

*(Catatan: Saat menjalankan `go run ./cmd/api` atau `go run ./cmd/seed`, `seed.Run(db)` juga mengeksekusi GORM `AutoMigrate` untuk model tambahan serta memastikan data default & saldo `Cuti Penting` tersedia).*

### 2. Jalankan Backend (Golang)
Salin `backend/.env.example` menjadi `backend/.env` dan sesuaikan `DB_DSN` / `JWT_SECRET`:

```bash
cd backend
go run ./cmd/seed
go run ./cmd/api
```

* API server berjalan di `http://localhost:8080` (`GET /health`).
* Base URL API v1: `http://localhost:8080/api/v1`.
* Dokumentasi lengkap setiap endpoint tersedia di [docs/API.md](docs/API.md).

### 3. Jalankan Frontend Web (Next.js)
Salin `frontend/.env.example` menjadi `frontend/.env.local` (default `NEXT_PUBLIC_API_URL=http://localhost:8080/api/v1`):

```bash
cd frontend
npm install
npm run dev
```

Buka `http://localhost:3000` di browser.

### 4. Jalankan Aplikasi Mobile (Flutter)
```bash
cd mobile
flutter pub get
flutter run
```

* **Chrome (Web Preview):** `flutter run -d chrome` (URL default: `http://localhost:8080/api/v1`).
* **Android Emulator:** URL server default mengarah otomatis ke `http://10.0.2.2:8080/api/v1`. Jika meluncurkan emulator di Windows gagal karena `ANDROID_HOME`, pastikan `ANDROID_HOME` dan `ANDROID_SDK_ROOT` mengarah ke direktori Android SDK lengkap yang memiliki folder `emulator` dan `system-images`.
* **HP Fisik via WiFi LAN:** Ketuk pengaturan server pada layar login mobile dan isi IP LAN komputer Anda (contoh: `http://192.168.1.10:8080/api/v1`).

---

## Akun Demo (Password: `Hris12345!`)

| Role | Email | Keterangan |
| :--- | :--- | :--- |
| **HR Admin** | `hr@hris.local` | Akses penuh direktori, payroll, approval final, pengumuman, libur, & geofence |
| **Manager** | `manager@hris.local` | Dashboard, direktori tim, approval tingkat manager |
| **Employee** | `employee@hris.local` | Portal ESS pribadi (absensi, cuti, slip gaji, kartu akses, edit profil) |
| **Karyawan Lain** | `siti.rahma@hris.local`, `budi.santoso@hris.local`, `dewi.lestari@hris.local`, `rizky.pratama@hris.local`, `nadia.putri@hris.local` | Akun karyawan tambahan per departemen |

---

## Pengujian & Verifikasi Kualitas

```bash
# Backend Go: unit tests + build binary
cd backend
go test -count=1 ./...
go build -o bin/hris-api.exe ./cmd/api

# Frontend Web Next.js: ESLint + TypeScript typecheck
cd frontend
npm run lint
npx tsc --noEmit

# Mobile Flutter: static analysis + unit & widget tests
cd mobile
flutter analyze --no-pub
flutter test --no-pub
```

Lihat dokumentasi per modul:
* [docs/API.md](docs/API.md) — Daftar endpoint REST API v1 & otorisasi role
* [frontend/README.md](frontend/README.md) — Panduan portal web Next.js
* [mobile/README.md](mobile/README.md) — Panduan aplikasi mobile Flutter
