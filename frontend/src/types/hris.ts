export type UserRole = 'hr_admin' | 'manager' | 'employee';

export interface Department {
  id: number;
  code: string;
  name: string;
  description?: string | null;
}

export interface Position {
  id: number;
  department_id: number;
  department?: Department;
  code: string;
  title: string;
  level: string;
  base_salary_min: number;
  base_salary_max: number;
}

export interface User {
  id: number;
  email: string;
  role: UserRole;
  is_active: boolean;
  last_login_at?: string | null;
}

export interface Employee {
  id: number;
  user_id?: number | null;
  user?: User;
  employee_code: string;
  full_name: string;
  email: string;
  phone?: string | null;
  department_id: number;
  department?: Department;
  position_id: number;
  position?: Position;
  manager_id?: number | null;
  manager?: Employee;
  employment_status: 'permanent' | 'contract' | 'probation' | 'intern' | 'resigned';
  join_date: string;
  base_salary: number;
  bank_name?: string | null;
  bank_account_number?: string | null;
  npwp?: string | null;
  bpjs_kesehatan_no?: string | null;
  bpjs_ketenagakerjaan_no?: string | null;
  avatar_url?: string | null;
  updated_at?: string;
}

export interface Shift {
  id: number;
  name: string;
  start_time: string;
  end_time: string;
  late_tolerance_minutes: number;
}

export interface OfficeLocation {
  id: number;
  name: string;
  address?: string | null;
  latitude: number;
  longitude: number;
  radius_meters: number;
  enforce_geofence: boolean;
  is_active: boolean;
}

export interface Attendance {
  id: number;
  employee_id: number;
  employee?: Employee;
  shift_id: number;
  shift?: Shift;
  office_location_id?: number | null;
  office_location?: OfficeLocation;
  attendance_date: string;
  clock_in?: string | null;
  clock_out?: string | null;
  status: 'present' | 'late' | 'absent' | 'leave' | 'holiday';
  work_minutes: number;
  overtime_minutes: number;
  clock_in_ip?: string | null;
  clock_in_lat?: number | null;
  clock_in_lng?: number | null;
  clock_in_distance_meters?: number | null;
  clock_in_photo_url?: string | null;
  notes?: string | null;
}

export interface LeaveType {
  id: number;
  code: string;
  name: string;
  default_days_per_year: number;
  is_paid: boolean;
  requires_attachment: boolean;
}

export interface LeaveBalance {
  id: number;
  employee_id: number;
  leave_type_id: number;
  leave_type?: LeaveType;
  year: number;
  allocated_days: number;
  used_days: number;
  remaining_days: number;
}

export interface LeaveRequest {
  id: number;
  employee_id: number;
  employee?: Employee;
  leave_type_id: number;
  leave_type?: LeaveType;
  start_date: string;
  end_date: string;
  total_days: number;
  reason: string;
  attachment_url?: string | null;
  status: 'pending_manager' | 'pending_hr' | 'approved' | 'rejected' | 'cancelled';
  decision_comment?: string | null;
  submitted_at: string;
}

export interface OvertimeRequest {
  id: number;
  employee_id: number;
  employee?: Employee;
  overtime_date: string;
  start_time: string;
  end_time: string;
  duration_minutes: number;
  reason: string;
  status: 'pending_manager' | 'pending_hr' | 'approved' | 'rejected' | 'cancelled';
  decision_comment?: string | null;
  submitted_at: string;
}

export interface AttendanceCorrection {
  id: number;
  employee_id: number;
  employee?: Employee;
  attendance_date: string;
  requested_clock_in: string;
  requested_clock_out?: string | null;
  reason: string;
  status: 'pending_manager' | 'pending_hr' | 'approved' | 'rejected' | 'cancelled';
  decision_comment?: string | null;
  submitted_at: string;
}

export interface Announcement {
  id: number;
  title: string;
  content: string;
  category: 'general' | 'policy' | 'holiday' | 'payroll';
  is_pinned: boolean;
  published_at: string;
}

export interface Holiday {
  id: number;
  holiday_date: string;
  name: string;
  is_national: boolean;
}

export interface EnrichedApproval {
  id: number;
  entity_type: 'leave_request' | 'payroll_period' | 'overtime' | 'attendance_correction';
  entity_id: number;
  step_order: number;
  approver_role: 'manager' | 'hr_admin';
  approver_id?: number | null;
  status: 'pending' | 'approved' | 'rejected';
  comment?: string | null;
  acted_at?: string | null;
  created_at: string;
  title: string;
  requester: string;
  department: string;
  summary_info: string;
}

export interface PayrollPeriodSummary {
  id: number;
  period_code: string;
  period_name: string;
  start_date: string;
  end_date: string;
  pay_date: string;
  status: 'draft' | 'pending_approval' | 'approved' | 'paid';
  employee_count: number;
  total_gross: number;
  total_net: number;
}

export interface PayrollItem {
  id: number;
  payroll_id: number;
  component_name: string;
  component_type: 'earning' | 'deduction';
  amount: number;
}

export interface Payroll {
  id: number;
  payroll_period_id: number;
  payroll_period?: PayrollPeriodSummary;
  employee_id: number;
  employee?: Employee;
  base_salary: number;
  total_allowances: number;
  overtime_pay: number;
  gross_salary: number;
  total_deductions: number;
  bpjs_deduction: number;
  tax_pph21: number;
  net_salary: number;
  working_days: number;
  present_days: number;
  late_days: number;
  status: string;
  paid_at?: string | null;
  items?: PayrollItem[];
}

export interface DashboardSummary {
  kpis: {
    total_employees: number;
    present_today: number;
    late_today: number;
    on_leave_today: number;
    pending_approvals: number;
    latest_payroll_total: number;
    latest_payroll_label: string;
  };
  attendance_trend: Array<{
    date: string;
    present: number;
    late: number;
    leave: number;
  }>;
  department_distribution: Array<{
    department: string;
    count: number;
  }>;
  pending_leave_requests: LeaveRequest[];
  recent_attendances: Attendance[];
}
