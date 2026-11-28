'use client';

import React, { useCallback, useEffect, useState } from 'react';
import { CalendarDays, Megaphone, Pin, Plus, Trash2 } from 'lucide-react';
import { announcementApi, formatDateID, holidayApi } from '@/lib/api';
import { useAuth } from '@/components/AuthProvider';
import type { Announcement, Holiday } from '@/types/hris';

export default function AnnouncementsPage() {
  const { user } = useAuth();
  const [announcements, setAnnouncements] = useState<Announcement[]>([]);
  const [holidays, setHolidays] = useState<Holiday[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  const [annForm, setAnnForm] = useState({
    title: '',
    content: '',
    category: 'general' as 'general' | 'policy' | 'holiday' | 'payroll',
    is_pinned: false,
  });

  const [holForm, setHolForm] = useState({
    holiday_date: new Date().toISOString().slice(0, 10),
    name: '',
    is_national: true,
  });

  const loadAll = useCallback(async () => {
    try {
      const [aRes, hRes] = await Promise.all([
        announcementApi.list(),
        holidayApi.list(),
      ]);
      setAnnouncements(aRes);
      setHolidays(hRes);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat informasi HR');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    let active = true;
    Promise.all([announcementApi.list(), holidayApi.list()])
      .then(([aRes, hRes]) => {
        if (!active) return;
        setAnnouncements(aRes);
        setHolidays(hRes);
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Gagal memuat informasi HR');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  const handleCreateAnnouncement = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    try {
      await announcementApi.create(annForm);
      setAnnForm({ title: '', content: '', category: 'general', is_pinned: false });
      setSuccess('Pengumuman HR berhasil dipublikasikan.');
      await loadAll();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mempublikasikan pengumuman');
    }
  };

  const handleDeleteAnnouncement = async (id: number) => {
    setError(null);
    try {
      await announcementApi.remove(id);
      await loadAll();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal menghapus pengumuman');
    }
  };

  const handleCreateHoliday = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    try {
      await holidayApi.create(holForm);
      setHolForm({ ...holForm, name: '' });
      setSuccess('Hari libur baru berhasil ditambahkan.');
      await loadAll();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal menambahkan hari libur');
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
          <Megaphone className="w-5 h-5 text-indigo-600" />
          Pengumuman HR & Kalender Hari Libur
        </h1>
        <p className="text-sm text-slate-500">
          Informasi kebijakan perusahaan, jadwal payroll, dan daftar hari libur resmi.
        </p>
      </div>

      {error && (
        <div className="rounded-xl bg-rose-50 border border-rose-200 text-rose-800 px-4 py-3 text-sm">
          {error}
        </div>
      )}
      {success && (
        <div className="rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 px-4 py-3 text-sm">
          {success}
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div className="lg:col-span-2 space-y-4">
          {user?.role === 'hr_admin' && (
            <form
              onSubmit={handleCreateAnnouncement}
              className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-3"
            >
              <h3 className="font-bold text-slate-900 flex items-center gap-2 text-sm">
                <Plus className="w-4 h-4 text-indigo-600" />
                Terbitkan Pengumuman Baru
              </h3>
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                <input
                  required
                  minLength={3}
                  placeholder="Judul pengumuman..."
                  value={annForm.title}
                  onChange={(e) => setAnnForm({ ...annForm, title: e.target.value })}
                  className="sm:col-span-2 px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
                <select
                  value={annForm.category}
                  onChange={(e) =>
                    setAnnForm({
                      ...annForm,
                      category: e.target.value as 'general' | 'policy' | 'holiday' | 'payroll',
                    })
                  }
                  className="px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white"
                >
                  <option value="general">Umum</option>
                  <option value="policy">Kebijakan</option>
                  <option value="payroll">Payroll</option>
                  <option value="holiday">Hari Libur</option>
                </select>
              </div>
              <textarea
                required
                minLength={5}
                rows={2}
                placeholder="Isi pengumuman untuk seluruh karyawan..."
                value={annForm.content}
                onChange={(e) => setAnnForm({ ...annForm, content: e.target.value })}
                className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
              />
              <div className="flex items-center justify-between">
                <label className="flex items-center gap-2 text-xs text-slate-600 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={annForm.is_pinned}
                    onChange={(e) =>
                      setAnnForm({ ...annForm, is_pinned: e.target.checked })
                    }
                  />
                  Sematkan di atas (Pinned)
                </label>
                <button
                  type="submit"
                  className="bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-semibold px-4 py-2 rounded-xl cursor-pointer"
                >
                  Publikasikan
                </button>
              </div>
            </form>
          )}

          {loading ? (
            <div className="bg-white rounded-2xl border border-slate-200 p-8 text-center text-sm text-slate-500">
              Memuat pengumuman...
            </div>
          ) : (
            announcements.map((a) => (
              <div
                key={a.id}
                className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-2"
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-2 flex-wrap">
                    {a.is_pinned && (
                      <span className="inline-flex items-center gap-1 text-[11px] font-semibold px-2 py-0.5 rounded-md bg-amber-100 text-amber-700">
                        <Pin className="w-3 h-3" />
                        Pinned
                      </span>
                    )}
                    <span className="text-[11px] font-semibold uppercase px-2 py-0.5 rounded-md bg-indigo-50 text-indigo-700">
                      {a.category}
                    </span>
                    <span className="text-xs text-slate-400">
                      {formatDateID(a.published_at)}
                    </span>
                  </div>
                  {user?.role === 'hr_admin' && (
                    <button
                      type="button"
                      onClick={() => handleDeleteAnnouncement(a.id)}
                      className="text-rose-500 hover:text-rose-700 cursor-pointer"
                    >
                      <Trash2 className="w-4 h-4" />
                    </button>
                  )}
                </div>
                <h3 className="font-bold text-slate-900">{a.title}</h3>
                <p className="text-sm text-slate-600 leading-relaxed">{a.content}</p>
              </div>
            ))
          )}
        </div>

        {/* Holidays Column */}
        <div className="space-y-4">
          <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-4">
            <h3 className="font-bold text-slate-900 flex items-center gap-2">
              <CalendarDays className="w-4 h-4 text-indigo-600" />
              Kalender Hari Libur
            </h3>
            <div className="divide-y divide-slate-100">
              {holidays.map((h) => (
                <div key={h.id} className="py-2.5 flex items-center justify-between gap-2">
                  <div>
                    <p className="text-sm font-semibold text-slate-800">{h.name}</p>
                    <p className="text-xs text-slate-500">{formatDateID(h.holiday_date)}</p>
                  </div>
                  <span className="text-[10px] font-semibold uppercase px-2 py-0.5 rounded-full bg-rose-50 text-rose-700">
                    {h.is_national ? 'Nasional' : 'Cuti Bersama'}
                  </span>
                </div>
              ))}
            </div>

            {user?.role === 'hr_admin' && (
              <form onSubmit={handleCreateHoliday} className="pt-3 border-t border-slate-100 space-y-2.5">
                <p className="text-xs font-semibold text-slate-700">Tambah Hari Libur</p>
                <input
                  type="date"
                  required
                  value={holForm.holiday_date}
                  onChange={(e) =>
                    setHolForm({ ...holForm, holiday_date: e.target.value })
                  }
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-xs"
                />
                <input
                  required
                  placeholder="Nama hari libur..."
                  value={holForm.name}
                  onChange={(e) => setHolForm({ ...holForm, name: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-xs"
                />
                <button
                  type="submit"
                  className="w-full bg-slate-900 hover:bg-slate-800 text-white text-xs font-semibold py-2 rounded-xl cursor-pointer"
                >
                  Simpan Hari Libur
                </button>
              </form>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
