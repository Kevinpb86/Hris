'use client';

import React, { useCallback, useEffect, useState } from 'react';
import {
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  Download,
  ExternalLink,
  Megaphone,
  Pin,
  Plus,
  Trash2,
  X,
} from 'lucide-react';
import { announcementApi, formatDateID, holidayApi } from '@/lib/api';
import { useAuth } from '@/components/AuthProvider';
import type { Announcement, Holiday } from '@/types/hris';

const INDO_MONTHS = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

function toDateKey(raw: string): string {
  return raw.slice(0, 10);
}

function buildGoogleCalendarUrl(holiday: Holiday): string {
  const key = toDateKey(holiday.holiday_date);
  const [y, m, d] = key.split('-').map(Number);
  if (!y || !m || !d) return 'https://calendar.google.com';
  const start = `${String(y).padStart(4, '0')}${String(m).padStart(2, '0')}${String(d).padStart(2, '0')}`;
  const next = new Date(Date.UTC(y, m - 1, d + 1));
  const end = `${next.getUTCFullYear()}${String(next.getUTCMonth() + 1).padStart(2, '0')}${String(next.getUTCDate()).padStart(2, '0')}`;
  const params = new URLSearchParams({
    action: 'TEMPLATE',
    text: holiday.name,
    dates: `${start}/${end}`,
    details: holiday.is_national ? 'Hari Libur Nasional (HRIS)' : 'Cuti Bersama (HRIS)',
  });
  return `https://calendar.google.com/calendar/render?${params.toString()}`;
}

