import type {
  Attendance,
  DashboardSummary,
  Department,
  Employee,
  EnrichedApproval,
  LeaveBalance,
  LeaveRequest,
  LeaveType,
  OfficeLocation,
  Payroll,
  PayrollPeriodSummary,
  Position,
  User,
} from '@/types/hris';

const API_BASE = process.env.NEXT_PUBLIC_API_URL || 'http://localhost:8080/api/v1';

export const TOKEN_STORAGE_KEY = 'hris_access_token';

interface ApiEnvelope<T> {
  success: boolean;
  message: string;
  data: T;
}

export async function apiFetch<T>(
  path: string,
  options: RequestInit = {}
): Promise<T> {
  const token =
    typeof window !== 'undefined' ? localStorage.getItem(TOKEN_STORAGE_KEY) : null;

  const headers = new Headers(options.headers);
  if (!headers.has('Content-Type') && options.body) {
    headers.set('Content-Type', 'application/json');
  }
  if (token) {
    headers.set('Authorization', `Bearer ${token}`);
  }

  const res = await fetch(`${API_BASE}${path}`, {
    ...options,
    headers,
    cache: 'no-store',
  });

  const json = (await res.json().catch(() => ({}))) as Partial<ApiEnvelope<T>>;
  if (!res.ok || json.success === false) {
    throw new Error(json.message || `Request gagal (${res.status})`);
  }
  return json.data as T;
}

export const authApi = {
  login: (email: string, password: string) =>
    apiFetch<{ token: string; user: User; employee: Employee | null }>('/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email, password }),
    }),
  me: () =>
    apiFetch<{ user: User; employee: Employee | null; leave_balances: LeaveBalance[] }>(
      '/auth/me'
    ),
};

export const dashboardApi = {
  summary: () => apiFetch<DashboardSummary>('/dashboard/summary'),
};

export const employeeApi = {
  list: (params?: { search?: string; department_id?: string; status?: string }) => {
    const qs = new URLSearchParams();
    if (params?.search) qs.set('search', params.search);
    if (params?.department_id) qs.set('department_id', params.department_id);
    if (params?.status) qs.set('status', params.status);
    const suffix = qs.toString() ? `?${qs.toString()}` : '';
    return apiFetch<{
      items: Employee[];
      meta: { page: number; limit: number; total: number };
    }>(`/employees${suffix}`);
  },
  create: (payload: Record<string, unknown>) =>
    apiFetch<Employee>('/employees', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  departments: () => apiFetch<Department[]>('/departments'),
  positions: () => apiFetch<Position[]>('/positions'),
};

export const attendanceApi = {
  list: (params?: { date?: string; status?: string }) => {
    const qs = new URLSearchParams();
    if (params?.date) qs.set('date', params.date);
    if (params?.status) qs.set('status', params.status);
    const suffix = qs.toString() ? `?${qs.toString()}` : '';
    return apiFetch<Attendance[]>(`/attendances${suffix}`);
  },
  getOfficeLocation: () =>
    apiFetch<OfficeLocation>('/attendances/office-location'),
  updateOfficeLocation: (payload: {
    name: string;
    address?: string;
    latitude: number;
    longitude: number;
    radius_meters: number;
    enforce_geofence: boolean;
  }) =>
    apiFetch<OfficeLocation>('/attendances/office-location', {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),
  clockIn: (payload?: { lat?: number; lng?: number; notes?: string }) =>
    apiFetch<Attendance>('/attendances/clock-in', {
      method: 'POST',
      body: JSON.stringify({
        lat: payload?.lat ?? null,
        lng: payload?.lng ?? null,
        notes: payload?.notes ?? null,
      }),
    }),
  clockOut: () =>
    apiFetch<Attendance>('/attendances/clock-out', {
      method: 'POST',
    }),
};

export const leaveApi = {
  types: () => apiFetch<LeaveType[]>('/leaves/types'),
  balances: () => apiFetch<LeaveBalance[]>('/leaves/balances'),
  list: (status?: string) =>
    apiFetch<LeaveRequest[]>(status ? `/leaves?status=${encodeURIComponent(status)}` : '/leaves'),
  create: (payload: {
    leave_type_id: number;
    start_date: string;
    end_date: string;
    reason: string;
  }) =>
    apiFetch<LeaveRequest>('/leaves', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
};

export const approvalApi = {
  list: (status = 'pending') =>
    apiFetch<EnrichedApproval[]>(`/approvals?status=${encodeURIComponent(status)}`),
  decide: (id: number, action: 'approve' | 'reject', comment?: string) =>
    apiFetch<unknown>(`/approvals/${id}/decide`, {
      method: 'POST',
      body: JSON.stringify({ action, comment: comment || null }),
    }),
};

export const payrollApi = {
  periods: () => apiFetch<PayrollPeriodSummary[]>('/payroll/periods'),
  periodPayrolls: (periodId: number) =>
    apiFetch<Payroll[]>(`/payroll/periods/${periodId}/payrolls`),
  generate: (payload: {
    period_code: string;
    period_name: string;
    start_date: string;
    end_date: string;
    pay_date: string;
  }) =>
    apiFetch<unknown>('/payroll/periods/generate', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateStatus: (periodId: number, status: 'approved' | 'paid') =>
    apiFetch<unknown>(`/payroll/periods/${periodId}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ status }),
    }),
};

export function formatIDR(amount: number): string {
  return new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0,
  }).format(amount || 0);
}

export function formatDateID(iso?: string | null): string {
  if (!iso) return '-';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleDateString('id-ID', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });
}

export function formatTimeID(iso?: string | null): string {
  if (!iso) return '-';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '-';
  return d.toLocaleTimeString('id-ID', {
    hour: '2-digit',
    minute: '2-digit',
  });
}
