'use client';

import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { authApi, TOKEN_STORAGE_KEY } from '@/lib/api';
import type { Employee, LeaveBalance, User } from '@/types/hris';

interface AuthContextValue {
  user: User | null;
  employee: Employee | null;
  leaveBalances: LeaveBalance[];
  loading: boolean;
  login: (email: string, password: string) => Promise<void>;
  logout: () => void;
  refreshMe: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | undefined>(undefined);

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [employee, setEmployee] = useState<Employee | null>(null);
  const [leaveBalances, setLeaveBalances] = useState<LeaveBalance[]>([]);
  const [loading, setLoading] = useState(true);

  const refreshMe = useCallback(async () => {
    const token =
      typeof window !== 'undefined' ? localStorage.getItem(TOKEN_STORAGE_KEY) : null;
    if (!token) {
      setUser(null);
      setEmployee(null);
      setLeaveBalances([]);
      setLoading(false);
      return;
    }

    try {
      const data = await authApi.me();
      setUser(data.user);
      setEmployee(data.employee);
      setLeaveBalances(data.leave_balances || []);
    } catch {
      localStorage.removeItem(TOKEN_STORAGE_KEY);
      setUser(null);
      setEmployee(null);
      setLeaveBalances([]);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    let active = true;
    const initAuth = async () => {
      await Promise.resolve();
      const token =
        typeof window !== 'undefined' ? localStorage.getItem(TOKEN_STORAGE_KEY) : null;
      if (!token) {
        if (active) {
          setUser(null);
          setEmployee(null);
          setLeaveBalances([]);
          setLoading(false);
        }
        return;
      }
      try {
        const data = await authApi.me();
        if (!active) return;
        setUser(data.user);
        setEmployee(data.employee);
        setLeaveBalances(data.leave_balances || []);
      } catch {
        localStorage.removeItem(TOKEN_STORAGE_KEY);
        if (!active) return;
        setUser(null);
        setEmployee(null);
        setLeaveBalances([]);
      } finally {
        if (active) setLoading(false);
      }
    };
    void initAuth();
    return () => {
      active = false;
    };
  }, []);

  const login = useCallback(async (email: string, password: string) => {
    const data = await authApi.login(email, password);
    localStorage.setItem(TOKEN_STORAGE_KEY, data.token);
    setUser(data.user);
    setEmployee(data.employee);
    try {
      const me = await authApi.me();
      setLeaveBalances(me.leave_balances || []);
    } catch {
      setLeaveBalances([]);
    }
  }, []);

  const logout = useCallback(() => {
    if (typeof window !== 'undefined' && localStorage.getItem(TOKEN_STORAGE_KEY)) {
      void authApi.logout().catch(() => {});
    }
    localStorage.removeItem(TOKEN_STORAGE_KEY);
    setUser(null);
    setEmployee(null);
    setLeaveBalances([]);
  }, []);

  return (
    <AuthContext.Provider
      value={{ user, employee, leaveBalances, loading, login, logout, refreshMe }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) {
    throw new Error('useAuth must be used inside AuthProvider');
  }
  return ctx;
}
