'use client';

import React, { useCallback, useEffect, useState } from 'react';
import { CheckCircle2, CheckSquare, XCircle } from 'lucide-react';
import { approvalApi, formatDateID } from '@/lib/api';
import { useAuth } from '@/components/AuthProvider';
import type { EnrichedApproval } from '@/types/hris';

export default function ApprovalsPage() {
  const { user } = useAuth();
  const [status, setStatus] = useState<'pending' | 'approved' | 'rejected' | 'all'>(
    'pending'
  );
  const [items, setItems] = useState<EnrichedApproval[]>([]);
  const [comments, setComments] = useState<Record<number, string>>({});
  const [loading, setLoading] = useState(true);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const loadApprovals = useCallback(async () => {
    setLoading(true);
    try {
      const data = await approvalApi.list(status);
      setItems(data);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat antrean approval');
    } finally {
      setLoading(false);
    }
  }, [status]);

  useEffect(() => {
    let active = true;
    approvalApi
      .list(status)
      .then((data) => {
        if (!active) return;
        setItems(data);
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Gagal memuat antrean approval');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [status]);

  const handleDecide = async (id: number, action: 'approve' | 'reject') => {
    setFeedback(null);
    setError(null);
    const note = comments[id]?.trim();
    if (action === 'reject' && !note) {
      setError('Mohon isi alasan penolakan pada kolom catatan sebelum menolak pengajuan.');
      return;
    }

    try {
      await approvalApi.decide(
        id,
        action,
        note || (action === 'approve' ? 'Disetujui' : 'Ditolak')
      );
      setFeedback(
        action === 'approve'
          ? 'Approval berhasil disetujui dan status diperbarui.'
          : 'Approval telah ditolak beserta alasannya.'
      );
      await loadApprovals();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memproses keputusan');
    }
  };

  const canDecide = user?.role === 'hr_admin' || user?.role === 'manager';

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
            <CheckSquare className="w-5 h-5 text-indigo-600" />
            Pusat Approval Berjenjang
          </h1>
          <p className="text-sm text-slate-500">
            Alur persetujuan Manager → HR Admin untuk cuti, lembur, koreksi absensi, dan payroll.
          </p>
        </div>

        <div className="inline-flex bg-white border border-slate-200 rounded-xl p-1">
          {(['pending', 'approved', 'rejected', 'all'] as const).map((tab) => (
            <button
              key={tab}
              type="button"
              onClick={() => setStatus(tab)}
              className={`px-3 py-1.5 rounded-lg text-xs font-semibold capitalize cursor-pointer transition ${
                status === tab
                  ? 'bg-indigo-600 text-white'
                  : 'text-slate-600 hover:bg-slate-100'
              }`}
            >
              {tab}
            </button>
          ))}
        </div>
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

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {loading ? (
          <div className="col-span-2 bg-white rounded-2xl border border-slate-200 p-10 text-center text-slate-500 text-sm">
            Memuat daftar approval...
          </div>
        ) : items.length === 0 ? (
          <div className="col-span-2 bg-white rounded-2xl border border-slate-200 p-10 text-center text-slate-500 text-sm">
            Tidak ada item approval dengan status {status}.
          </div>
        ) : (
          items.map((ap) => (
            <div
              key={ap.id}
              className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs flex flex-col justify-between gap-4"
            >
              <div>
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <span className="inline-flex text-[11px] font-semibold uppercase px-2 py-0.5 rounded-md bg-indigo-50 text-indigo-700 mb-2">
                      Step {ap.step_order} ·{' '}
                      {ap.approver_role === 'manager' ? 'Manager' : 'HR Admin'}
                    </span>
                    <h3 className="font-bold text-slate-900">
                      {ap.requester || 'Pengajuan'}
                    </h3>
                    <p className="text-sm text-slate-600">{ap.title}</p>
                  </div>
                  <span
                    className={`px-2.5 py-0.5 rounded-full text-xs font-semibold capitalize ${
                      ap.status === 'approved'
                        ? 'bg-emerald-100 text-emerald-700'
                        : ap.status === 'rejected'
                        ? 'bg-rose-100 text-rose-700'
                        : 'bg-amber-100 text-amber-700'
                    }`}
                  >
                    {ap.status}
                  </span>
                </div>

                <div className="mt-3 text-xs text-slate-500 space-y-1">
                  <p>Departemen: {ap.department || '-'}</p>
                  <p>Detail: {ap.summary_info || '-'}</p>
                  <p>Diajukan: {formatDateID(ap.created_at)}</p>
                  {ap.comment && (
                    <p className="text-slate-700 font-medium pt-1">
                      Catatan: {ap.comment}
                    </p>
                  )}
                </div>
              </div>

              {canDecide && ap.status === 'pending' && (
                <div className="space-y-2.5 pt-3 border-t border-slate-100">
                  <input
                    type="text"
                    placeholder="Catatan / alasan (wajib jika menolak)..."
                    value={comments[ap.id] || ''}
                    onChange={(e) =>
                      setComments((prev) => ({ ...prev, [ap.id]: e.target.value }))
                    }
                    className="w-full px-3 py-2 rounded-xl border border-slate-200 text-xs"
                  />
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => handleDecide(ap.id, 'approve')}
                      className="flex-1 inline-flex items-center justify-center gap-1.5 bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold py-2 rounded-xl cursor-pointer"
                    >
                      <CheckCircle2 className="w-4 h-4" />
                      Approve
                    </button>
                    <button
                      type="button"
                      onClick={() => handleDecide(ap.id, 'reject')}
                      className="flex-1 inline-flex items-center justify-center gap-1.5 bg-rose-50 hover:bg-rose-100 text-rose-700 text-xs font-semibold py-2 rounded-xl cursor-pointer"
                    >
                      <XCircle className="w-4 h-4" />
                      Reject
                    </button>
                  </div>
                </div>
              )}
            </div>
          ))
        )}
      </div>
    </div>
  );
}
