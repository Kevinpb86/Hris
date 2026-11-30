'use client';

import React, { useEffect, useState } from 'react';
import Image from 'next/image';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import {
  CalendarClock,
  CheckSquare,
  FileSpreadsheet,
  LayoutDashboard,
  LogOut,
  Megaphone,
  Menu,
  PlaneTakeoff,
  Receipt,
  ShieldAlert,
  UserCircle2,
  Users,
  X,
} from 'lucide-react';
import { useAuth } from '@/components/AuthProvider';
import { LoginView } from '@/components/LoginView';
import type { UserRole } from '@/types/hris';

const NAV_ITEMS: Array<{
  href: string;
  label: string;
  icon: React.ComponentType<{ className?: string }>;
  roles: UserRole[];
}> = [
  { href: '/', label: 'Dashboard', icon: LayoutDashboard, roles: ['hr_admin', 'manager'] },
  { href: '/employees', label: 'Karyawan', icon: Users, roles: ['hr_admin', 'manager'] },
  {
    href: '/attendance',
    label: 'Absensi',
    icon: CalendarClock,
    roles: ['hr_admin', 'manager', 'employee'],
  },
  {
    href: '/leaves',
    label: 'Pengajuan Cuti',
    icon: PlaneTakeoff,
    roles: ['hr_admin', 'manager', 'employee'],
  },
  {
    href: '/my-payslips',
    label: 'Slip Gaji Saya',
    icon: Receipt,
    roles: ['hr_admin', 'manager', 'employee'],
  },
  {
    href: '/announcements',
    label: 'Info & Hari Libur',
    icon: Megaphone,
    roles: ['hr_admin', 'manager', 'employee'],
  },
  {
    href: '/profile',
    label: 'Profil Saya',
    icon: UserCircle2,
    roles: ['hr_admin', 'manager', 'employee'],
  },
  { href: '/approvals', label: 'Approval', icon: CheckSquare, roles: ['hr_admin', 'manager'] },
  { href: '/payroll', label: 'Payroll', icon: FileSpreadsheet, roles: ['hr_admin', 'manager'] },
];

const ROLE_LABELS: Record<string, string> = {
  hr_admin: 'HR Admin',
  manager: 'Manager',
  employee: 'Employee',
};

