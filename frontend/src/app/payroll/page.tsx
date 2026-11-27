'use client';

import React, { useCallback, useEffect, useState } from 'react';
import { CheckCircle2, FileSpreadsheet, Plus, Printer, X } from 'lucide-react';
import { formatDateID, formatIDR, payrollApi } from '@/lib/api';
import { useAuth } from '@/components/AuthProvider';
import type { Payroll, PayrollPeriodSummary } from '@/types/hris';

export default function PayrollPage() {
  const { user } = useAuth();
  const [periods, setPeriods] = useState<PayrollPeriodSummary[]>([]);
  const [selectedPeriod, setSelectedPeriod] = useState<PayrollPeriodSummary | null>(null);
  const [payrolls, setPayrolls] = useState<Payroll[]>([]);
  const [slipPayroll, setSlipPayroll] = useState<Payroll | null>(null);
  const [showGenModal, setShowGenModal] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  const [genForm, setGenForm] = useState({
    period_code: '2026-12',
    period_name: 'December 2026',
    start_date: '2026-12-01',
    end_date: '2026-12-31',
    pay_date: '2026-12-25',
  });

  const loadPeriodDetail = useCallback(async (period: PayrollPeriodSummary) => {
    setSelectedPeriod(period);
    try {
      const rows = await payrollApi.periodPayrolls(period.id);
      setPayrolls(rows);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat detail payroll');
    }
  }, []);

  const loadPeriods = useCallback(async () => {
    try {
      const data = await payrollApi.periods();
      setPeriods(data);
      if (data.length > 0) {
        await loadPeriodDetail(data[0]);
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat periode payroll');
    }
  }, [loadPeriodDetail]);

  useEffect(() => {
    let active = true;
    payrollApi
      .periods()
      .then(async (data) => {
        if (!active) return;
        setPeriods(data);
        if (data.length > 0) {
          setSelectedPeriod(data[0]);
          const rows = await payrollApi.periodPayrolls(data[0].id);
          if (active) setPayrolls(rows);
        }
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Gagal memuat periode payroll');
      });
    return () => {
      active = false;
    };
  }, []);

  const handleGenerate = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    try {
      await payrollApi.generate(genForm);
      setShowGenModal(false);
      setSuccess('Payroll periode baru berhasil di-generate.');
      await loadPeriods();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal generate payroll');
    }
  };

  const handleStatusChange = async (periodId: number, status: 'approved' | 'paid') => {
    setError(null);
    setSuccess(null);
    try {
      await payrollApi.updateStatus(periodId, status);
      setSuccess(`Status payroll diperbarui menjadi ${status}.`);
      await loadPeriods();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memperbarui status');
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
            <FileSpreadsheet className="w-5 h-5 text-indigo-600" />
            Payroll & Slip Gaji
          </h1>
          <p className="text-sm text-slate-500">
            Kalkulasi gaji pokok, tunjangan, lembur, BPJS, PPh 21, dan pencairan gaji bulanan.
          </p>
        </div>

        {user?.role === 'hr_admin' && (
          <button
            type="button"
            onClick={() => setShowGenModal(true)}
            className="inline-flex items-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold px-4 py-2.5 rounded-xl cursor-pointer"
          >
            <Plus className="w-4 h-4" />
            Generate Payroll
          </button>
        )}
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

      {/* Period Selector */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        {periods.map((p) => {
          const active = selectedPeriod?.id === p.id;
          return (
            <button
              key={p.id}
              type="button"
              onClick={() => loadPeriodDetail(p)}
              className={`text-left bg-white rounded-2xl border p-5 transition cursor-pointer ${
                active
                  ? 'border-indigo-600 ring-2 ring-indigo-100'
                  : 'border-slate-200 hover:border-slate-300'
              }`}
            >
              <div className="flex items-center justify-between">
                <span className="font-bold text-slate-900">{p.period_name}</span>
                <span className="px-2.5 py-0.5 rounded-full text-[11px] font-semibold uppercase bg-indigo-50 text-indigo-700">
                  {p.status}
                </span>
              </div>
              <p className="text-xl font-bold text-indigo-600 mt-2">
                {formatIDR(p.total_net)}
              </p>
              <p className="text-xs text-slate-500 mt-1">
                {p.employee_count} karyawan · Pay date {formatDateID(p.pay_date)}
              </p>
            </button>
          );
        })}
      </div>

      {/* Selected Period Breakdown */}
      {selectedPeriod && (
        <div className="bg-white rounded-2xl border border-slate-200 overflow-hidden shadow-xs">
          <div className="p-5 border-b border-slate-200 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
            <div>
              <h3 className="font-bold text-slate-900">
                Rincian Payroll — {selectedPeriod.period_name}
              </h3>
              <p className="text-xs text-slate-500">
                Total Gross: {formatIDR(selectedPeriod.total_gross)} · Total Net:{' '}
                {formatIDR(selectedPeriod.total_net)}
              </p>
            </div>
            {user?.role === 'hr_admin' && (
              <div className="flex items-center gap-2">
                {selectedPeriod.status === 'pending_approval' && (
                  <button
                    type="button"
                    onClick={() => handleStatusChange(selectedPeriod.id, 'approved')}
                    className="inline-flex items-center gap-1.5 bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold px-3.5 py-2 rounded-xl cursor-pointer"
                  >
                    <CheckCircle2 className="w-4 h-4" />
                    Approve Payroll
                  </button>
                )}
                {selectedPeriod.status === 'approved' && (
                  <button
                    type="button"
                    onClick={() => handleStatusChange(selectedPeriod.id, 'paid')}
                    className="inline-flex items-center gap-1.5 bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-semibold px-3.5 py-2 rounded-xl cursor-pointer"
                  >
                    Tandai Sudah Dibayar
                  </button>
                )}
              </div>
            )}
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-left text-xs text-slate-500 uppercase">
                <tr>
                  <th className="px-5 py-3 font-semibold">Karyawan</th>
                  <th className="px-5 py-3 font-semibold text-right">Gaji Pokok</th>
                  <th className="px-5 py-3 font-semibold text-right">Tunjangan & OT</th>
                  <th className="px-5 py-3 font-semibold text-right">BPJS & PPh21</th>
                  <th className="px-5 py-3 font-semibold text-right">Take Home Pay</th>
                  <th className="px-5 py-3 font-semibold text-center">Slip</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {payrolls.map((pr) => (
                  <tr key={pr.id} className="hover:bg-slate-50/70">
                    <td className="px-5 py-3.5">
                      <p className="font-semibold text-slate-900">
                        {pr.employee?.full_name || `#${pr.employee_id}`}
                      </p>
                      <p className="text-xs text-slate-500">
                        {pr.employee?.department?.name || '-'} · Hadir {pr.present_days} hari
                      </p>
                    </td>
                    <td className="px-5 py-3.5 text-right text-slate-700">
                      {formatIDR(pr.base_salary)}
                    </td>
                    <td className="px-5 py-3.5 text-right text-emerald-700">
                      +{formatIDR(pr.total_allowances + pr.overtime_pay)}
                    </td>
                    <td className="px-5 py-3.5 text-right text-rose-700">
                      -{formatIDR(pr.total_deductions)}
                    </td>
                    <td className="px-5 py-3.5 text-right font-bold text-slate-900">
                      {formatIDR(pr.net_salary)}
                    </td>
                    <td className="px-5 py-3.5 text-center">
                      <button
                        type="button"
                        onClick={() => setSlipPayroll(pr)}
                        className="inline-flex items-center gap-1 text-xs font-semibold text-indigo-600 hover:text-indigo-700 cursor-pointer"
                      >
                        <Printer className="w-3.5 h-3.5" />
                        Slip
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Generate Payroll Modal */}
      {showGenModal && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl space-y-4">
            <div className="flex items-center justify-between">
              <h3 className="text-lg font-bold text-slate-900">Generate Periode Payroll</h3>
              <button
                type="button"
                onClick={() => setShowGenModal(false)}
                className="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100"
              >
                <X className="w-5 h-5" />
              </button>
            </div>
            <form onSubmit={handleGenerate} className="space-y-3.5">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Kode Periode
                  </label>
                  <input
                    required
                    value={genForm.period_code}
                    onChange={(e) => setGenForm({ ...genForm, period_code: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Nama Periode
                  </label>
                  <input
                    required
                    value={genForm.period_name}
                    onChange={(e) => setGenForm({ ...genForm, period_name: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Mulai
                  </label>
                  <input
                    type="date"
                    required
                    value={genForm.start_date}
                    onChange={(e) => setGenForm({ ...genForm, start_date: e.target.value })}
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
                    value={genForm.end_date}
                    onChange={(e) => setGenForm({ ...genForm, end_date: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Tanggal Pembayaran
                </label>
                <input
                  type="date"
                  required
                  value={genForm.pay_date}
                  onChange={(e) => setGenForm({ ...genForm, pay_date: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>
              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowGenModal(false)}
                  className="px-4 py-2 rounded-xl border border-slate-300 text-sm font-semibold"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold cursor-pointer"
                >
                  Hitung & Simpan
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Payslip Modal */}
      {slipPayroll && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl space-y-4">
            <div className="flex items-center justify-between border-b border-slate-200 pb-3">
              <div>
                <h3 className="font-bold text-slate-900">Slip Gaji Karyawan</h3>
                <p className="text-xs text-slate-500">
                  {selectedPeriod?.period_name} · {slipPayroll.employee?.full_name}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setSlipPayroll(null)}
                className="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-2 text-sm">
              <div className="flex justify-between">
                <span className="text-slate-600">Gaji Pokok</span>
                <span className="font-medium">{formatIDR(slipPayroll.base_salary)}</span>
              </div>
              <div className="flex justify-between">
                <span className="text-slate-600">Tunjangan Tetap</span>
                <span className="font-medium text-emerald-700">
                  +{formatIDR(slipPayroll.total_allowances)}
                </span>
              </div>
              <div className="flex justify-between">
                <span className="text-slate-600">Lembur</span>
                <span className="font-medium text-emerald-700">
                  +{formatIDR(slipPayroll.overtime_pay)}
                </span>
              </div>
              <div className="flex justify-between border-t border-slate-100 pt-2">
                <span className="text-slate-600">Potongan BPJS</span>
                <span className="font-medium text-rose-700">
                  -{formatIDR(slipPayroll.bpjs_deduction)}
                </span>
              </div>
              <div className="flex justify-between">
                <span className="text-slate-600">Estimasi PPh 21</span>
                <span className="font-medium text-rose-700">
                  -{formatIDR(slipPayroll.tax_pph21)}
                </span>
              </div>
              <div className="flex justify-between border-t border-slate-200 pt-3 text-base font-bold text-slate-900">
                <span>Take Home Pay</span>
                <span className="text-indigo-600">{formatIDR(slipPayroll.net_salary)}</span>
              </div>
            </div>

            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => window.print()}
                className="inline-flex items-center gap-1.5 bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-semibold px-4 py-2 rounded-xl cursor-pointer"
              >
                <Printer className="w-4 h-4" />
                Cetak Slip
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
