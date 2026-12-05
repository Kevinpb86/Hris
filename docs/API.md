# Dokumentasi REST API HRIS (`/api/v1`)

Base URL lokal: `http://localhost:8080/api/v1`  
Healthcheck: `GET /health`  
Static Uploaded Media: `GET /uploads/:filename`

## Format Response Standar

Seluruh response JSON mengikuti struktur envelope:

```json
{
  "success": true,
  "message": "keterangan singkat",
  "data": {}
}
```

Endpoint yang memerlukan autentikasi menggunakan header:

```http
Authorization: Bearer <jwt_token>
```

---

## 1. Publik & Autentikasi

| Method | Path | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Publik | Cek status HTTP server & koneksi MySQL. |
| `GET` | `/api/v1/public/company-profile` | Publik | Info perusahaan, tagline, radius geofence kantor aktif, jumlah departemen, dan `default_shift`. |
| `GET` | `/api/v1/public/verify-badge?token=...` | Publik | Verifikasi tanda tangan HMAC-SHA256 QR Kartu ID Digital karyawan. |
| `POST` | `/api/v1/auth/login` | Publik | Login email & password (opsional `device_name`); mengembalikan JWT, `user`, `employee` (preload `Manager`), & `default_shift`. |
| `GET` | `/api/v1/auth/me` | Auth | Profil user login saat ini, biodata karyawan, saldo cuti tahun berjalan, dan `default_shift`. |
| `PUT` | `/api/v1/auth/me` | Auth | Update profil mandiri (`full_name`, `email`, `phone`, `avatar_url`, `bank_name`, `bank_account_number`, `npwp`, `bpjs_kesehatan_no`, `bpjs_ketenagakerjaan_no`). |
| `POST` | `/api/v1/auth/change-password` | Auth | Ubah password akun (`current_password`, `new_password` minimal 8 karakter). |
| `POST` | `/api/v1/auth/logout` | Auth | Mencabut sesi perangkat aktif pada `user_sessions`. |
| `GET` | `/api/v1/auth/sessions` | Auth | Daftar sesi login aktif pengguna beserta penanda `is_current`. |
| `DELETE` | `/api/v1/auth/sessions/:id` | Auth | Cabut sesi login perangkat tertentu milik pengguna. |
| `POST` | `/api/v1/auth/logout-all` | Auth | Keluar dari seluruh perangkat lain kecuali sesi saat ini. |
| `GET` | `/api/v1/employees/me/id-card` | Auth | Payload Kartu ID Digital karyawan berikut token HMAC dan `verify_path` untuk QR Code. |
| `POST` | `/api/v1/uploads` | Auth | Upload gambar/berkas multipart (`file`) ke `./uploads` dan mengembalikan URL relatif. |

---

## 2. Absensi, Geofencing, Lembur & Koreksi

| Method | Path | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/attendances` | Auth | Riwayat absensi (karyawan otomatis terfilter ke data sendiri; mendukung `?employee_id=`, `?date=`, `?status=`). |
| `GET` | `/api/v1/attendances/office-location` | Auth | Titik koordinat kantor aktif & batas `radius_meters`. |
| `PUT` | `/api/v1/attendances/office-location` | `hr_admin` | Memperbarui koordinat, radius meter, dan status `enforce_geofence`. |
| `POST` | `/api/v1/attendances/clock-in` | Auth | Check-in GPS (+ validasi geofence & selfie opsional). |
| `POST` | `/api/v1/attendances/clock-out` | Auth | Check-out GPS (+ kalkulasi menit kerja & lembur). |
| `GET` | `/api/v1/overtimes` | Auth | Daftar pengajuan lembur (mendukung `?mine=true` atau `?employee_id=` untuk HR/Manager). |
| `POST` | `/api/v1/overtimes` | Auth | Ajukan lembur baru (`overtime_date`, `start_time`, `end_time`, `reason`). |
| `POST` | `/api/v1/overtimes/:id/cancel` | Auth | Batalkan pengajuan lembur milik sendiri yang masih pending. |
| `GET` | `/api/v1/attendance-corrections` | Auth | Daftar koreksi absensi (mendukung `?mine=true` atau `?employee_id=`). |
| `POST` | `/api/v1/attendance-corrections` | Auth | Ajukan koreksi jam masuk/pulang beserta alasan. |
| `POST` | `/api/v1/attendance-corrections/:id/cancel` | Auth | Batalkan pengajuan koreksi absensi yang masih pending (`pending_manager` / `pending_hr`). |

---

## 3. Cuti & Saldo Kuota

| Method | Path | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/leaves/types` | Auth | Daftar kategori cuti aktif (`ANNUAL`, `SICK`, `MARRIAGE`, `IMPORTANT`). |
| `GET` | `/api/v1/leaves/balances` | Auth | Saldo kuota cuti tahun berjalan (mendukung `?mine=true` atau `?employee_id=`). |
| `GET` | `/api/v1/leaves` | Auth | Daftar pengajuan cuti (mendukung `?mine=true` atau `?employee_id=`). |
| `POST` | `/api/v1/leaves` | Auth | Buat pengajuan cuti baru (membuat approval step Manager/HR otomatis). |
| `POST` | `/api/v1/leaves/:id/cancel` | Auth | Batalkan pengajuan cuti milik sendiri yang masih pending. |

