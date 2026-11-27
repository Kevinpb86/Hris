# HRIS — Human Resource Information System

Sistem informasi SDM (*Human Resource Information System*) berbasis web untuk pengelolaan **Karyawan**, **Absensi**, **Pengajuan Cuti**, **Approval Berjenjang**, dan **Payroll** menggunakan **Golang (Gin + GORM)**, **Next.js (App Router + TypeScript + Tailwind CSS + Recharts)**, dan **MySQL**.

## Arsitektur Proyek

```text
Hris/
├── backend/          # REST API Golang (Gin, GORM, JWT, RBAC, MySQL)
│   ├── cmd/api/      # Entrypoint HTTP server (:8080)
│   ├── cmd/seed/     # Seeder data demo awal ke MySQL
│   ├── internal/
│   │   ├── config/
│   │   ├── database/
│   │   ├── handler/
│   │   ├── middleware/
│   │   ├── model/
│   │   ├── seed/
│   │   └── service/
│   └── migrations/   # Skema SQL MySQL/MariaDB (InnoDB, DECIMAL(15,2))
└── frontend/         # Next.js App Router + Tailwind CSS + Recharts
```

## Cara Menjalankan di Lokal

### 1. Siapkan Database MySQL
Pastikan MySQL/MariaDB lokal berjalan di port `3306`, lalu buat database dan jalankan migrasi skema:

```sql
CREATE DATABASE IF NOT EXISTS hris_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

Import file [000001_init_schema.up.sql](backend/migrations/000001_init_schema.up.sql) ke database `hris_db`.

### 2. Jalankan Backend (Golang)
Salin `backend/.env.example` menjadi `backend/.env`, sesuaikan `DB_DSN`, lalu jalankan:

```bash
cd backend
go run ./cmd/seed
go run ./cmd/api
```

API server akan aktif di `http://localhost:8080` (`GET /health`).

### 3. Jalankan Frontend (Next.js)
```bash
cd frontend
npm install
npm run dev
```

Buka `http://localhost:3000` di browser.

## Akun Demo (Password: `Hris12345!`)
- **HR Admin:** `hr@hris.local`
- **Manager:** `manager@hris.local`
- **Employee:** `employee@hris.local`
