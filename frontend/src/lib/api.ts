import type {
  Announcement,
  Attendance,
  AttendanceCorrection,
  DashboardSummary,
  Department,
  Employee,
  EnrichedApproval,
  Holiday,
  LeaveBalance,
  LeaveRequest,
  LeaveType,
  OfficeLocation,
  OvertimeRequest,
  Payroll,
  PayrollPeriodSummary,
  Position,
  User,
} from '@/types/hris';

const API_BASE = process.env.NEXT_PUBLIC_API_URL || 'http://localhost:8080/api/v1';
export const API_ORIGIN = API_BASE.replace(/\/api\/v1\/?$/, '');

export const TOKEN_STORAGE_KEY = 'hris_access_token';

interface ApiEnvelope<T> {
  success: boolean;
  message: string;
  data: T;
}

export function resolveAssetUrl(path?: string | null): string | null {
  if (!path) return null;
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  return `${API_ORIGIN}${path.startsWith('/') ? '' : '/'}${path}`;
}

export async function apiFetch<T>(
  path: string,
  options: RequestInit = {}
): Promise<T> {
  const token =
    typeof window !== 'undefined' ? localStorage.getItem(TOKEN_STORAGE_KEY) : null;

  const headers = new Headers(options.headers);
  const isFormData =
    typeof FormData !== 'undefined' && options.body instanceof FormData;
  if (!headers.has('Content-Type') && options.body && !isFormData) {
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

export const uploadApi = {
  uploadFile: (file: File) => {
    const fd = new FormData();
    fd.append('file', file);
    return apiFetch<{ url: string; filename: string; size: number }>('/uploads', {
      method: 'POST',
      body: fd,
    });
  },
};

export const authApi = {
  login: (email: string, password: string) =>
    apiFetch<{ token: string; user: User; employee: Employee | null }>('/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email, password, device_name: 'HRIS Web Portal' }),
    }),
  me: () =>
    apiFetch<{ user: User; employee: Employee | null; leave_balances: LeaveBalance[] }>(
      '/auth/me'
    ),
  logout: () =>
    apiFetch<{ revoked: boolean }>('/auth/logout', { method: 'POST' }),
  updateProfile: (
    input:
      | string
      | {
          full_name?: string;
          email?: string;
          phone?: string;
          avatar_url?: string;
          bank_name?: string;
          bank_account_number?: string;
          npwp?: string;
          bpjs_kesehatan_no?: string;
          bpjs_ketenagakerjaan_no?: string;
        }
  ) =>
    apiFetch<Employee>('/auth/me', {
      method: 'PUT',
      body: JSON.stringify(typeof input === 'string' ? { phone: input } : input),
    }),
  changePassword: (current_password: string, new_password: string) =>
    apiFetch<{ updated: boolean }>('/auth/change-password', {
      method: 'POST',
      body: JSON.stringify({ current_password, new_password }),
    }),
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
  update: (id: number, payload: Record<string, unknown>) =>
    apiFetch<Employee>(`/employees/${id}`, {
      method: 'PUT',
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
  clockIn: (payload?: {
    lat?: number;
    lng?: number;
    photo_url?: string;
    notes?: string;
  }) =>
    apiFetch<Attendance>('/attendances/clock-in', {
      method: 'POST',
      body: JSON.stringify({
        lat: payload?.lat ?? null,
        lng: payload?.lng ?? null,
        photo_url: payload?.photo_url ?? null,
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
    attachment_url?: string | null;
  }) =>
    apiFetch<LeaveRequest>('/leaves', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  cancel: (id: number) =>
    apiFetch<unknown>(`/leaves/${id}/cancel`, {
      method: 'POST',
    }),
};

export const overtimeApi = {
  list: () => apiFetch<OvertimeRequest[]>('/overtimes'),
  create: (payload: {
    overtime_date: string;
    start_time: string;
    end_time: string;
    reason: string;
  }) =>
    apiFetch<OvertimeRequest>('/overtimes', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  cancel: (id: number) =>
    apiFetch<unknown>(`/overtimes/${id}/cancel`, {
      method: 'POST',
    }),
};

export const correctionApi = {
  list: () => apiFetch<AttendanceCorrection[]>('/attendance-corrections'),
  create: (payload: {
    attendance_date: string;
    requested_clock_in: string;
    requested_clock_out?: string | null;
    reason: string;
  }) =>
    apiFetch<AttendanceCorrection>('/attendance-corrections', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  cancel: (id: number) =>
    apiFetch<{ id: number; status: string }>(`/attendance-corrections/${id}/cancel`, {
      method: 'POST',
    }),
};

export const announcementApi = {
  list: () => apiFetch<Announcement[]>('/announcements'),
  create: (payload: {
    title: string;
    content: string;
    category: 'general' | 'policy' | 'holiday' | 'payroll';
    is_pinned: boolean;
  }) =>
    apiFetch<Announcement>('/announcements', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  remove: (id: number) =>
    apiFetch<unknown>(`/announcements/${id}`, {
      method: 'DELETE',
    }),
};

export const holidayApi = {
  list: () => apiFetch<Holiday[]>('/holidays'),
  create: (payload: { holiday_date: string; name: string; is_national: boolean }) =>
    apiFetch<Holiday>('/holidays', {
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
  my: () => apiFetch<Payroll[]>('/payroll/my'),
  downloadPdf: async (payrollId: number, filename = `slip-gaji-${payrollId}.pdf`) => {
    const token =
      typeof window !== 'undefined' ? localStorage.getItem(TOKEN_STORAGE_KEY) : null;
    const res = await fetch(`${API_BASE}/payroll/my/${payrollId}/pdf`, {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
      cache: 'no-store',
    });
    if (!res.ok) {
      throw new Error(`Gagal mengunduh PDF slip gaji (HTTP ${res.status})`);
    }
    const blob = await res.blob();
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = filename;
    document.body.appendChild(link);
    link.click();
    link.remove();
    URL.revokeObjectURL(url);
  },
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
