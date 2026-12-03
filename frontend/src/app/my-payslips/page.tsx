'use client';

import React, { useEffect, useState } from 'react';
import { Download, Printer, Receipt, X } from 'lucide-react';
import { formatDateID, formatIDR, payrollApi } from '@/lib/api';
import type { Payroll } from '@/types/hris';

export default function MyPayslipsPage() {
  const [payslips, setPayslips] = useState<Payroll[]>([]);
  const [selected, setSelected] = useState<Payroll | null>(null);
  const [loading, setLoading] = useState(true);
  const [downloadingPdf, setDownloadingPdf] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    payrollApi
      .my()
      .then((data) => {
        if (!active) return;
        setPayslips(data);
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Gagal memuat slip gaji pribadi');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
          <Receipt className="w-5 h-5 text-indigo-600" />
          Slip Gaji Pribadi
        </h1>
        <p className="text-sm text-slate-500">
          Lihat dan cetak rincian slip gaji bulanan pribadi Anda secara aman.
        </p>
      </div>

      {error && (
        <div className="rounded-xl bg-rose-50 border border-rose-200 text-rose-800 px-4 py-3 text-sm">
          {error}
        </div>
      )}

      {loading ? (
        <div className="bg-white rounded-2xl border border-slate-200 p-10 text-center text-slate-500 text-sm">
          Memuat slip gaji...
        </div>
      ) : payslips.length === 0 ? (
        <div className="bg-white rounded-2xl border border-slate-200 p-10 text-center text-slate-500 text-sm">
          Belum ada slip gaji yang disetujui atau dibayarkan.
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {payslips.map((pr) => (
            <div
              key={pr.id}
              className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-4"
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="font-bold text-slate-900">
                    {pr.payroll_period?.period_name || `Periode #${pr.payroll_period_id}`}
                  </h3>
                  <p className="text-xs text-slate-500 mt-0.5">
                    Tanggal bayar: {formatDateID(pr.payroll_period?.pay_date)}
                  </p>
                </div>
                <span
                  className={`px-2.5 py-0.5 rounded-full text-[11px] font-semibold uppercase ${
                    pr.status === 'paid'
                      ? 'bg-emerald-100 text-emerald-700'
                      : 'bg-indigo-100 text-indigo-700'
                  }`}
                >
                  {pr.status}
                </span>
              </div>

              <div>
                <p className="text-xs text-slate-500">Take Home Pay</p>
                <p className="text-2xl font-bold text-indigo-600 mt-0.5">
                  {formatIDR(pr.net_salary)}
                </p>
              </div>

              <div className="text-xs text-slate-600 space-y-1 border-t border-slate-100 pt-3">
                <div className="flex justify-between">
                  <span>Gaji Pokok</span>
                  <span className="font-semibold">{formatIDR(pr.base_salary)}</span>
                </div>
                <div className="flex justify-between">
                  <span>Tunjangan & Lembur</span>
                  <span className="font-semibold text-emerald-700">
                    +{formatIDR(pr.total_allowances + pr.overtime_pay)}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span>Potongan (BPJS & PPh21)</span>
                  <span className="font-semibold text-rose-700">
                    -{formatIDR(pr.total_deductions)}
                  </span>
                </div>
              </div>

              <button
                type="button"
                onClick={() => setSelected(pr)}
                className="w-full inline-flex items-center justify-center gap-1.5 bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-semibold py-2.5 rounded-xl cursor-pointer"
              >
                <Printer className="w-4 h-4" />
                Lihat Rincian & Cetak Slip
              </button>
            </div>
          ))}
        </div>
      )}

      {selected && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl space-y-4">
            <div className="flex items-center justify-between border-b border-slate-200 pb-3">
              <div>
                <h3 className="font-bold text-slate-900">Rincian Slip Gaji</h3>
                <p className="text-xs text-slate-500">
                  {selected.payroll_period?.period_name}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setSelected(null)}
                className="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-2 text-sm">
              {(selected.items && selected.items.length > 0
                ? selected.items
                : [
                    {
                      id: 1,
                      component_name: 'Gaji Pokok',
                      component_type: 'earning',
                      amount: selected.base_salary,
                    },
                    {
                      id: 2,
                      component_name: 'Tunjangan Tetap',
                      component_type: 'earning',
                      amount: selected.total_allowances,
                    },
                    {
                      id: 3,
                      component_name: 'Lembur',
                      component_type: 'earning',
                      amount: selected.overtime_pay,
                    },
                    {
                      id: 4,
                      component_name: 'BPJS',
                      component_type: 'deduction',
                      amount: selected.bpjs_deduction,
                    },
                    {
                      id: 5,
                      component_name: 'Estimasi PPh 21',
                      component_type: 'deduction',
                      amount: selected.tax_pph21,
                    },
                  ]
              ).map((item) => (
                <div key={item.id} className="flex justify-between">
                  <span className="text-slate-600">{item.component_name}</span>
                  <span
                    className={`font-medium ${
                      item.component_type === 'deduction'
                        ? 'text-rose-700'
                        : 'text-slate-900'
                    }`}
                  >
                    {item.component_type === 'deduction' ? '-' : ''}
                    {formatIDR(item.amount)}
                  </span>
                </div>
              ))}
              <div className="flex justify-between border-t border-slate-200 pt-3 text-base font-bold text-slate-900">
                <span>Take Home Pay</span>
                <span className="text-indigo-600">{formatIDR(selected.net_salary)}</span>
              </div>
            </div>

            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                disabled={downloadingPdf}
                onClick={async () => {
                  setDownloadingPdf(true);
                  setError(null);
                  try {
                    const code = selected.payroll_period?.period_code || String(selected.id);
                    await payrollApi.downloadPdf(selected.id, `slip-gaji-${code}.pdf`);
                  } catch (err) {
                    setError(
                      err instanceof Error ? err.message : 'Gagal mengunduh PDF slip gaji'
                    );
                  } finally {
                    setDownloadingPdf(false);
                  }
                }}
                className="inline-flex items-center gap-1.5 bg-white border border-slate-300 hover:bg-slate-50 text-slate-700 text-xs font-semibold px-4 py-2 rounded-xl cursor-pointer disabled:opacity-60"
              >
                <Download className="w-4 h-4 text-indigo-600" />
                {downloadingPdf ? 'Menyiapkan PDF...' : 'Unduh PDF'}
              </button>
              <button
                type="button"
                onClick={() => window.print()}
                className="inline-flex items-center gap-1.5 bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-semibold px-4 py-2 rounded-xl cursor-pointer"
              >
                <Printer className="w-4 h-4" />
                Cetak PDF
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
