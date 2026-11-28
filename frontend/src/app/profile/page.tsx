'use client';

import React, { useState } from 'react';
import { KeyRound, Phone, ShieldCheck, UserCircle2 } from 'lucide-react';
import { authApi, formatDateID } from '@/lib/api';
import { useAuth } from '@/components/AuthProvider';

export default function ProfilePage() {
  const { user, employee, refreshMe } = useAuth();
  const [phone, setPhone] = useState(employee?.phone || '');
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [feedback, setFeedback] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const handleSavePhone = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    setError(null);
    try {
      await authApi.updateProfile(phone);
      await refreshMe();
      setFeedback('Nomor telepon berhasil diperbarui.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memperbarui profil');
    }
  };

  const handleChangePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    setError(null);
    try {
      await authApi.changePassword(currentPassword, newPassword);
      setCurrentPassword('');
      setNewPassword('');
      setFeedback('Password berhasil diperbarui.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mengubah password');
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
          <UserCircle2 className="w-5 h-5 text-indigo-600" />
          Profil Karyawan & Keamanan Akun
        </h1>
        <p className="text-sm text-slate-500">
          Lihat data kepegawaian, BPJS, NPWP, rekening payroll, dan ubah password mandiri.
        </p>
      </div>

      {feedback && (
        <div className="rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 px-4 py-3 text-sm">
          {feedback}
        </div>
      )}
      {error && (
        <div className="rounded-xl bg-rose-50 border border-rose-200 text-rose-800 px-4 py-3 text-sm">
          {error}
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div className="lg:col-span-2 bg-white rounded-2xl border border-slate-200 p-6 shadow-xs space-y-5">
          <div className="flex items-center gap-4 border-b border-slate-100 pb-4">
            <div className="w-14 h-14 rounded-2xl bg-indigo-600 text-white font-bold text-xl flex items-center justify-center">
              {(employee?.full_name || user?.email || 'HR').slice(0, 2).toUpperCase()}
            </div>
            <div>
              <h2 className="text-lg font-bold text-slate-900">
                {employee?.full_name || user?.email}
              </h2>
              <p className="text-sm text-slate-500">
                {employee?.employee_code || '-'} · {employee?.position?.title || user?.role}
              </p>
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
            <div>
              <p className="text-xs text-slate-400">Email Perusahaan</p>
              <p className="font-semibold text-slate-800">{employee?.email || user?.email}</p>
            </div>
            <div>
              <p className="text-xs text-slate-400">Departemen</p>
              <p className="font-semibold text-slate-800">
                {employee?.department?.name || '-'}
              </p>
            </div>
            <div>
              <p className="text-xs text-slate-400">Atasan Langsung</p>
              <p className="font-semibold text-slate-800">
                {employee?.manager?.full_name || '-'}
              </p>
            </div>
            <div>
              <p className="text-xs text-slate-400">Tanggal Bergabung & Status</p>
              <p className="font-semibold text-slate-800 capitalize">
                {formatDateID(employee?.join_date)} · {employee?.employment_status || '-'}
              </p>
            </div>
            <div>
              <p className="text-xs text-slate-400">Rekening Payroll</p>
              <p className="font-semibold text-slate-800">
                {employee?.bank_name
                  ? `${employee.bank_name} · ${employee.bank_account_number}`
                  : '-'}
              </p>
            </div>
            <div>
              <p className="text-xs text-slate-400">NPWP</p>
              <p className="font-semibold text-slate-800 font-mono text-xs mt-0.5">
                {employee?.npwp || '-'}
              </p>
            </div>
            <div>
              <p className="text-xs text-slate-400">BPJS Kesehatan</p>
              <p className="font-semibold text-slate-800 font-mono text-xs mt-0.5">
                {employee?.bpjs_kesehatan_no || '-'}
              </p>
            </div>
            <div>
              <p className="text-xs text-slate-400">BPJS Ketenagakerjaan</p>
              <p className="font-semibold text-slate-800 font-mono text-xs mt-0.5">
                {employee?.bpjs_ketenagakerjaan_no || '-'}
              </p>
            </div>
          </div>
        </div>

        <div className="space-y-4">
          <form
            onSubmit={handleSavePhone}
            className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-3"
          >
            <h3 className="font-bold text-slate-900 flex items-center gap-2 text-sm">
              <Phone className="w-4 h-4 text-indigo-600" />
              Perbarui Nomor HP
            </h3>
            <input
              type="text"
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              placeholder="0812-xxxx-xxxx"
              className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
            />
            <button
              type="submit"
              className="w-full bg-slate-900 hover:bg-slate-800 text-white text-xs font-semibold py-2.5 rounded-xl cursor-pointer"
            >
              Simpan Nomor HP
            </button>
          </form>

          <form
            onSubmit={handleChangePassword}
            className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-3"
          >
            <h3 className="font-bold text-slate-900 flex items-center gap-2 text-sm">
              <KeyRound className="w-4 h-4 text-indigo-600" />
              Ganti Password
            </h3>
            <input
              type="password"
              required
              placeholder="Password saat ini"
              value={currentPassword}
              onChange={(e) => setCurrentPassword(e.target.value)}
              className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
            />
            <input
              type="password"
              required
              minLength={8}
              placeholder="Password baru (min. 8 karakter)"
              value={newPassword}
              onChange={(e) => setNewPassword(e.target.value)}
              className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
            />
            <button
              type="submit"
              className="w-full inline-flex items-center justify-center gap-1.5 bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-semibold py-2.5 rounded-xl cursor-pointer"
            >
              <ShieldCheck className="w-4 h-4" />
              Ubah Password
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