function downloadHolidaysIcs(holidays: Holiday[]) {
  const lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//HRIS Portal//Kalender Hari Libur//ID',
  ];
  for (const h of holidays) {
    const key = toDateKey(h.holiday_date);
    const [y, m, d] = key.split('-').map(Number);
    if (!y || !m || !d) continue;
    const start = `${String(y).padStart(4, '0')}${String(m).padStart(2, '0')}${String(d).padStart(2, '0')}`;
    const next = new Date(Date.UTC(y, m - 1, d + 1));
    const end = `${next.getUTCFullYear()}${String(next.getUTCMonth() + 1).padStart(2, '0')}${String(next.getUTCDate()).padStart(2, '0')}`;
    lines.push('BEGIN:VEVENT');
    lines.push(`UID:hris-holiday-${h.id}@hris.local`);
    lines.push(`DTSTART;VALUE=DATE:${start}`);
    lines.push(`DTEND;VALUE=DATE:${end}`);
    lines.push(`SUMMARY:${h.name.replace(/[,;]/g, ' ')}`);
    lines.push('END:VEVENT');
  }
  lines.push('END:VCALENDAR');

  const blob = new Blob([lines.join('\r\n')], { type: 'text/calendar;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = 'kalender-hari-libur-hris.ics';
  document.body.appendChild(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
}

export default function AnnouncementsPage() {
  const { user } = useAuth();
  const [announcements, setAnnouncements] = useState<Announcement[]>([]);
  const [holidays, setHolidays] = useState<Holiday[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);
  const [showCalendarModal, setShowCalendarModal] = useState(false);
  const [calendarMonth, setCalendarMonth] = useState(() => {
    const now = new Date();
    return new Date(now.getFullYear(), now.getMonth(), 1);
  });
  const [selectedDayKey, setSelectedDayKey] = useState<string>(
    () => new Date().toISOString().slice(0, 10)
  );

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

  const openCalendar = (focusDate?: string) => {
    const targetRaw =
      focusDate ||
      holidays.find((h) => toDateKey(h.holiday_date) >= new Date().toISOString().slice(0, 10))
        ?.holiday_date ||
      holidays[0]?.holiday_date ||
      new Date().toISOString().slice(0, 10);
    const key = toDateKey(targetRaw);
    const [y, m] = key.split('-').map(Number);
    if (y && m) {
      setCalendarMonth(new Date(y, m - 1, 1));
      setSelectedDayKey(key);
    }
    setShowCalendarModal(true);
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
            <div className="flex items-center justify-between gap-2">
              <h3 className="font-bold text-slate-900 flex items-center gap-2">
                <CalendarDays className="w-4 h-4 text-indigo-600" />
                Kalender Hari Libur
              </h3>
              <button
                type="button"
                onClick={() => openCalendar()}
                className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-semibold transition cursor-pointer"
              >
                Buka Kalender
                <ExternalLink className="w-3 h-3" />
              </button>
            </div>
            <div className="divide-y divide-slate-100">
              {holidays.map((h) => (
                <div
                  key={h.id}
                  onClick={() => openCalendar(h.holiday_date)}
                  className="py-2.5 flex items-center justify-between gap-2 cursor-pointer hover:bg-slate-50/80 rounded-lg px-1.5 -mx-1.5 transition"
                >
                  <div>
                    <p className="text-sm font-semibold text-slate-800">{h.name}</p>
                    <p className="text-xs text-slate-500">{formatDateID(h.holiday_date)}</p>
                  </div>
                  <div className="flex items-center gap-2 shrink-0">
                    <a
                      href={buildGoogleCalendarUrl(h)}
                      target="_blank"
                      rel="noopener noreferrer"
                      onClick={(e) => e.stopPropagation()}
                      title="Buka di Google Calendar"
                      className="text-[11px] font-semibold text-indigo-600 hover:underline inline-flex items-center gap-0.5"
                    >
                      Kalender
                      <ExternalLink className="w-3 h-3" />
                    </a>
                    <span className="text-[10px] font-semibold uppercase px-2 py-0.5 rounded-full bg-rose-50 text-rose-700">
                      {h.is_national ? 'Nasional' : 'Cuti Bersama'}
                    </span>
                  </div>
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

      {/* Interactive Holiday Calendar Modal */}
      {showCalendarModal && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-lg w-full p-6 shadow-xl space-y-4 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2.5">
                <div className="w-9 h-9 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center">
                  <CalendarDays className="w-5 h-5" />
                </div>
                <div>
                  <h3 className="text-base font-bold text-slate-900">
                    Kalender Hari Libur Nasional
                  </h3>
                  <p className="text-xs text-slate-500">
                    Klik tanggal untuk melihat detail atau buka di Google Calendar
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setShowCalendarModal(false)}
                className="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100 cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="flex items-center justify-between bg-slate-50 border border-slate-200 rounded-xl px-3 py-2">
              <button
                type="button"
                onClick={() =>
                  setCalendarMonth(
                    (prev) => new Date(prev.getFullYear(), prev.getMonth() - 1, 1)
                  )
                }
                className="p-1.5 rounded-lg hover:bg-white text-slate-700 cursor-pointer"
              >
                <ChevronLeft className="w-4 h-4" />
              </button>
              <span className="text-sm font-bold text-slate-900">
                {INDO_MONTHS[calendarMonth.getMonth()]} {calendarMonth.getFullYear()}
              </span>
              <button
                type="button"
                onClick={() =>
                  setCalendarMonth(
                    (prev) => new Date(prev.getFullYear(), prev.getMonth() + 1, 1)
                  )
                }
                className="p-1.5 rounded-lg hover:bg-white text-slate-700 cursor-pointer"
              >
                <ChevronRight className="w-4 h-4" />
              </button>
            </div>

            {holidays.length > 0 && (
              <div className="flex flex-wrap gap-1.5">
                {holidays.map((h) => {
                  const key = toDateKey(h.holiday_date);
                  const active = selectedDayKey === key;
                  return (
                    <button
                      key={h.id}
                      type="button"
                      onClick={() => openCalendar(h.holiday_date)}
                      className={`px-2.5 py-1 rounded-full text-[11px] font-semibold border cursor-pointer transition ${
                        active
                          ? 'bg-rose-50 border-rose-300 text-rose-700'
                          : 'bg-white border-slate-200 text-slate-600 hover:bg-slate-50'
                      }`}
                    >
                      {formatDateID(h.holiday_date)}
                    </button>
                  );
                })}
              </div>
            )}

            <div className="grid grid-cols-7 gap-1.5 text-center text-[11px] font-bold text-slate-500">
              {['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'].map((d) => (
                <div
                  key={d}
                  className={d === 'Sab' || d === 'Min' ? 'text-rose-600' : ''}
                >
                  {d}
                </div>
              ))}
            </div>

            {(() => {
              const year = calendarMonth.getFullYear();
              const month = calendarMonth.getMonth();
              const daysInMonth = new Date(year, month + 1, 0).getDate();
              const firstJsDay = new Date(year, month, 1).getDay();
              const startOffset = (firstJsDay + 6) % 7;
              const cells = Math.ceil((startOffset + daysInMonth) / 7) * 7;

              return (
                <div className="grid grid-cols-7 gap-1.5">
                  {Array.from({ length: cells }).map((_, idx) => {
                    const dayNum = idx - startOffset + 1;
                    if (dayNum < 1 || dayNum > daysInMonth) {
                      return <div key={`empty-${idx}`} className="h-10" />;
                    }
                    const key = `${year}-${String(month + 1).padStart(2, '0')}-${String(dayNum).padStart(2, '0')}`;
                    const matched = holidays.filter((h) => toDateKey(h.holiday_date) === key);
                    const hasHoliday = matched.length > 0;
                    const isNational = matched.some((h) => h.is_national);
                    const isSelected = selectedDayKey === key;

                    return (
                      <button
                        key={key}
                        type="button"
                        onClick={() => setSelectedDayKey(key)}
                        className={`h-10 rounded-xl flex flex-col items-center justify-center text-xs font-semibold border transition cursor-pointer ${
                          hasHoliday
                            ? isNational
                              ? 'bg-rose-50 text-rose-700 border-rose-200'
                              : 'bg-indigo-50 text-indigo-700 border-indigo-200'
                            : 'bg-white text-slate-700 border-slate-100 hover:bg-slate-50'
                        } ${isSelected ? 'ring-2 ring-indigo-600' : ''}`}
                      >
                        <span>{dayNum}</span>
                        {hasHoliday && (
                          <span
                            className={`w-1.5 h-1.5 rounded-full mt-0.5 ${
                              isNational ? 'bg-rose-600' : 'bg-indigo-600'
                            }`}
                          />
                        )}
                      </button>
                    );
                  })}
                </div>
              );
            })()}

            {(() => {
              const selectedList = holidays.filter(
                (h) => toDateKey(h.holiday_date) === selectedDayKey
              );
              if (selectedList.length === 0) {
                return (
                  <p className="text-xs text-slate-500 text-center py-2">
                    Tidak ada hari libur terdaftar pada tanggal {formatDateID(selectedDayKey)}.
                  </p>
                );
              }
              return (
                <div className="space-y-2">
                  {selectedList.map((h) => (
                    <div
                      key={h.id}
                      className="rounded-xl bg-rose-50/70 border border-rose-200 p-3 flex items-center justify-between gap-3"
                    >
                      <div>
                        <p className="text-sm font-bold text-slate-900">{h.name}</p>
                        <p className="text-xs text-slate-600">
                          {formatDateID(h.holiday_date)} ·{' '}
                          {h.is_national ? 'Libur Nasional' : 'Cuti Bersama'}
                        </p>
                      </div>
                      <a
                        href={buildGoogleCalendarUrl(h)}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-white border border-rose-200 text-xs font-semibold text-indigo-700 hover:bg-indigo-50 shrink-0"
                      >
                        Google Calendar
                        <ExternalLink className="w-3.5 h-3.5" />
                      </a>
                    </div>
                  ))}
                </div>
              );
            })()}

            <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t border-slate-100">
              <button
                type="button"
                disabled={holidays.length === 0}
                onClick={() => downloadHolidaysIcs(holidays)}
                className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl border border-slate-300 text-xs font-semibold text-slate-700 hover:bg-slate-50 cursor-pointer disabled:opacity-50"
              >
                <Download className="w-4 h-4 text-indigo-600" />
                Unduh Kalender (.ics)
              </button>
              <button
                type="button"
                onClick={() => setShowCalendarModal(false)}
                className="px-4 py-2 rounded-xl bg-slate-900 hover:bg-slate-800 text-white text-xs font-semibold cursor-pointer"
              >
                Tutup
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
