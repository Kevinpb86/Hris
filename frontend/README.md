# HRIS Web Portal (`frontend/`)

Portal web HRIS dibangun dengan **Next.js 16 (App Router)**, **React 19**, **TypeScript**, **Tailwind CSS**, dan **Recharts**.

## Environment Variable

Salin `.env.example` menjadi `.env.local`:

```env
NEXT_PUBLIC_API_URL=http://localhost:8080/api/v1
```

## Halaman & Fitur

| Route | Menu | Akses | Fitur |
| :--- | :--- | :--- | :--- |
| `/` | Dashboard | `hr_admin`, `manager` | Ringkasan absensi harian, grafik departemen, dan persetujuan cepat. |
| `/employees` | Karyawan | `hr_admin`, `manager` | Direktori karyawan, tambah & edit data bank, NPWP, BPJS (`hr_admin`). |
| `/attendance` | Absensi | Semua | Check-in/out GPS + selfie, pengaturan geofence, pengajuan lembur & koreksi + batalkan pending. |
| `/leaves` | Pengajuan Cuti | Semua | 4 kuota saldo cuti (`Tahunan`, `Sakit`, `Menikah`, `Penting`), ajukan cuti + lampiran, batalkan pending. |
| `/my-payslips` | Slip Gaji Saya | Semua | Rincian gaji bersih, cetak PDF, dan tombol **Unduh PDF** dari backend. |
| `/announcements` | Info & Hari Libur | Semua | Pengumuman HR serta card **Kalender Hari Libur** interaktif, link Google Calendar, dan unduh `.ics`. |
| `/profile` | Profil Saya | Semua | Upload/hapus foto, **Edit Profil** (nama, email login, HP, bank, NPWP, BPJS), & ganti password. |
| `/approvals` | Approval | `hr_admin`, `manager` | Persetujuan berjenjang cuti, lembur, & koreksi absensi. |
| `/payroll` | Payroll | `hr_admin`, `manager` | Generate periode penggajian dan update status `approved` / `paid`. |

## Perintah Pengembangan & Pemeriksaan

```bash
npm install
npm run dev          # http://localhost:3000
npm run lint         # ESLint check
npx tsc --noEmit     # TypeScript typecheck
npm run build        # Build produksi Next.js
```

Lihat juga dokumentasi utama di [../README.md](../README.md) dan daftar API di [../docs/API.md](../docs/API.md).
