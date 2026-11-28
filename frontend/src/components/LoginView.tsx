'use client';

import React, { useState } from 'react';
import { Building2, Lock, Mail, ShieldCheck } from 'lucide-react';
import { useAuth } from '@/components/AuthProvider';

const DEMO_ACCOUNTS = [
  {
    label: 'HR Admin',
    email: 'hr@hris.local',
    desc: 'Akses penuh: karyawan, generate payroll & final approval',
  },
  {
    label: 'Manager',
    email: 'manager@hris.local',
    desc: 'Approval tim, monitoring absensi & cuti',
  },
  {
    label: 'Employee',
    email: 'employee@hris.local',
    desc: 'Absensi GPS + selfie, lembur, cuti, slip gaji pribadi & profil',
  },
];

export function LoginView() {
  const { login } = useAuth();
  const [email, setEmail] = useState('hr@hris.local');
  const [password, setPassword] = useState('Hris12345!');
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
    <div className="min-h-screen bg-gradient-to-br from-slate-50 via-indigo-50/40 to-blue-50 flex items-center justify-center p-4">
      <div className="w-full max-w-4xl grid md:grid-cols-5 bg-white rounded-2xl shadow-xl border border-slate-200/80 overflow-hidden">
        <div className="md:col-span-2 bg-indigo-600 text-white p-8 flex flex-col justify-between">
          <div>
            <div className="inline-flex items-center gap-2.5 bg-white/15 px-3 py-1.5 rounded-lg text-sm font-semibold mb-6">
              <Building2 className="w-4 h-4" />
              <span>HRIS Portal</span>
            </div>
            <h1 className="text-2xl font-bold leading-snug mb-3">
              Human Resource Information System
            </h1>
            <p className="text-indigo-100 text-sm leading-relaxed">
              Kelola data karyawan, absensi harian, pengajuan cuti, approval berjenjang, dan payroll dalam satu platform terpadu.
            </p>
          </div>

          <div className="mt-8 space-y-2.5">
            <p className="text-xs uppercase tracking-wider text-indigo-200 font-semibold">
              Akun Demo (Password: Hris12345!)
            </p>
            {DEMO_ACCOUNTS.map((acc) => (
              <button
                key={acc.email}
                type="button"
                onClick={() => {
                  setEmail(acc.email);
                  setPassword('Hris12345!');
                }}
                className="w-full text-left bg-white/10 hover:bg-white/20 transition rounded-xl p-3 border border-white/15"
              >
                <div className="flex items-center justify-between">
                  <span className="text-sm font-semibold">{acc.label}</span>
                  <span className="text-xs text-indigo-200">{acc.email}</span>
                </div>
                <p className="text-xs text-indigo-100/90 mt-1">{acc.desc}</p>
              </button>
            ))}
          </div>
        </div>

        <div className="md:col-span-3 p-8 md:p-10 flex flex-col justify-center">
          <div className="mb-6">
            <div className="inline-flex items-center gap-1.5 text-xs font-medium text-indigo-600 bg-indigo-50 px-2.5 py-1 rounded-full mb-3">
              <ShieldCheck className="w-3.5 h-3.5" />
              <span>Golang API + Next.js + MySQL</span>
            </div>
            <h2 className="text-2xl font-bold text-slate-900">Masuk ke Dashboard</h2>
            <p className="text-sm text-slate-500 mt-1">
              Gunakan akun perusahaan atau pilih akun demo di samping.
            </p>
          </div>

          {error && (
            <div className="mb-4 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 px-4 py-3 text-sm">
              {error}
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            <div>
              <label className="block text-sm font-medium text-slate-700 mb-1.5">
                Email Perusahaan
              </label>
              <div className="relative">
                <Mail className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
                <input
                  type="email"
                  required
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-300 text-slate-900 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500"
                  placeholder="nama@hris.local"
                />
              </div>
            </div>

            <div>
              <label className="block text-sm font-medium text-slate-700 mb-1.5">
                Password
              </label>
              <div className="relative">
                <Lock className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
                <input
                  type="password"
                  required
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-300 text-slate-900 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500"
                  placeholder="••••••••"
                />
              </div>
            </div>

            <button
              type="submit"
              disabled={submitting}
              className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition shadow-sm cursor-pointer"
            >
              {submitting ? 'Memproses...' : 'Masuk Sekarang'}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