export function AppShell({ children }: { children: React.ReactNode }) {
  const { user, employee, loading, logout } = useAuth();
  const pathname = usePathname();
  const router = useRouter();
  const [mobileOpen, setMobileOpen] = useState(false);

  useEffect(() => {
    if (!loading && user?.role === 'employee' && pathname === '/') {
      router.replace('/attendance');
    }
  }, [loading, user, pathname, router]);

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-slate-50">
        <div className="flex flex-col items-center gap-3">
          <div className="w-9 h-9 rounded-full border-4 border-indigo-600 border-t-transparent animate-spin" />
          <p className="text-sm text-slate-500 font-medium">Memuat sistem HRIS...</p>
        </div>
      </div>
    );
  }

  if (!user) {
    return <LoginView />;
  }

  const visibleNavItems = NAV_ITEMS.filter((item) => item.roles.includes(user.role));
  const homeHref = user.role === 'employee' ? '/attendance' : '/';
  const isRouteAllowed = visibleNavItems.some((item) => item.href === pathname);

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900 flex">
      {mobileOpen && (
        <div
          className="fixed inset-0 bg-slate-900/40 z-30 lg:hidden"
          onClick={() => setMobileOpen(false)}
        />
      )}

      <aside
        className={`fixed lg:static inset-y-0 left-0 z-40 w-64 bg-white border-r border-slate-200 flex flex-col transition-transform duration-200 ${
          mobileOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0'
        }`}
      >
        <div className="h-16 px-5 border-b border-slate-200 flex items-center justify-between">
          <Link href={homeHref} className="flex items-center gap-2.5">
            <div className="relative w-9 h-9 rounded-xl overflow-hidden border border-slate-200 shadow-xs shrink-0 bg-white">
              <Image
                src="/images/company-logo.jpg"
                alt="Logo HRIS"
                fill
                sizes="36px"
                className="object-cover"
              />
            </div>
            <div>
              <span className="font-bold text-slate-900 tracking-tight block leading-none">
                HRIS
              </span>
              <span className="text-[11px] text-slate-500 font-medium">
                {user.role === 'employee' ? 'Employee Self-Service' : 'People & Payroll'}
              </span>
            </div>
          </Link>
          <button
            type="button"
            onClick={() => setMobileOpen(false)}
            className="lg:hidden p-1.5 rounded-lg text-slate-500 hover:bg-slate-100"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <nav className="flex-1 p-3.5 space-y-1 overflow-y-auto">
          {visibleNavItems.map((item) => {
            const Icon = item.icon;
            const active = pathname === item.href;
            return (
              <Link
                key={item.href}
                href={item.href}
                onClick={() => setMobileOpen(false)}
                className={`flex items-center gap-3 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
                  active
                    ? 'bg-indigo-50 text-indigo-700'
                    : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900'
                }`}
              >
                <Icon className={`w-4 h-4 ${active ? 'text-indigo-600' : 'text-slate-400'}`} />
                <span>{item.label}</span>
              </Link>
            );
          })}
        </nav>

        <div className="p-4 border-t border-slate-200">
          <div className="bg-slate-50 rounded-xl p-3 border border-slate-200/70">
            <p className="text-sm font-semibold text-slate-900 truncate">
              {employee?.full_name || user.email}
            </p>
            <p className="text-xs text-slate-500 truncate">
              {employee?.position?.title || user.email}
            </p>
            <div className="mt-2 flex items-center justify-between">
              <span className="inline-flex items-center px-2 py-0.5 rounded-md text-[11px] font-semibold bg-indigo-100 text-indigo-700">
                {ROLE_LABELS[user.role] || user.role}
              </span>
              <button
                type="button"
                onClick={logout}
                className="inline-flex items-center gap-1 text-xs font-medium text-rose-600 hover:text-rose-700 cursor-pointer"
              >
                <LogOut className="w-3.5 h-3.5" />
                Keluar
              </button>
            </div>
          </div>
        </div>
      </aside>

      <div className="flex-1 flex flex-col min-w-0">
        <header className="h-16 bg-white border-b border-slate-200 px-4 lg:px-8 flex items-center justify-between sticky top-0 z-20">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => setMobileOpen(true)}
              className="lg:hidden p-2 rounded-lg text-slate-600 hover:bg-slate-100"
            >
              <Menu className="w-5 h-5" />
            </button>
            <div>
              <h2 className="text-sm font-semibold text-slate-800">
                {visibleNavItems.find((n) => n.href === pathname)?.label || 'HRIS Workspace'}
              </h2>
              <p className="text-xs text-slate-500 hidden sm:block">
                {new Date().toLocaleDateString('id-ID', {
                  weekday: 'long',
                  day: 'numeric',
                  month: 'long',
                  year: 'numeric',
                })}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-3">
            <div className="hidden sm:flex flex-col items-end">
              <span className="text-sm font-semibold text-slate-800">
                {employee?.full_name || user.email}
              </span>
              <span className="text-xs text-slate-500">
                {employee?.department?.name || ROLE_LABELS[user.role]}
              </span>
            </div>
            <div className="w-9 h-9 rounded-full bg-indigo-100 text-indigo-700 font-bold text-sm flex items-center justify-center">
              {(employee?.full_name || user.email).slice(0, 2).toUpperCase()}
            </div>
          </div>
        </header>

        <main className="flex-1 p-4 lg:p-8 max-w-7xl w-full mx-auto">
          {user.role === 'employee' && pathname === '/' ? (
            <div className="py-16 flex flex-col items-center gap-3 text-slate-500 text-sm">
              <div className="w-7 h-7 rounded-full border-4 border-indigo-600 border-t-transparent animate-spin" />
              <span>Mengarahkan ke halaman Absensi...</span>
            </div>
          ) : !isRouteAllowed ? (
            <div className="bg-white rounded-2xl border border-slate-200 p-8 max-w-lg mx-auto text-center space-y-4 mt-8 shadow-xs">
              <div className="w-12 h-12 rounded-2xl bg-amber-50 text-amber-600 flex items-center justify-center mx-auto">
                <ShieldAlert className="w-6 h-6" />
              </div>
              <div>
                <h3 className="text-lg font-bold text-slate-900">Akses Dibatasi</h3>
                <p className="text-sm text-slate-500 mt-1">
                  Akun dengan role <strong>Employee</strong> hanya memiliki akses ke menu{' '}
                  <strong>Absensi</strong> dan <strong>Pengajuan Cuti</strong>.
                </p>
              </div>
              <div className="flex items-center justify-center gap-2.5 pt-2">
                <Link
                  href="/attendance"
                  className="bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold px-4 py-2 rounded-xl"
                >
                  Ke Halaman Absensi
                </Link>
                <Link
                  href="/leaves"
                  className="bg-slate-100 hover:bg-slate-200 text-slate-800 text-sm font-semibold px-4 py-2 rounded-xl"
                >
                  Ajukan Cuti
                </Link>
              </div>
            </div>
          ) : (
            children
          )}
        </main>
      </div>
    </div>
  );
}
