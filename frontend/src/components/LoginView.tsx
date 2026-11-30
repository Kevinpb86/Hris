'use client';

import React, { useState } from 'react';
import Image from 'next/image';
import {
  ArrowRight,
  Building2,
  CalendarCheck2,
  CheckCircle2,
  Eye,
  EyeOff,
  FileSpreadsheet,
  Lock,
  Mail,
  MapPin,
  ShieldCheck,
  Sparkles,
  Users,
} from 'lucide-react';
import { useAuth } from '@/components/AuthProvider';

const DEMO_ACCOUNTS = [
  {
    label: 'HR Admin',
    email: 'hr@hris.local',
    badge: 'Full Access',
    desc: 'Kelola karyawan, geofence, payroll & final approval',
  },
  {
    label: 'Manager',
    email: 'manager@hris.local',
    badge: 'Tim & Approval',
    desc: 'Monitoring absensi tim & persetujuan cuti/lembur',
  },
  {
    label: 'Employee',
    email: 'employee@hris.local',
    badge: 'Self-Service',
    desc: 'Absensi GPS + selfie, lembur, cuti & slip gaji pribadi',
  },
];

const PLATFORM_FEATURES = [
  {
    icon: MapPin,
    title: 'Absensi GPS & Selfie',
    desc: 'Validasi koordinat geofencing radius kantor real-time dengan bukti selfie dan deteksi lembur.',
  },
  {
    icon: CalendarCheck2,
    title: 'Cuti, Lembur & Koreksi',
    desc: 'Pengajuan cuti dengan lampiran surat dokter, pembatalan mandiri, dan koreksi jam kerja.',
  },
  {
    icon: CheckCircle2,
    title: 'Approval Berjenjang',
    desc: 'Alur persetujuan terstruktur Manager → HR Admin lengkap dengan catatan keputusan.',
  },
  {
    icon: FileSpreadsheet,
    title: 'Payroll & Slip Gaji',
    desc: 'Kalkulasi gaji pokok, tunjangan, lembur, BPJS, estimasi PPh 21, dan slip pribadi siap cetak.',
  },
];

