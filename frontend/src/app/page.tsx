'use client';

import React, { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import {
  AlertCircle,
  Calendar,
  CheckCircle2,
  Clock,
  LogIn,
  LogOut,
  Users,
  Wallet,
  XCircle,
} from 'lucide-react';
import {
  approvalApi,
  attendanceApi,
  dashboardApi,
  formatDateID,
  formatIDR,
  formatTimeID,
} from '@/lib/api';
import { getBrowserLocation } from '@/lib/geo';
import { useAuth } from '@/components/AuthProvider';
import {
  AttendanceTrendChart,
  DepartmentDistributionChart,
} from '@/components/DashboardCharts';
import type { DashboardSummary, EnrichedApproval } from '@/types/hris';

export default function DashboardPage() {
  const { user, employee } = useAuth();
  const [summary, setSummary] = useState<DashboardSummary | null>(null);
  const [approvals, setApprovals] = useState<EnrichedApproval[]>([]);
  const [loading, setLoading] = useState(true);
  const [feedback, setFeedback] = useState<{ type: 'ok' | 'err'; text: string } | null>(
    null
  );
  const [acting, setActing] = useState(false);

  const loadData = useCallback(async () => {
    try {
      const [dash, pendingAp] = await Promise.all([
        dashboardApi.summary(),
        approvalApi.list('pending'),
      ]);
      setSummary(dash);
      setApprovals(pendingAp);
    } catch (err) {
      setFeedback({
        type: 'err',
        text: err instanceof Error ? err.message : 'Gagal memuat dashboard',
      });
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    let active = true;
    Promise.all([dashboardApi.summary(), approvalApi.list('pending')])
      .then(([dash, pendingAp]) => {
        if (!active) return;
        setSummary(dash);
        setApprovals(pendingAp);
      })
      .catch((err) => {
        if (!active) return;
        setFeedback({
          type: 'err',
          text: err instanceof Error ? err.message : 'Gagal memuat dashboard',
        });
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  const handleClock = async (kind: 'in' | 'out') => {
    setActing(true);
    setFeedback(null);
    try {
      if (kind === 'in') {
        const coords = await getBrowserLocation();
        const att = await attendanceApi.clockIn({
          lat: coords.lat,
          lng: coords.lng,
          notes: 'Clock-in GPS via Dashboard',
        });
        const distInfo =
          att.clock_in_distance_meters !== null &&
          att.clock_in_distance_meters !== undefined
            ? ` (jarak ${att.clock_in_distance_meters} m dari kantor)`
            : '';
        setFeedback({ type: 'ok', text: `Clock-in berhasil dicatat${distInfo}.` });
      } else {
        await attendanceApi.clockOut();
        setFeedback({ type: 'ok', text: 'Clock-out berhasil dicatat.' });
      }
      await loadData();
    } catch (err) {
      setFeedback({
        type: 'err',
        text: err instanceof Error ? err.message : 'Aksi absensi gagal',
      });
    } finally {
      setActing(false);
    }
  };

  const handleQuickApproval = async (id: number, action: 'approve' | 'reject') => {
    setActing(true);
    setFeedback(null);
    try {
      await approvalApi.decide(id, action, action === 'approve' ? 'Disetujui dari dashboard' : 'Ditolak dari dashboard');
      setFeedback({
        type: 'ok',
        text: action === 'approve' ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.',
      });
      await loadData();
    } catch (err) {
      setFeedback({
        type: 'err',
        text: err instanceof Error ? err.message : 'Gagal memproses approval',
      });
    } finally {
      setActing(false);
    }
  };

  if (loading) {
    return (
      <div className="space-y-4">
        <div className="h-28 rounded-2xl bg-white border border-slate-200 animate-pulse" />
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          {[1, 2, 3, 4].map((k) => (
            <div
              key={k}
              className="h-28 rounded-2xl bg-white border border-slate-200 animate-pulse"
            />
          ))}
        </div>
      </div>
    );
  }

  const kpis = summary?.kpis;
  const canApprove = user?.role === 'hr_admin' || user?.role === 'manager';

  return (
    <div className="space-y-6">
      {feedback && (
        <div
          className={`rounded-xl px-4 py-3 text-sm border flex items-center justify-between ${
            feedback.type === 'ok'
              ? 'bg-emerald-50 border-emerald-200 text-emerald-800'
              : 'bg-rose-50 border-rose-200 text-rose-800'
          }`}
        >
          <span>{feedback.text}</span>
          <button
            type="button"
            onClick={() => setFeedback(null)}
            className="text-xs font-semibold underline cursor-pointer"
          >
            Tutup
          </button>
        </div>
      )}

      {/* Welcome & Quick Attendance Banner */}
      <div className="bg-white rounded-2xl border border-slate-200 p-5 flex flex-col md:flex-row md:items-center md:justify-between gap-4 shadow-xs">
        <div>
          <h1 className="text-xl font-bold text-slate-900">
            Selamat datang, {employee?.full_name || user?.email}
          </h1>
          <p className="text-sm text-slate-500 mt-0.5">
            Pantau kehadiran tim, antrean persetujuan cuti, dan ringkasan payroll perusahaan.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2.5">
          <button
            type="button"
            disabled={acting}
            onClick={() => handleClock('in')}
            className="inline-flex items-center gap-2 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white text-sm font-semibold px-4 py-2.5 rounded-xl transition cursor-pointer"
          >
            <LogIn className="w-4 h-4" />
            Clock In
          </button>
          <button
            type="button"
            disabled={acting}
            onClick={() => handleClock('out')}
            className="inline-flex items-center gap-2 bg-slate-100 hover:bg-slate-200 disabled:opacity-60 text-slate-800 text-sm font-semibold px-4 py-2.5 rounded-xl transition cursor-pointer"
          >
            <LogOut className="w-4 h-4" />
            Clock Out
          </button>
        </div>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
        <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500">
              Total Karyawan
            </span>
            <span className="w-9 h-9 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
              <Users className="w-4 h-4" />
            </span>
          </div>
          <p className="text-2xl font-bold text-slate-900 mt-3">
            {kpis?.total_employees ?? 0}
          </p>
          <p className="text-xs text-slate-500 mt-1">Karyawan aktif terdaftar</p>
        </div>

        <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500">
              Hadir Hari Ini
            </span>
            <span className="w-9 h-9 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
              <Clock className="w-4 h-4" />
            </span>
          </div>
          <p className="text-2xl font-bold text-slate-900 mt-3">
            {kpis?.present_today ?? 0}
          </p>
          <p className="text-xs text-slate-500 mt-1">
            {kpis?.late_today ?? 0} terlambat · {kpis?.on_leave_today ?? 0} cuti
          </p>
        </div>

        <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500">
              Pending Approval
            </span>
            <span className="w-9 h-9 rounded-xl bg-amber-50 text-amber-600 flex items-center justify-center">
              <AlertCircle className="w-4 h-4" />
            </span>
          </div>
          <p className="text-2xl font-bold text-slate-900 mt-3">
            {kpis?.pending_approvals ?? 0}
          </p>
          <p className="text-xs text-slate-500 mt-1">Menunggu keputusan Manager / HR</p>
        </div>

        <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500">
              Payroll Terakhir
            </span>
            <span className="w-9 h-9 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
              <Wallet className="w-4 h-4" />
            </span>
          </div>
          <p className="text-xl font-bold text-slate-900 mt-3 truncate">
            {formatIDR(kpis?.latest_payroll_total ?? 0)}
          </p>
          <p className="text-xs text-slate-500 mt-1">
            Periode: {kpis?.latest_payroll_label || '-'}
          </p>
        </div>
      </div>

      {/* Main Chart + Pending Leave Widget */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div className="lg:col-span-2 bg-white rounded-2xl border border-slate-200 p-5 shadow-xs">
          <div className="flex items-center justify-between mb-4">
            <div>
              <h3 className="font-bold text-slate-900">Tren Kehadiran 10 Hari Terakhir</h3>
              <p className="text-xs text-slate-500">
                Perbandingan karyawan hadir tepat waktu dan terlambat
              </p>
            </div>
            <Link
              href="/attendance"
              className="text-xs font-semibold text-indigo-600 hover:text-indigo-700"
            >
              Lihat Absensi →
            </Link>
          </div>
          <AttendanceTrendChart data={summary?.attendance_trend || []} />
        </div>

        <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs flex flex-col">
          <div className="flex items-center justify-between mb-4">
            <div className="flex items-center gap-2">
              <Calendar className="w-4 h-4 text-indigo-600" />
              <h3 className="font-bold text-slate-900">Antrean Approval</h3>
            </div>
            <Link
              href="/approvals"
              className="text-xs font-semibold text-indigo-600 hover:text-indigo-700"
            >
              Semua →
            </Link>
          </div>
          <div className="space-y-3 flex-1">
            {approvals.length === 0 ? (
              <p className="text-sm text-slate-500 py-8 text-center">
                Tidak ada approval yang tertunda.
              </p>
            ) : (
              approvals.slice(0, 4).map((ap) => (
                <div
                  key={ap.id}
                  className="p-3 rounded-xl bg-slate-50 border border-slate-200/70 space-y-2"
                >
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <p className="text-sm font-semibold text-slate-900 truncate">
                        {ap.requester || ap.title}
                      </p>
                      <p className="text-xs text-slate-500 truncate">
                        {ap.title} · {ap.summary_info}
                      </p>
                    </div>
                    <span className="shrink-0 text-[10px] font-semibold uppercase px-2 py-0.5 rounded-full bg-amber-100 text-amber-700">
                      {ap.approver_role === 'manager' ? 'Manager' : 'HR'}
                    </span>
                  </div>
                  {canApprove && (
                    <div className="flex items-center gap-2 pt-1">
                      <button
                        type="button"
                        disabled={acting}
                        onClick={() => handleQuickApproval(ap.id, 'approve')}
                        className="flex-1 inline-flex items-center justify-center gap-1 text-xs font-semibold bg-emerald-600 hover:bg-emerald-700 text-white py-1.5 rounded-lg cursor-pointer"
                      >
                        <CheckCircle2 className="w-3.5 h-3.5" />
                        Setujui
                      </button>
                      <button
                        type="button"
                        disabled={acting}
                        onClick={() => handleQuickApproval(ap.id, 'reject')}
                        className="flex-1 inline-flex items-center justify-center gap-1 text-xs font-semibold bg-rose-50 hover:bg-rose-100 text-rose-700 py-1.5 rounded-lg cursor-pointer"
                      >
                        <XCircle className="w-3.5 h-3.5" />
                        Tolak
                      </button>
                    </div>
                  )}
                </div>
              ))
            )}
          </div>
        </div>
      </div>

      {/* Bottom Row: Department Distribution + Recent Attendances */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs">
          <h3 className="font-bold text-slate-900 mb-1">Komposisi Departemen</h3>
          <p className="text-xs text-slate-500 mb-3">
            Distribusi karyawan aktif per divisi
          </p>
          <DepartmentDistributionChart data={summary?.department_distribution || []} />
        </div>

        <div className="lg:col-span-2 bg-white rounded-2xl border border-slate-200 p-5 shadow-xs">
          <div className="flex items-center justify-between mb-4">
            <div>
              <h3 className="font-bold text-slate-900">Aktivitas Absensi Terbaru</h3>
              <p className="text-xs text-slate-500">Rekaman clock-in dan status karyawan</p>
            </div>
            <Link
              href="/employees"
              className="text-xs font-semibold text-indigo-600 hover:text-indigo-700"
            >
              Direktori Karyawan →
            </Link>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-xs text-slate-500 border-b border-slate-200">
                  <th className="pb-2.5 font-semibold">Karyawan</th>
                  <th className="pb-2.5 font-semibold">Tanggal</th>
                  <th className="pb-2.5 font-semibold">Clock In</th>
                  <th className="pb-2.5 font-semibold">Clock Out</th>
                  <th className="pb-2.5 font-semibold">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {(summary?.recent_attendances || []).map((att) => (
                  <tr key={att.id}>
                    <td className="py-2.5">
                      <p className="font-medium text-slate-900">
                        {att.employee?.full_name || `#${att.employee_id}`}
                      </p>
                      <p className="text-xs text-slate-500">
                        {att.employee?.department?.name || '-'}
                      </p>
                    </td>
                    <td className="py-2.5 text-slate-600">
                      {formatDateID(att.attendance_date)}
                    </td>
                    <td className="py-2.5 text-slate-700 font-mono text-xs">
                      {formatTimeID(att.clock_in)}
                    </td>
                    <td className="py-2.5 text-slate-700 font-mono text-xs">
                      {formatTimeID(att.clock_out)}
                    </td>
                    <td className="py-2.5">
                      <span
                        className={`inline-flex px-2.5 py-0.5 rounded-full text-xs font-semibold ${
                          att.status === 'present'
                            ? 'bg-emerald-100 text-emerald-700'
                            : att.status === 'late'
                            ? 'bg-amber-100 text-amber-700'
                            : 'bg-sky-100 text-sky-700'
                        }`}
                      >
                        {att.status}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
  );
}
