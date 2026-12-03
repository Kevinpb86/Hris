'use client';

import React, { useCallback, useEffect, useState } from 'react';
import { FileText, Paperclip, PlaneTakeoff, Plus, XCircle } from 'lucide-react';
import { formatDateID, leaveApi, resolveAssetUrl, uploadApi } from '@/lib/api';
import type { LeaveBalance, LeaveRequest, LeaveType } from '@/types/hris';

const STATUS_BADGE: Record<string, { label: string; cls: string }> = {
  pending_manager: { label: 'Menunggu Manager', cls: 'bg-amber-100 text-amber-700' },
  pending_hr: { label: 'Menunggu HR', cls: 'bg-indigo-100 text-indigo-700' },
  approved: { label: 'Disetujui', cls: 'bg-emerald-100 text-emerald-700' },
  rejected: { label: 'Ditolak', cls: 'bg-rose-100 text-rose-700' },
  cancelled: { label: 'Dibatalkan', cls: 'bg-slate-100 text-slate-600' },
};

export default function LeavesPage() {
  const [types, setTypes] = useState<LeaveType[]>([]);
  const [balances, setBalances] = useState<LeaveBalance[]>([]);
  const [requests, setRequests] = useState<LeaveRequest[]>([]);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  const [leaveTypeId, setLeaveTypeId] = useState('');
  const [startDate, setStartDate] = useState(new Date().toISOString().slice(0, 10));
  const [endDate, setEndDate] = useState(new Date().toISOString().slice(0, 10));
  const [reason, setReason] = useState('');
  const [attachmentFile, setAttachmentFile] = useState<File | null>(null);

  const loadData = useCallback(async () => {
    try {
      const [tRes, bRes, rRes] = await Promise.all([
        leaveApi.types(),
        leaveApi.balances(),
        leaveApi.list(),
      ]);
      setTypes(tRes);
      setBalances(bRes);
      setRequests(rRes);
      if (tRes.length > 0 && !leaveTypeId) {
        setLeaveTypeId(String(tRes[0].id));
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat data cuti');
    } finally {
      setLoading(false);
    }
  }, [leaveTypeId]);

  useEffect(() => {
    let active = true;
    Promise.all([leaveApi.types(), leaveApi.balances(), leaveApi.list()])
      .then(([tRes, bRes, rRes]) => {
        if (!active) return;
        setTypes(tRes);
        setBalances(bRes);
        setRequests(rRes);
        if (tRes.length > 0) {
          setLeaveTypeId((prev) => prev || String(tRes[0].id));
        }
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Gagal memuat data cuti');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  const selectedType = types.find((t) => String(t.id) === leaveTypeId);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    setSubmitting(true);
    try {
      let attachmentUrl: string | null = null;
      if (attachmentFile) {
        const up = await uploadApi.uploadFile(attachmentFile);
        attachmentUrl = up.url;
      }

      await leaveApi.create({
        leave_type_id: Number(leaveTypeId),
        start_date: startDate,
        end_date: endDate,
        reason,
        attachment_url: attachmentUrl,
      });
      setReason('');
      setAttachmentFile(null);
      setSuccess('Pengajuan cuti berhasil dikirim ke alur approval.');
      await loadData();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mengajukan cuti');
    } finally {
      setSubmitting(false);
    }
  };

  const handleCancel = async (id: number) => {
    setError(null);
    setSuccess(null);
    try {
      await leaveApi.cancel(id);
      setSuccess('Pengajuan cuti berhasil dibatalkan.');
      await loadData();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal membatalkan pengajuan cuti');
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
          <PlaneTakeoff className="w-5 h-5 text-indigo-600" />
          Pengajuan & Kuota Cuti
        </h1>
        <p className="text-sm text-slate-500">
          Ajukan cuti, unggah surat dokter untuk cuti sakit, pantau catatan approval, atau batalkan pengajuan pending.
        </p>
      </div>

      {/* Quota Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        {balances.map((b) => (
          <div
            key={b.id}
            className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs"
          >
            <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
              {b.leave_type?.name || 'Cuti'} ({b.year})
            </p>
            <div className="flex items-baseline gap-2 mt-2">
              <span className="text-2xl font-bold text-indigo-600">
                {b.remaining_days}
              </span>
              <span className="text-xs text-slate-500">
                / {b.allocated_days} hari tersisa
              </span>
            </div>
            <p className="text-xs text-slate-400 mt-1">Terpakai: {b.used_days} hari</p>
          </div>
        ))}
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Form Ajukan Cuti */}
        <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs h-fit">
          <h3 className="font-bold text-slate-900 flex items-center gap-2 mb-4">
            <Plus className="w-4 h-4 text-indigo-600" />
            Form Pengajuan Cuti
          </h3>

          {error && (
            <div className="mb-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 px-3 py-2 text-xs">
              {error}
            </div>
          )}
          {success && (
            <div className="mb-3 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-700 px-3 py-2 text-xs">
              {success}
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-3.5">
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Jenis Cuti
              </label>
              <select
                required
                value={leaveTypeId}
                onChange={(e) => setLeaveTypeId(e.target.value)}
                className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white"
              >
                {types.map((t) => (
                  <option key={t.id} value={String(t.id)}>
                    {t.name} {t.requires_attachment ? '(Wajib Lampiran)' : ''}
                  </option>
                ))}
              </select>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Mulai
                </label>
                <input
                  type="date"
                  required
                  value={startDate}
                  onChange={(e) => setStartDate(e.target.value)}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Selesai
                </label>
                <input
                  type="date"
                  required
                  value={endDate}
                  onChange={(e) => setEndDate(e.target.value)}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Lampiran Surat Dokter / Bukti{' '}
                {selectedType?.requires_attachment ? (
                  <span className="text-rose-600">*Wajib</span>
                ) : (
                  '(Opsional)'
                )}
              </label>
              <label className="flex items-center gap-2 px-3 py-2 rounded-xl border border-dashed border-slate-300 text-xs text-slate-600 hover:bg-slate-50 cursor-pointer">
                <Paperclip className="w-4 h-4 text-indigo-600 shrink-0" />
                <span className="truncate">
                  {attachmentFile ? attachmentFile.name : 'Pilih JPG, PNG, atau PDF (maks 5MB)'}
                </span>
                <input
                  type="file"
                  accept=".jpg,.jpeg,.png,.webp,.pdf"
                  className="hidden"
                  onChange={(e) => setAttachmentFile(e.target.files?.[0] || null)}
                />
              </label>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Alasan Cuti
              </label>
              <textarea
                required
                minLength={5}
                rows={3}
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                placeholder="Jelaskan keperluan cuti..."
                className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
              />
            </div>

            <button
              type="submit"
              disabled={submitting}
              className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white text-sm font-semibold py-2.5 rounded-xl cursor-pointer"
            >
              {submitting ? 'Mengirim...' : 'Ajukan Cuti'}
            </button>
          </form>
        </div>

        {/* Requests Table */}
        <div className="lg:col-span-2 bg-white rounded-2xl border border-slate-200 overflow-hidden shadow-xs">
          <div className="p-5 border-b border-slate-200">
            <h3 className="font-bold text-slate-900">Riwayat Pengajuan Cuti</h3>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-left text-xs text-slate-500 uppercase">
                <tr>
                  <th className="px-5 py-3 font-semibold">Karyawan & Alasan</th>
                  <th className="px-5 py-3 font-semibold">Jenis & Tanggal</th>
                  <th className="px-5 py-3 font-semibold">Status & Catatan</th>
                  <th className="px-5 py-3 font-semibold text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {loading ? (
                  <tr>
                    <td colSpan={4} className="px-5 py-10 text-center text-slate-500">
                      Memuat pengajuan cuti...
                    </td>
                  </tr>
                ) : (
                  requests.map((lr) => {
                    const badge = STATUS_BADGE[lr.status] || {
                      label: lr.status,
                      cls: 'bg-slate-100 text-slate-700',
                    };
                    const attUrl = resolveAssetUrl(lr.attachment_url);
                    const canCancel =
                      lr.status === 'pending_manager' || lr.status === 'pending_hr';
                    return (
                      <tr key={lr.id}>
                        <td className="px-5 py-3.5">
                          <p className="font-semibold text-slate-900">
                            {lr.employee?.full_name || `#${lr.employee_id}`}
                          </p>
                          <p className="text-xs text-slate-500 truncate max-w-xs">
                            {lr.reason}
                          </p>
                          {attUrl && (
                            <a
                              href={attUrl}
                              target="_blank"
                              rel="noreferrer"
                              className="inline-flex items-center gap-1 text-[11px] font-semibold text-indigo-600 hover:underline mt-1"
                            >
                              <FileText className="w-3 h-3" />
                              Lihat Lampiran
                            </a>
                          )}
                        </td>
                        <td className="px-5 py-3.5">
                          <p className="font-medium text-slate-800">
                            {lr.leave_type?.name || '-'} ({lr.total_days} hari)
                          </p>
                          <p className="text-xs text-slate-500">
                            {formatDateID(lr.start_date)} – {formatDateID(lr.end_date)}
                          </p>
                        </td>
                        <td className="px-5 py-3.5">
                          <span
                            className={`inline-flex px-2.5 py-0.5 rounded-full text-xs font-semibold ${badge.cls}`}
                          >
                            {badge.label}
                          </span>
                          {lr.decision_comment && (
                            <p className="text-xs text-slate-600 mt-1 max-w-xs">
                              Catatan: <span className="font-medium">{lr.decision_comment}</span>
                            </p>
                          )}
                        </td>
                        <td className="px-5 py-3.5 text-right">
                          {canCancel && (
                            <button
                              type="button"
                              onClick={() => handleCancel(lr.id)}
                              className="inline-flex items-center gap-1 text-xs font-semibold text-rose-600 hover:text-rose-700 cursor-pointer"
                            >
                              <XCircle className="w-3.5 h-3.5" />
                              Batalkan
                            </button>
                          )}
                        </td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
  );
}
