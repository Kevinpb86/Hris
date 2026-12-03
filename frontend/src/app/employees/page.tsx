'use client';

import React, { useCallback, useEffect, useState } from 'react';
import { Pencil, Plus, Search, Users, X } from 'lucide-react';
import { employeeApi, formatDateID, formatIDR } from '@/lib/api';
import { useAuth } from '@/components/AuthProvider';
import type { Department, Employee, Position } from '@/types/hris';

const createEmptyEmployeeForm = () => ({
  employee_code: '',
  full_name: '',
  email: '',
  phone: '',
  department_id: '',
  position_id: '',
  employment_status: 'permanent',
  join_date: new Date().toISOString().slice(0, 10),
  base_salary: '10000000',
  create_user_login: true,
  role: 'employee',
  bank_name: '',
  bank_account_number: '',
  npwp: '',
  bpjs_kesehatan_no: '',
  bpjs_ketenagakerjaan_no: '',
});

export default function EmployeesPage() {
  const { user } = useAuth();
  const [employees, setEmployees] = useState<Employee[]>([]);
  const [departments, setDepartments] = useState<Department[]>([]);
  const [positions, setPositions] = useState<Position[]>([]);
  const [search, setSearch] = useState('');
  const [departmentFilter, setDepartmentFilter] = useState('');
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [editingEmployee, setEditingEmployee] = useState<Employee | null>(null);
  const [error, setError] = useState<string | null>(null);

  const [form, setForm] = useState(createEmptyEmployeeForm);

  const loadAll = useCallback(async () => {
    setLoading(true);
    try {
      const [empRes, deptRes, posRes] = await Promise.all([
        employeeApi.list({ search, department_id: departmentFilter }),
        employeeApi.departments(),
        employeeApi.positions(),
      ]);
      setEmployees(empRes.items);
      setDepartments(deptRes);
      setPositions(posRes);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat data karyawan');
    } finally {
      setLoading(false);
    }
  }, [search, departmentFilter]);

  useEffect(() => {
    let active = true;
    Promise.all([
      employeeApi.list({ search, department_id: departmentFilter }),
      employeeApi.departments(),
      employeeApi.positions(),
    ])
      .then(([empRes, deptRes, posRes]) => {
        if (!active) return;
        setEmployees(empRes.items);
        setDepartments(deptRes);
        setPositions(posRes);
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Gagal memuat data karyawan');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [search, departmentFilter]);

  const openCreateModal = () => {
    setEditingEmployee(null);
    setError(null);
    setForm(createEmptyEmployeeForm());
    setShowModal(true);
  };

  const openEditModal = (emp: Employee) => {
    setEditingEmployee(emp);
    setError(null);
    setForm({
      employee_code: emp.employee_code || '',
      full_name: emp.full_name || '',
      email: emp.email || '',
      phone: emp.phone || '',
      department_id: emp.department_id ? String(emp.department_id) : '',
      position_id: emp.position_id ? String(emp.position_id) : '',
      employment_status: emp.employment_status || 'permanent',
      join_date: emp.join_date ? emp.join_date.slice(0, 10) : new Date().toISOString().slice(0, 10),
      base_salary: String(emp.base_salary ?? 0),
      create_user_login: false,
      role: 'employee',
      bank_name: emp.bank_name || '',
      bank_account_number: emp.bank_account_number || '',
      npwp: emp.npwp || '',
      bpjs_kesehatan_no: emp.bpjs_kesehatan_no || '',
      bpjs_ketenagakerjaan_no: emp.bpjs_ketenagakerjaan_no || '',
    });
    setShowModal(true);
  };

  const handleSubmitEmployee = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    try {
      const basePayload = {
        full_name: form.full_name,
        email: form.email,
        phone: form.phone,
        department_id: Number(form.department_id),
        position_id: Number(form.position_id),
        employment_status: form.employment_status,
        join_date: form.join_date,
        base_salary: Number(form.base_salary),
        bank_name: form.bank_name,
        bank_account_number: form.bank_account_number,
        npwp: form.npwp,
        bpjs_kesehatan_no: form.bpjs_kesehatan_no,
        bpjs_ketenagakerjaan_no: form.bpjs_ketenagakerjaan_no,
      };
      if (editingEmployee) {
        await employeeApi.update(editingEmployee.id, {
          ...basePayload,
          employee_code: form.employee_code,
        });
      } else {
        await employeeApi.create({
          ...basePayload,
          employee_code: form.employee_code,
          create_user_login: form.create_user_login,
          role: form.role,
        });
      }
      setShowModal(false);
      setEditingEmployee(null);
      setForm(createEmptyEmployeeForm());
      await loadAll();
    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : editingEmployee
            ? 'Gagal memperbarui karyawan'
            : 'Gagal menambah karyawan'
      );
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
            <Users className="w-5 h-5 text-indigo-600" />
            Manajemen Karyawan
          </h1>
          <p className="text-sm text-slate-500">
            Kelola profil karyawan, departemen, jabatan, dan status kepegawaian.
          </p>
        </div>

        {user?.role === 'hr_admin' && (
          <button
            type="button"
            onClick={openCreateModal}
            className="inline-flex items-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold px-4 py-2.5 rounded-xl transition cursor-pointer"
          >
            <Plus className="w-4 h-4" />
            Tambah Karyawan
          </button>
        )}
      </div>

      {error && (
        <div className="rounded-xl bg-rose-50 border border-rose-200 text-rose-700 px-4 py-3 text-sm">
          {error}
        </div>
      )}

      {/* Filter Bar */}
      <div className="bg-white rounded-2xl border border-slate-200 p-4 flex flex-col sm:flex-row gap-3">
        <div className="relative flex-1">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Cari nama, kode karyawan, atau email..."
            className="w-full pl-10 pr-4 py-2 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
          />
        </div>
        <select
          value={departmentFilter}
          onChange={(e) => setDepartmentFilter(e.target.value)}
          className="px-3.5 py-2 rounded-xl border border-slate-300 text-sm bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
        >
          <option value="">Semua Departemen</option>
          {departments.map((d) => (
            <option key={d.id} value={String(d.id)}>
              {d.name}
            </option>
          ))}
        </select>
      </div>

      {/* Directory Table */}
      <div className="bg-white rounded-2xl border border-slate-200 overflow-hidden shadow-xs">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-slate-50 border-b border-slate-200 text-left text-xs text-slate-500 uppercase">
              <tr>
                <th className="px-5 py-3.5 font-semibold">Kode</th>
                <th className="px-5 py-3.5 font-semibold">Karyawan</th>
                <th className="px-5 py-3.5 font-semibold">Departemen & Jabatan</th>
                <th className="px-5 py-3.5 font-semibold">Status</th>
                <th className="px-5 py-3.5 font-semibold">Tanggal Masuk</th>
                <th className="px-5 py-3.5 font-semibold text-right">Gaji Pokok</th>
                {user?.role === 'hr_admin' && (
                  <th className="px-5 py-3.5 font-semibold text-right">Aksi</th>
                )}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {loading ? (
                <tr>
                  <td
                    colSpan={user?.role === 'hr_admin' ? 7 : 6}
                    className="px-5 py-10 text-center text-slate-500"
                  >
                    Memuat data karyawan...
                  </td>
                </tr>
              ) : employees.length === 0 ? (
                <tr>
                  <td
                    colSpan={user?.role === 'hr_admin' ? 7 : 6}
                    className="px-5 py-10 text-center text-slate-500"
                  >
                    Tidak ada karyawan yang cocok.
                  </td>
                </tr>
              ) : (
                employees.map((emp) => (
                  <tr key={emp.id} className="hover:bg-slate-50/70">
                    <td className="px-5 py-3.5 font-mono text-xs font-semibold text-indigo-600">
                      {emp.employee_code}
                    </td>
                    <td className="px-5 py-3.5">
                      <p className="font-semibold text-slate-900">{emp.full_name}</p>
                      <p className="text-xs text-slate-500">{emp.email}</p>
                    </td>
                    <td className="px-5 py-3.5">
                      <p className="font-medium text-slate-800">
                        {emp.department?.name || '-'}
                      </p>
                      <p className="text-xs text-slate-500">{emp.position?.title || '-'}</p>
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="inline-flex px-2.5 py-0.5 rounded-full text-xs font-semibold bg-indigo-50 text-indigo-700 capitalize">
                        {emp.employment_status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5 text-slate-600">
                      {formatDateID(emp.join_date)}
                    </td>
                    <td className="px-5 py-3.5 text-right font-semibold text-slate-900">
                      {formatIDR(emp.base_salary)}
                    </td>
                    {user?.role === 'hr_admin' && (
                      <td className="px-5 py-3.5 text-right">
                        <button
                          type="button"
                          onClick={() => openEditModal(emp)}
                          className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg border border-slate-200 text-xs font-semibold text-slate-700 hover:bg-slate-100 cursor-pointer"
                        >
                          <Pencil className="w-3.5 h-3.5 text-indigo-600" />
                          Edit
                        </button>
                      </td>
                    )}
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Create Employee Modal */}
      {showModal && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-lg w-full p-6 shadow-xl space-y-4 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between">
              <h3 className="text-lg font-bold text-slate-900">
                {editingEmployee ? 'Edit Data Karyawan' : 'Tambah Karyawan Baru'}
              </h3>
              <button
                type="button"
                onClick={() => {
                  setShowModal(false);
                  setEditingEmployee(null);
                }}
                className="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <form onSubmit={handleSubmitEmployee} className="space-y-3.5">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Kode Karyawan
                  </label>
                  <input
                    required
                    placeholder="EMP-009"
                    value={form.employee_code}
                    onChange={(e) => setForm({ ...form, employee_code: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Tanggal Masuk
                  </label>
                  <input
                    type="date"
                    required
                    value={form.join_date}
                    onChange={(e) => setForm({ ...form, join_date: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Nama Lengkap
                </label>
                <input
                  required
                  value={form.full_name}
                  onChange={(e) => setForm({ ...form, full_name: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Email
                  </label>
                  <input
                    type="email"
                    required
                    value={form.email}
                    onChange={(e) => setForm({ ...form, email: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Gaji Pokok (IDR)
                  </label>
                  <input
                    type="number"
                    required
                    min={0}
                    value={form.base_salary}
                    onChange={(e) => setForm({ ...form, base_salary: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Departemen
                  </label>
                  <select
                    required
                    value={form.department_id}
                    onChange={(e) => setForm({ ...form, department_id: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white"
                  >
                    <option value="">Pilih Departemen</option>
                    {departments.map((d) => (
                      <option key={d.id} value={String(d.id)}>
                        {d.name}
                      </option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Jabatan
                  </label>
                  <select
                    required
                    value={form.position_id}
                    onChange={(e) => setForm({ ...form, position_id: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white"
                  >
                    <option value="">Pilih Jabatan</option>
                    {positions.map((p) => (
                      <option key={p.id} value={String(p.id)}>
                        {p.title}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Status Kerja
                  </label>
                  <select
                    value={form.employment_status}
                    onChange={(e) =>
                      setForm({ ...form, employment_status: e.target.value })
                    }
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white"
                  >
                    <option value="permanent">Permanent</option>
                    <option value="contract">Contract</option>
                    <option value="probation">Probation</option>
                    <option value="intern">Intern</option>
                  </select>
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Role Login
                  </label>
                  <select
                    disabled={Boolean(editingEmployee)}
                    value={form.role}
                    onChange={(e) => setForm({ ...form, role: e.target.value })}
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white disabled:bg-slate-100 disabled:text-slate-500"
                  >
                    <option value="employee">Employee</option>
                    <option value="manager">Manager</option>
                    <option value="hr_admin">HR Admin</option>
                  </select>
                </div>
              </div>

              <div className="border-t border-slate-100 pt-3 space-y-3">
                <p className="text-xs font-bold uppercase tracking-wide text-slate-500">
                  Data Rekening, Pajak & BPJS (Opsional)
                </p>
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">
                      Nama Bank
                    </label>
                    <input
                      placeholder="Bank Mandiri / BCA"
                      value={form.bank_name}
                      onChange={(e) => setForm({ ...form, bank_name: e.target.value })}
                      className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">
                      No. Rekening
                    </label>
                    <input
                      placeholder="132000..."
                      value={form.bank_account_number}
                      onChange={(e) =>
                        setForm({ ...form, bank_account_number: e.target.value })
                      }
                      className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                    />
                  </div>
                </div>
                <div className="grid grid-cols-3 gap-3">
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">
                      NPWP
                    </label>
                    <input
                      placeholder="12.345.678..."
                      value={form.npwp}
                      onChange={(e) => setForm({ ...form, npwp: e.target.value })}
                      className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">
                      BPJS Kesehatan
                    </label>
                    <input
                      value={form.bpjs_kesehatan_no}
                      onChange={(e) =>
                        setForm({ ...form, bpjs_kesehatan_no: e.target.value })
                      }
                      className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-slate-600 mb-1">
                      BPJS Ketenagakerjaan
                    </label>
                    <input
                      value={form.bpjs_ketenagakerjaan_no}
                      onChange={(e) =>
                        setForm({ ...form, bpjs_ketenagakerjaan_no: e.target.value })
                      }
                      className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                    />
                  </div>
                </div>
              </div>

              <div className="flex justify-end gap-2 pt-3">
                <button
                  type="button"
                  onClick={() => {
                    setShowModal(false);
                    setEditingEmployee(null);
                  }}
                  className="px-4 py-2 rounded-xl border border-slate-300 text-sm font-semibold text-slate-700"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold cursor-pointer"
                >
                  {editingEmployee ? 'Simpan Perubahan' : 'Simpan Karyawan'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
