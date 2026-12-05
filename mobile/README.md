# HRIS Mobile (`mobile/`)

Aplikasi **Employee Self-Service (ESS)** berbasis **Flutter** untuk Android, Web Preview, dan Desktop.

## Struktur Layar Utama (`lib/screens/`)

* `company_profile_screen.dart` — Halaman selamat datang dengan data dinamis dari `GET /api/v1/public/company-profile`.
* `login_screen.dart` — Autentikasi JWT berikut pengaturan endpoint server API (`SharedPreferences`).
* `home_shell.dart` — Navigasi dinamis 5 tab (*Employee*: **Tim/Direktori**; *Manager/HR*: **Approval**), top navbar *Floating Glass Pill*, badge notifikasi HRIS, dan logout sesi server.
* `attendance_tab.dart` — Absensi GPS + anti-Fake GPS (`isMocked`) + antrean offline (`offline_attendance_queue.dart`), selfie kamera/galeri (maks. 24 jam) + thumbnail preview, progres shift dinamis, lembur, dan koreksi absensi.
* `approval_tab.dart` — Tab khusus `manager` & `hr_admin` untuk menyetujui/menolak pengajuan Cuti, Lembur, dan Koreksi Absen beserta riwayat keputusan.
* `directory_tab.dart` — Tab **Tim / Direktori** khusus karyawan untuk mencari rekan kerja per departemen, melihat atasan langsung, info *Sedang Cuti Hari Ini*, dan salin kontak.
* `leave_tab.dart` — Grid 2×2 saldo 4 kuota cuti (**Cuti Tahunan**, **Cuti Sakit**, **Cuti Menikah**, **Cuti Penting**), pengajuan cuti + lampiran, riwayat pengajuan, dan card **Hari Libur Nasional** dengan link **Buka Kalender**.
* `payslip_tab.dart` — Kartu take home pay, toggle privasi nominal, filter periode, rincian komponen, dan unduh **PDF Slip Gaji** dari backend (`pdf_saver*.dart`).
* `profile_tab.dart` — Hero ID Card, **Ganti Password Akun**, toggle **Mode Gelap (Dark Mode)**, daftar **Sesi Login Aktif**, feed **Notifikasi HRIS**, serta akses menuju **Edit Profil Karyawan**, **Kartu ID Digital**, dan **Kalender Hari Libur**.
* `edit_profile_screen.dart` — Halaman penuh **Edit Profil Karyawan** dengan kartu foto hero, 3 tab (*Data Diri*, *Payroll & Pajak*, *Password*), preset bank cepat, indikator kekuatan password, dan pembaruan profil + password terpadu.
* `digital_id_card_screen.dart` — Layar **Kartu Akses Karyawan Full-Screen** bergaya Access Pass dengan animasi flip 3D dan **QR Code verifikasi HMAC-SHA256** (`qr_flutter`).
* `holiday_calendar_sheet.dart` — Sheet kalender bulanan interaktif 7-kolom untuk hari libur nasional & cuti bersama beserta tombol salin link Google Calendar.

## Konfigurasi Server Default (`lib/config/api_config.dart`)

* **Android Emulator:** `http://10.0.2.2:8080/api/v1`
* **Flutter Web (Chrome/Edge):** `http://localhost:8080/api/v1`
* **Desktop (Windows/macOS/Linux):** `http://127.0.0.1:8080/api/v1`
* **Perangkat Fisik:** Atur lewat menu **Pengaturan Endpoint Server** di halaman Login.

## Menjalankan & Pengujian

```bash
flutter pub get
flutter run                     # atau: flutter run -d chrome
flutter analyze --no-pub
flutter test --no-pub
```

Lihat juga dokumentasi utama di [../README.md](../README.md) dan daftar endpoint di [../docs/API.md](../docs/API.md).
