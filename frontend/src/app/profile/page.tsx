'use client';

import React, { useRef, useState } from 'react';
import {
  Camera,
  KeyRound,
  Pencil,
  Save,
  ShieldCheck,
  Trash2,
  UserCircle2,
  X,
} from 'lucide-react';
import { authApi, formatDateID, resolveAssetUrl, uploadApi } from '@/lib/api';
import { useAuth } from '@/components/AuthProvider';
import type { Employee, User } from '@/types/hris';

export default function ProfilePage() {
  const { user, employee, refreshMe } = useAuth();
  const profileKey = `${employee?.id ?? 0}-${employee?.email ?? user?.email ?? ''}-${employee?.avatar_url ?? ''}-${employee?.updated_at ?? ''}`;

  return (
    <ProfileContent
      key={profileKey}
      user={user}
      employee={employee}
      refreshMe={refreshMe}
    />
  );
}

function ProfileContent({
  user,
  employee,
  refreshMe,
}: {
  user: User | null;
  employee: Employee | null;
  refreshMe: () => Promise<void>;
}) {
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [editingProfile, setEditingProfile] = useState(false);
  const [avatarFailed, setAvatarFailed] = useState(false);

  const [fullName, setFullName] = useState(employee?.full_name || '');
  const [email, setEmail] = useState(employee?.email || user?.email || '');
  const [phone, setPhone] = useState(employee?.phone || '');
  const [bankName, setBankName] = useState(employee?.bank_name || '');
  const [bankAccountNumber, setBankAccountNumber] = useState(
    employee?.bank_account_number || ''
  );
  const [npwp, setNpwp] = useState(employee?.npwp || '');
  const [bpjsKesehatan, setBpjsKesehatan] = useState(
    employee?.bpjs_kesehatan_no || ''
  );
  const [bpjsKetenagakerjaan, setBpjsKetenagakerjaan] = useState(
    employee?.bpjs_ketenagakerjaan_no || ''
  );

  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');

  const [savingProfile, setSavingProfile] = useState(false);
  const [uploadingPhoto, setUploadingPhoto] = useState(false);
  const [savingPassword, setSavingPassword] = useState(false);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const resolvedAvatar = resolveAssetUrl(employee?.avatar_url);
  const showPhoto = Boolean(resolvedAvatar && !avatarFailed);
  const initials = (employee?.full_name || user?.email || 'HR')
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase() || '')
    .join('') || 'HR';

  const resetFormFromEmployee = () => {
    setFullName(employee?.full_name || '');
    setEmail(employee?.email || user?.email || '');
    setPhone(employee?.phone || '');
    setBankName(employee?.bank_name || '');
    setBankAccountNumber(employee?.bank_account_number || '');
    setNpwp(employee?.npwp || '');
    setBpjsKesehatan(employee?.bpjs_kesehatan_no || '');
    setBpjsKetenagakerjaan(employee?.bpjs_ketenagakerjaan_no || '');
  };

  const handlePhotoSelected = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;

    setUploadingPhoto(true);
    setFeedback(null);
    setError(null);
    try {
      const uploaded = await uploadApi.uploadFile(file);
      await authApi.updateProfile({ avatar_url: uploaded.url });
      setAvatarFailed(false);
      await refreshMe();
      setFeedback('Foto profil berhasil diperbarui.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mengunggah foto profil');
    } finally {
      setUploadingPhoto(false);
    }
  };

  const handleRemovePhoto = async () => {
    setUploadingPhoto(true);
    setFeedback(null);
    setError(null);
    try {
      await authApi.updateProfile({ avatar_url: '' });
      setAvatarFailed(false);
      await refreshMe();
      setFeedback('Foto profil dihapus.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal menghapus foto profil');
    } finally {
      setUploadingPhoto(false);
    }
  };

  const handleSaveProfile = async (e: React.FormEvent) => {
    e.preventDefault();
    setSavingProfile(true);
    setFeedback(null);
    setError(null);
    try {
      await authApi.updateProfile({
        full_name: fullName.trim(),
        email: email.trim(),
        phone: phone.trim(),
        bank_name: bankName.trim(),
        bank_account_number: bankAccountNumber.trim(),
        npwp: npwp.trim(),
        bpjs_kesehatan_no: bpjsKesehatan.trim(),
        bpjs_ketenagakerjaan_no: bpjsKetenagakerjaan.trim(),
      });
      await refreshMe();
      setEditingProfile(false);
      setFeedback('Data profil dan biodata pribadi berhasil diperbarui.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memperbarui profil');
    } finally {
      setSavingProfile(false);
    }
  };

  const handleChangePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    setError(null);
    if (newPassword !== confirmPassword) {
      setError('Konfirmasi password baru tidak sama.');
      return;
    }
    setSavingPassword(true);
    try {
      await authApi.changePassword(currentPassword, newPassword);
      setCurrentPassword('');
      setNewPassword('');
      setConfirmPassword('');
      setFeedback('Password berhasil diperbarui.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mengubah password');
    } finally {
      setSavingPassword(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div>
          <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
            <UserCircle2 className="w-5 h-5 text-indigo-600" />
            Profil Karyawan &amp; Keamanan Akun
          </h1>
          <p className="text-sm text-slate-500">
            Kelola foto profil, email login, nama, kontak, rekening payroll, dan password akun.
          </p>
        </div>

        <button
          type="button"
          onClick={() => {
            if (editingProfile) {
              resetFormFromEmployee();
            }
            setEditingProfile((prev) => !prev);
          }}
          className={`inline-flex items-center gap-2 text-xs font-semibold px-4 py-2.5 rounded-xl transition cursor-pointer ${
            editingProfile
              ? 'bg-slate-100 hover:bg-slate-200 text-slate-700'
              : 'bg-indigo-600 hover:bg-indigo-700 text-white shadow-xs'
          }`}
        >
          {editingProfile ? (
            <>
              <X className="w-4 h-4" />
              Batal Edit
            </>
          ) : (
            <>
              <Pencil className="w-4 h-4" />
              Edit Profil
            </>
          )}
        </button>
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
          {/* Avatar + Identity Bar */}
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-slate-100 pb-5">
            <div className="flex items-center gap-4">
              <div className="relative w-16 h-16 rounded-2xl bg-indigo-600 text-white font-bold text-xl flex items-center justify-center overflow-hidden shrink-0 border border-indigo-200">
                {showPhoto && resolvedAvatar ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={resolvedAvatar}
                    alt={employee?.full_name || 'Foto Profil'}
                    onError={() => setAvatarFailed(true)}
                    className="w-full h-full object-cover"
                  />
                ) : (
                  <span>{initials}</span>
                )}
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

            <div className="flex flex-wrap items-center gap-2">
              <input
                ref={fileInputRef}
                type="file"
                accept="image/png,image/jpeg,image/webp"
                onChange={handlePhotoSelected}
                className="hidden"
              />
              <button
                type="button"
                disabled={uploadingPhoto}
                onClick={() => fileInputRef.current?.click()}
                className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl border border-slate-300 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-700 cursor-pointer disabled:opacity-60"
              >
                <Camera className="w-3.5 h-3.5 text-indigo-600" />
                {uploadingPhoto ? 'Mengunggah...' : 'Ganti Foto'}
              </button>
              {employee?.avatar_url && (
                <button
                  type="button"
                  disabled={uploadingPhoto}
                  onClick={handleRemovePhoto}
                  className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl border border-rose-200 bg-rose-50 hover:bg-rose-100 text-xs font-semibold text-rose-700 cursor-pointer disabled:opacity-60"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                  Hapus Foto
                </button>
              )}
            </div>
          </div>

          {editingProfile ? (
            <form onSubmit={handleSaveProfile} className="space-y-4">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Nama Lengkap
                  </label>
                  <input
                    type="text"
                    required
                    minLength={2}
                    value={fullName}
                    onChange={(e) => setFullName(e.target.value)}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Email Akun &amp; Perusahaan
                  </label>
                  <input
                    type="email"
                    required
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Nomor HP / WhatsApp
                  </label>
                  <input
                    type="text"
                    value={phone}
                    onChange={(e) => setPhone(e.target.value)}
                    placeholder="0812xxxxxxxx"
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    NPWP
                  </label>
                  <input
                    type="text"
                    value={npwp}
                    onChange={(e) => setNpwp(e.target.value)}
                    placeholder="12.345.678.9-012.000"
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm font-mono"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Nama Bank Payroll
                  </label>
                  <input
                    type="text"
                    value={bankName}
                    onChange={(e) => setBankName(e.target.value)}
                    placeholder="BCA / Mandiri"
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    No. Rekening Payroll
                  </label>
                  <input
                    type="text"
                    value={bankAccountNumber}
                    onChange={(e) => setBankAccountNumber(e.target.value)}
                    placeholder="1234567890"
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm font-mono"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    No. BPJS Kesehatan
                  </label>
                  <input
                    type="text"
                    value={bpjsKesehatan}
                    onChange={(e) => setBpjsKesehatan(e.target.value)}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm font-mono"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    No. BPJS Ketenagakerjaan
                  </label>
                  <input
                    type="text"
                    value={bpjsKetenagakerjaan}
                    onChange={(e) => setBpjsKetenagakerjaan(e.target.value)}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm font-mono"
                  />
                </div>
              </div>

              <div className="flex justify-end gap-2 pt-2 border-t border-slate-100">
                <button
                  type="button"
                  onClick={() => {
                    resetFormFromEmployee();
                    setEditingProfile(false);
                  }}
                  className="px-4 py-2 rounded-xl border border-slate-300 text-xs font-semibold text-slate-700 cursor-pointer"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  disabled={savingProfile}
                  className="inline-flex items-center gap-1.5 bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-semibold px-4 py-2.5 rounded-xl cursor-pointer disabled:opacity-60"
                >
                  <Save className="w-4 h-4" />
                  {savingProfile ? 'Menyimpan...' : 'Simpan Perubahan Profil'}
                </button>
              </div>
            </form>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
              <div>
                <p className="text-xs text-slate-400">Email Perusahaan / Login</p>
                <p className="font-semibold text-slate-800">{employee?.email || user?.email}</p>
              </div>
              <div>
                <p className="text-xs text-slate-400">Nomor HP Aktif</p>
                <p className="font-semibold text-slate-800">{employee?.phone || '-'}</p>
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
                <p className="text-xs text-slate-400">Tanggal Bergabung &amp; Status</p>
                <p className="font-semibold text-slate-800 capitalize">
                  {formatDateID(employee?.join_date)} · {employee?.employment_status || '-'}
                </p>
              </div>
              <div>
                <p className="text-xs text-slate-400">Rekening Payroll</p>
                <p className="font-semibold text-slate-800">
                  {employee?.bank_name
                    ? `${employee.bank_name} · ${employee.bank_account_number || '-'}`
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
                <p className="text-xs text-slate-400">BPJS Kesehatan / Ketenagakerjaan</p>
                <p className="font-semibold text-slate-800 font-mono text-xs mt-0.5">
                  {(employee?.bpjs_kesehatan_no || '-') + ' / ' + (employee?.bpjs_ketenagakerjaan_no || '-')}
                </p>
              </div>
            </div>
          )}
        </div>

        <div className="space-y-4">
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
            <input
              type="password"
              required
              minLength={8}
              placeholder="Konfirmasi password baru"
              value={confirmPassword}
              onChange={(e) => setConfirmPassword(e.target.value)}
              className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
            />
            <button
              type="submit"
              disabled={savingPassword}
              className="w-full inline-flex items-center justify-center gap-1.5 bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-semibold py-2.5 rounded-xl cursor-pointer disabled:opacity-60"
            >
              <ShieldCheck className="w-4 h-4" />
              {savingPassword ? 'Memproses...' : 'Ubah Password'}
            </button>
          </form>

          <div className="bg-indigo-50/70 border border-indigo-100 rounded-2xl p-4 text-xs text-indigo-900 space-y-1.5">
            <p className="font-bold">Catatan Keamanan</p>
            <p className="text-indigo-800/80 leading-relaxed">
              Perubahan <strong>Email</strong> juga mengubah email login Anda di Web Portal dan HRIS Mobile secara otomatis.
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}