---

## 4. Notifikasi, Pengumuman & Hari Libur

| Method | Path | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/notifications` | Auth | Feed notifikasi karyawan (`items` & `unread_count`) terkait approval, payroll, dan pengumuman. |
| `POST` | `/api/v1/notifications/:id/read` | Auth | Tandai satu notifikasi telah dibaca. |
| `POST` | `/api/v1/notifications/read-all` | Auth | Tandai seluruh notifikasi milik user telah dibaca. |
| `POST` | `/api/v1/devices/token` | Auth | Daftarkan device token push notification (`platform`: `android` / `ios` / `web`, `token`). |
| `GET` | `/api/v1/announcements` | Auth | Daftar pengumuman HR perusahaan. |
| `POST` | `/api/v1/announcements` | `hr_admin` | Publikasi pengumuman HR baru (memicu notifikasi ke seluruh user aktif). |
| `DELETE` | `/api/v1/announcements/:id` | `hr_admin` | Hapus pengumuman HR. |
| `GET` | `/api/v1/holidays` | Auth | Daftar hari libur nasional & cuti bersama untuk card kalender. |
| `POST` | `/api/v1/holidays` | `hr_admin` | Tambah jadwal hari libur baru (`holiday_date`, `name`, `is_national`). |
| `GET` | `/api/v1/directory` | Auth | Direktori rekan kerja non-sensitif (nama, NIK, divisi, jabatan, email, HP, status cuti hari ini). |

---

## 5. Slip Gaji, Direktori Karyawan & Approval (RBAC)

| Method | Path | Akses | Deskripsi |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/payroll/my` | Auth | Daftar slip gaji pribadi berstatus `approved` / `paid`. |
| `GET` | `/api/v1/payroll/my/:id/pdf` | Auth | Unduh berkas `application/pdf` slip gaji pribadi yang dihasilkan backend. |
| `GET` | `/api/v1/dashboard/summary` | `hr_admin`, `manager` | Statistik kehadiran & antrean approval untuk Dashboard web. |
| `GET` | `/api/v1/departments` | `hr_admin`, `manager` | Daftar departemen perusahaan. |
| `GET` | `/api/v1/positions` | `hr_admin`, `manager` | Daftar jabatan beserta rentang gaji. |
| `GET` | `/api/v1/employees` | `hr_admin`, `manager` | Direktori karyawan dengan filter `search`, `department_id`, & `status`. |
| `GET` | `/api/v1/employees/:id` | `hr_admin`, `manager` | Detail data seorang karyawan. |
| `POST` | `/api/v1/employees` | `hr_admin` | Tambah karyawan (+ akun login opsional, bank, NPWP, BPJS, & kuota cuti otomatis). |
| `PUT` | `/api/v1/employees/:id` | `hr_admin` | Perbarui data kepegawaian, gaji, rekening bank, NPWP, & nomor BPJS karyawan. |
| `GET` | `/api/v1/approvals` | `hr_admin`, `manager` | Antrean approval terpadu (cuti, lembur, koreksi absensi, payroll). |
| `POST` | `/api/v1/approvals/:id/decide` | `hr_admin`, `manager` | Setujui atau tolak approval beserta komentar keputusan. |
| `GET` | `/api/v1/payroll/periods` | `hr_admin`, `manager` | Daftar periode payroll beserta total gross & net. |
| `GET` | `/api/v1/payroll/periods/:id/payrolls` | `hr_admin`, `manager` | Rincian payroll seluruh karyawan pada periode tertentu. |
| `POST` | `/api/v1/payroll/periods/generate` | `hr_admin` | Hitung & generate payroll otomatis untuk satu periode. |
| `PATCH` | `/api/v1/payroll/periods/:id/status` | `hr_admin` | Ubah status periode payroll (`approved` atau `paid`). |