export function LoginView() {
  const { login } = useAuth();
  const [email, setEmail] = useState('hr@hris.local');
  const [password, setPassword] = useState('Hris12345!');
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await login(email, password);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Login gagal');
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900 relative overflow-hidden">
      {/* Subtle Ambient Background Gradients */}
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[560px] bg-gradient-to-br from-indigo-50 via-sky-50/70 to-slate-50" />
      <div className="pointer-events-none absolute -top-24 -left-24 w-96 h-96 rounded-full bg-indigo-200/30 blur-3xl" />
      <div className="pointer-events-none absolute top-20 right-0 w-96 h-96 rounded-full bg-sky-200/30 blur-3xl" />

      {/* Top Navigation */}
      <header className="relative z-10 border-b border-slate-200/70 bg-white/75 backdrop-blur-md">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="relative w-10 h-10 rounded-xl overflow-hidden border border-slate-200 shadow-sm shrink-0 bg-white">
              <Image
                src="/images/company-logo.jpg"
                alt="Logo PT Nusantara Digital Teknologi"
                fill
                sizes="40px"
                className="object-cover"
              />
            </div>
            <div>
              <span className="font-extrabold text-slate-900 tracking-tight block leading-none">
                HRIS Portal
              </span>
              <span className="text-[11px] font-medium text-slate-500">
                PT Nusantara Digital · People Operations
              </span>
            </div>
          </div>

          <div className="hidden md:flex items-center gap-6 text-xs font-semibold text-slate-600">
            <a href="#profil-perusahaan" className="hover:text-indigo-600 transition">
              Profil Perusahaan
            </a>
            <a href="#fitur-unggulan" className="hover:text-indigo-600 transition">
              Fitur Sistem
            </a>
            <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-emerald-50 text-emerald-700 border border-emerald-200/70">
              <span className="w-2 h-2 rounded-full bg-emerald-500 animate-pulse" />
              Go API + MySQL Aktif
            </span>
          </div>
        </div>
      </header>

      {/* Main Landing Hero + Portal Login */}
      <main className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-10 lg:py-14 space-y-14">
        <div className="grid lg:grid-cols-12 gap-8 lg:gap-10 items-start">
          {/* Left Side: Hero Copy + Company Profile Photo Card */}
          <div className="lg:col-span-7 space-y-6">
            <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-white border border-indigo-100 shadow-xs text-xs font-semibold text-indigo-700">
              <Sparkles className="w-3.5 h-3.5 text-indigo-600" />
              <span>Human Resource Information System · Web & Mobile</span>
            </div>

            <div className="space-y-3">
              <h1 className="text-3xl sm:text-4xl lg:text-[42px] font-extrabold tracking-tight text-slate-900 leading-[1.15]">
                Kelola Karyawan, Absensi GPS & Payroll dalam{' '}
                <span className="bg-gradient-to-r from-indigo-600 to-blue-600 bg-clip-text text-transparent">
                  Satu Platform Modern
                </span>
              </h1>
              <p className="text-slate-600 text-sm sm:text-base leading-relaxed max-w-2xl">
                Sistem informasi SDM terintegrasi untuk operasional HR, persetujuan Manager, serta layanan mandiri karyawan (*Employee Self-Service*) berbasis Next.js, Flutter, Golang, dan MySQL.
              </p>
            </div>

            {/* Company Profile Photo Showcase */}
            <div
              id="profil-perusahaan"
              className="relative rounded-3xl overflow-hidden bg-slate-900 shadow-xl border border-slate-200/80 group"
            >
              <div className="relative h-64 sm:h-80 w-full">
                <Image
                  src="/images/company-office.jpg"
                  alt="Foto Profil Kantor Pusat Perusahaan HRIS"
                  fill
                  priority
                  sizes="(max-width: 1024px) 100vw, 60vw"
                  className="object-cover group-hover:scale-[1.02] transition-transform duration-500"
                />
                <div className="absolute inset-0 bg-gradient-to-t from-slate-950/90 via-slate-950/35 to-transparent" />
              </div>

              <div className="absolute inset-x-0 bottom-0 p-5 sm:p-6 text-white">
                <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-4">
                  <div className="flex items-center gap-3.5">
                    <div className="relative w-14 h-14 rounded-2xl overflow-hidden border-2 border-white/90 shadow-lg shrink-0 bg-white">
                      <Image
                        src="/images/company-logo.jpg"
                        alt="Avatar Profil Perusahaan"
                        fill
                        sizes="56px"
                        className="object-cover"
                      />
                    </div>
                    <div>
                      <div className="inline-flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-sky-300">
                        <Building2 className="w-3.5 h-3.5" />
                        <span>Profil Perusahaan</span>
                      </div>
                      <h2 className="text-lg sm:text-xl font-bold leading-snug">
                        PT Nusantara Digital Teknologi
                      </h2>
                      <p className="text-xs text-slate-200 flex items-center gap-1 mt-0.5">
                        <MapPin className="w-3.5 h-3.5 text-sky-300 shrink-0" />
                        <span>Jl. Jend. Sudirman Kav. 52-53, Jakarta Selatan · Radius 200m</span>
                      </p>
                    </div>
                  </div>

                  <div className="flex items-center gap-2 shrink-0">
                    <div className="bg-white/15 backdrop-blur-md border border-white/20 rounded-xl px-3 py-1.5 text-center">
                      <p className="text-sm font-bold leading-none">5</p>
                      <p className="text-[10px] text-slate-200 mt-0.5">Divisi</p>
                    </div>
                    <div className="bg-white/15 backdrop-blur-md border border-white/20 rounded-xl px-3 py-1.5 text-center">
                      <p className="text-sm font-bold leading-none">GPS</p>
                      <p className="text-[10px] text-slate-200 mt-0.5">Geofence</p>
                    </div>
                    <div className="bg-white/15 backdrop-blur-md border border-white/20 rounded-xl px-3 py-1.5 text-center">
                      <p className="text-sm font-bold leading-none">2-Step</p>
                      <p className="text-[10px] text-slate-200 mt-0.5">Approval</p>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>

          {/* Right Side: Elevated Portal Login Card */}
          <div className="lg:col-span-5">
            <div className="bg-white rounded-3xl shadow-xl shadow-slate-900/5 border border-slate-200/90 p-6 sm:p-8 space-y-6">
              <div>
                <div className="inline-flex items-center gap-1.5 text-xs font-semibold text-indigo-700 bg-indigo-50 px-3 py-1 rounded-full mb-3">
                  <ShieldCheck className="w-3.5 h-3.5" />
                  <span>Akses Portal Terenkripsi JWT</span>
                </div>
                <h2 className="text-2xl font-extrabold text-slate-900 tracking-tight">
                  Masuk ke Workspace
                </h2>
                <p className="text-sm text-slate-500 mt-1">
                  Masuk dengan email perusahaan atau pilih role demo di bawah.
                </p>
              </div>

              {error && (
                <div className="rounded-xl bg-rose-50 border border-rose-200 text-rose-700 px-4 py-3 text-sm">
                  {error}
                </div>
              )}

              <form onSubmit={handleSubmit} className="space-y-4">
                <div>
                  <label className="block text-xs font-semibold text-slate-700 mb-1.5">
                    Email Perusahaan
                  </label>
                  <div className="relative">
                    <Mail className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
                    <input
                      type="email"
                      required
                      value={email}
                      onChange={(e) => setEmail(e.target.value)}
                      className="w-full pl-10 pr-4 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-sm focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 transition"
                      placeholder="nama@hris.local"
                    />
                  </div>
                </div>

                <div>
                  <label className="block text-xs font-semibold text-slate-700 mb-1.5">
                    Password
                  </label>
                  <div className="relative">
                    <Lock className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
                    <input
                      type={showPassword ? 'text' : 'password'}
                      required
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      className="w-full pl-10 pr-10 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-slate-900 text-sm focus:bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 transition"
                      placeholder="••••••••"
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword((v) => !v)}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600 cursor-pointer"
                    >
                      {showPassword ? (
                        <EyeOff className="w-4 h-4" />
                      ) : (
                        <Eye className="w-4 h-4" />
                      )}
                    </button>
                  </div>
                </div>

                <button
                  type="submit"
                  disabled={submitting}
                  className="w-full inline-flex items-center justify-center gap-2 bg-gradient-to-r from-indigo-600 to-blue-600 hover:from-indigo-700 hover:to-blue-700 disabled:opacity-60 text-white font-semibold py-3 rounded-xl transition shadow-md shadow-indigo-600/20 cursor-pointer"
                >
                  <span>{submitting ? 'Memverifikasi...' : 'Masuk Sekarang'}</span>
                  {!submitting && <ArrowRight className="w-4 h-4" />}
                </button>
              </form>

              <div className="pt-4 border-t border-slate-100 space-y-2.5">
                <div className="flex items-center justify-between text-xs">
                  <span className="font-semibold text-slate-600 flex items-center gap-1.5">
                    <Users className="w-3.5 h-3.5 text-indigo-600" />
                    Akun Demo (Quick Fill)
                  </span>
                  <span className="font-mono text-[11px] text-slate-400">
                    Pass: Hris12345!
                  </span>
                </div>

                <div className="grid gap-2">
                  {DEMO_ACCOUNTS.map((acc) => {
                    const selected = email === acc.email;
                    return (
                      <button
                        key={acc.email}
                        type="button"
                        onClick={() => {
                          setEmail(acc.email);
                          setPassword('Hris12345!');
                        }}
                        className={`w-full text-left rounded-xl p-3 border transition cursor-pointer ${
                          selected
                            ? 'bg-indigo-50/70 border-indigo-300'
                            : 'bg-slate-50/70 hover:bg-slate-100/80 border-slate-200/80'
                        }`}
                      >
                        <div className="flex items-center justify-between gap-2">
                          <div className="flex items-center gap-2">
                            <span className="text-xs font-bold text-slate-900">
                              {acc.label}
                            </span>
                            <span className="text-[10px] font-semibold px-2 py-0.5 rounded-full bg-white border border-slate-200 text-indigo-700">
                              {acc.badge}
                            </span>
                          </div>
                          <span className="text-[11px] font-mono text-slate-500">
                            {acc.email}
                          </span>
                        </div>
                        <p className="text-[11px] text-slate-500 mt-1">{acc.desc}</p>
                      </button>
                    );
                  })}
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* Bottom Feature Grid */}
        <section id="fitur-unggulan" className="space-y-5">
          <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-2">
            <div>
              <p className="text-xs font-bold uppercase tracking-wider text-indigo-600">
                Modul Terintegrasi
              </p>
              <h2 className="text-xl font-extrabold text-slate-900">
                Dirancang untuk Operasional HR & Karyawan Modern
              </h2>
            </div>
            <p className="text-xs text-slate-500">
              Terhubung sinkron antara Web Next.js & Mobile Flutter
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            {PLATFORM_FEATURES.map((feat) => {
              const Icon = feat.icon;
              return (
                <div
                  key={feat.title}
                  className="bg-white rounded-2xl border border-slate-200/80 p-5 shadow-xs hover:shadow-md transition"
                >
                  <div className="w-10 h-10 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center mb-3.5">
                    <Icon className="w-5 h-5" />
                  </div>
                  <h3 className="font-bold text-slate-900 text-sm">{feat.title}</h3>
                  <p className="text-xs text-slate-500 mt-1.5 leading-relaxed">
                    {feat.desc}
                  </p>
                </div>
              );
            })}
          </div>
        </section>
      </main>
    </div>
  );
}
