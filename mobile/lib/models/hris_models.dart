class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.role,
    required this.isActive,
  });

  final int id;
  final String email;
  final String role;
  final bool isActive;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'employee',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class EmployeeProfile {
  const EmployeeProfile({
    required this.id,
    required this.employeeCode,
    required this.fullName,
    required this.email,
    this.phone,
    required this.departmentName,
    required this.positionTitle,
    this.managerName,
    this.employmentStatus,
    this.joinDate,
    this.bankName,
    this.bankAccountNumber,
    this.npwp,
    this.bpjsKesehatanNo,
    this.bpjsKetenagakerjaanNo,
  });

  final int id;
  final String employeeCode;
  final String fullName;
  final String email;
  final String? phone;
  final String departmentName;
  final String positionTitle;
  final String? managerName;
  final String? employmentStatus;
  final String? joinDate;
  final String? bankName;
  final String? bankAccountNumber;
  final String? npwp;
  final String? bpjsKesehatanNo;
  final String? bpjsKetenagakerjaanNo;

  factory EmployeeProfile.fromJson(Map<String, dynamic> json) {
    final dept = json['department'] as Map<String, dynamic>?;
    final pos = json['position'] as Map<String, dynamic>?;
    final mgr = json['manager'] as Map<String, dynamic>?;
    return EmployeeProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      employeeCode: json['employee_code']?.toString() ?? '-',
      fullName: json['full_name']?.toString() ?? 'Karyawan',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
      departmentName: dept?['name']?.toString() ?? '-',
      positionTitle: pos?['title']?.toString() ?? '-',
      managerName: mgr?['full_name']?.toString(),
      employmentStatus: json['employment_status']?.toString(),
      joinDate: json['join_date']?.toString(),
      bankName: json['bank_name']?.toString(),
      bankAccountNumber: json['bank_account_number']?.toString(),
      npwp: json['npwp']?.toString(),
      bpjsKesehatanNo: json['bpjs_kesehatan_no']?.toString(),
      bpjsKetenagakerjaanNo: json['bpjs_ketenagakerjaan_no']?.toString(),
    );
  }
}

class OfficeLocation {
  const OfficeLocation({
    required this.id,
    required this.name,
    this.address,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.enforceGeofence,
  });

  final int id;
  final String name;
  final String? address;
  final double latitude;
  final double longitude;
  final int radiusMeters;
  final bool enforceGeofence;

  factory OfficeLocation.fromJson(Map<String, dynamic> json) {
    return OfficeLocation(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? 'Kantor Pusat',
      address: json['address']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      radiusMeters: (json['radius_meters'] as num?)?.toInt() ?? 200,
      enforceGeofence: json['enforce_geofence'] as bool? ?? true,
    );
  }
}

class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.attendanceDate,
    this.clockIn,
    this.clockOut,
    required this.status,
    required this.workMinutes,
    required this.overtimeMinutes,
    this.clockInLat,
    this.clockInLng,
    this.clockInDistanceMeters,
    this.clockInPhotoUrl,
  });

  final int id;
  final String attendanceDate;
  final String? clockIn;
  final String? clockOut;
  final String status;
  final int workMinutes;
  final int overtimeMinutes;
  final double? clockInLat;
  final double? clockInLng;
  final int? clockInDistanceMeters;
  final String? clockInPhotoUrl;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: (json['id'] as num?)?.toInt() ?? 0,
      attendanceDate: json['attendance_date']?.toString() ?? '',
      clockIn: json['clock_in']?.toString(),
      clockOut: json['clock_out']?.toString(),
      status: json['status']?.toString() ?? 'present',
      workMinutes: (json['work_minutes'] as num?)?.toInt() ?? 0,
      overtimeMinutes: (json['overtime_minutes'] as num?)?.toInt() ?? 0,
      clockInLat: (json['clock_in_lat'] as num?)?.toDouble(),
      clockInLng: (json['clock_in_lng'] as num?)?.toDouble(),
      clockInDistanceMeters: (json['clock_in_distance_meters'] as num?)?.toInt(),
      clockInPhotoUrl: json['clock_in_photo_url']?.toString(),
    );
  }
}

class LeaveType {
  const LeaveType({
    required this.id,
    required this.code,
    required this.name,
    required this.defaultDaysPerYear,
    required this.requiresAttachment,
  });

  final int id;
  final String code;
  final String name;
  final double defaultDaysPerYear;
  final bool requiresAttachment;

  factory LeaveType.fromJson(Map<String, dynamic> json) {
    return LeaveType(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      defaultDaysPerYear:
          (json['default_days_per_year'] as num?)?.toDouble() ?? 0,
      requiresAttachment: json['requires_attachment'] as bool? ?? false,
    );
  }
}

class LeaveBalance {
  const LeaveBalance({
    required this.id,
    required this.leaveTypeId,
    required this.leaveTypeName,
    required this.year,
    required this.allocatedDays,
    required this.usedDays,
    required this.remainingDays,
  });

  final int id;
  final int leaveTypeId;
  final String leaveTypeName;
  final int year;
  final double allocatedDays;
  final double usedDays;
  final double remainingDays;

  factory LeaveBalance.fromJson(Map<String, dynamic> json) {
    final lt = json['leave_type'] as Map<String, dynamic>?;
    return LeaveBalance(
      id: (json['id'] as num?)?.toInt() ?? 0,
      leaveTypeId: (json['leave_type_id'] as num?)?.toInt() ?? 0,
      leaveTypeName: lt?['name']?.toString() ?? 'Cuti',
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      allocatedDays: (json['allocated_days'] as num?)?.toDouble() ?? 0,
      usedDays: (json['used_days'] as num?)?.toDouble() ?? 0,
      remainingDays: (json['remaining_days'] as num?)?.toDouble() ?? 0,
    );
  }
}

class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.leaveTypeName,
    required this.startDate,
    required this.endDate,
    required this.totalDays,
    required this.reason,
    this.attachmentUrl,
    required this.status,
    this.decisionComment,
    required this.submittedAt,
  });

  final int id;
  final String leaveTypeName;
  final String startDate;
  final String endDate;
  final double totalDays;
  final String reason;
  final String? attachmentUrl;
  final String status;
  final String? decisionComment;
  final String submittedAt;

  factory LeaveRequest.fromJson(Map<String, dynamic> json) {
    final lt = json['leave_type'] as Map<String, dynamic>?;
    return LeaveRequest(
      id: (json['id'] as num?)?.toInt() ?? 0,
      leaveTypeName: lt?['name']?.toString() ?? 'Cuti',
      startDate: json['start_date']?.toString() ?? '',
      endDate: json['end_date']?.toString() ?? '',
      totalDays: (json['total_days'] as num?)?.toDouble() ?? 0,
      reason: json['reason']?.toString() ?? '',
      attachmentUrl: json['attachment_url']?.toString(),
      status: json['status']?.toString() ?? 'pending_manager',
      decisionComment: json['decision_comment']?.toString(),
      submittedAt: json['submitted_at']?.toString() ?? '',
    );
  }
}

class OvertimeRequest {
  const OvertimeRequest({
    required this.id,
    required this.overtimeDate,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    required this.reason,
    required this.status,
    this.decisionComment,
  });

  final int id;
  final String overtimeDate;
  final String startTime;
  final String endTime;
  final int durationMinutes;
  final String reason;
  final String status;
  final String? decisionComment;

  factory OvertimeRequest.fromJson(Map<String, dynamic> json) {
    return OvertimeRequest(
      id: (json['id'] as num?)?.toInt() ?? 0,
      overtimeDate: json['overtime_date']?.toString() ?? '',
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 0,
      reason: json['reason']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending_manager',
      decisionComment: json['decision_comment']?.toString(),
    );
  }
}

class AttendanceCorrection {
  const AttendanceCorrection({
    required this.id,
    required this.attendanceDate,
    required this.requestedClockIn,
    this.requestedClockOut,
    required this.reason,
    required this.status,
    this.decisionComment,
  });

  final int id;
  final String attendanceDate;
  final String requestedClockIn;
  final String? requestedClockOut;
  final String reason;
  final String status;
  final String? decisionComment;

  factory AttendanceCorrection.fromJson(Map<String, dynamic> json) {
    return AttendanceCorrection(
      id: (json['id'] as num?)?.toInt() ?? 0,
      attendanceDate: json['attendance_date']?.toString() ?? '',
      requestedClockIn: json['requested_clock_in']?.toString() ?? '',
      requestedClockOut: json['requested_clock_out']?.toString(),
      reason: json['reason']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending_manager',
      decisionComment: json['decision_comment']?.toString(),
    );
  }
}

class AnnouncementItem {
  const AnnouncementItem({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.isPinned,
    required this.publishedAt,
  });

  final int id;
  final String title;
  final String content;
  final String category;
  final bool isPinned;
  final String publishedAt;

  factory AnnouncementItem.fromJson(Map<String, dynamic> json) {
    return AnnouncementItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      category: json['category']?.toString() ?? 'general',
      isPinned: json['is_pinned'] as bool? ?? false,
      publishedAt: json['published_at']?.toString() ?? '',
    );
  }
}

class HolidayItem {
  const HolidayItem({
    required this.id,
    required this.holidayDate,
    required this.name,
    required this.isNational,
  });

  final int id;
  final String holidayDate;
  final String name;
  final bool isNational;

  factory HolidayItem.fromJson(Map<String, dynamic> json) {
    return HolidayItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      holidayDate: json['holiday_date']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      isNational: json['is_national'] as bool? ?? true,
    );
  }
}

class PayrollSlipItem {
  const PayrollSlipItem({
    required this.componentName,
    required this.componentType,
    required this.amount,
  });

  final String componentName;
  final String componentType;
  final double amount;

  factory PayrollSlipItem.fromJson(Map<String, dynamic> json) {
    return PayrollSlipItem(
      componentName: json['component_name']?.toString() ?? '',
      componentType: json['component_type']?.toString() ?? 'earning',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
    );
  }
}

class PayrollSlip {
  const PayrollSlip({
    required this.id,
    required this.periodName,
    this.payDate,
    required this.baseSalary,
    required this.totalAllowances,
    required this.overtimePay,
    required this.grossSalary,
    required this.bpjsDeduction,
    required this.taxPPh21,
    required this.totalDeductions,
    required this.netSalary,
    required this.status,
    required this.items,
  });

  final int id;
  final String periodName;
  final String? payDate;
  final double baseSalary;
  final double totalAllowances;
  final double overtimePay;
  final double grossSalary;
  final double bpjsDeduction;
  final double taxPPh21;
  final double totalDeductions;
  final double netSalary;
  final String status;
  final List<PayrollSlipItem> items;

  factory PayrollSlip.fromJson(Map<String, dynamic> json) {
    final period = json['payroll_period'] as Map<String, dynamic>?;
    final rawItems = json['items'] as List<dynamic>? ?? [];
    return PayrollSlip(
      id: (json['id'] as num?)?.toInt() ?? 0,
      periodName: period?['period_name']?.toString() ?? 'Periode Payroll',
      payDate: period?['pay_date']?.toString(),
      baseSalary: (json['base_salary'] as num?)?.toDouble() ?? 0,
      totalAllowances: (json['total_allowances'] as num?)?.toDouble() ?? 0,
      overtimePay: (json['overtime_pay'] as num?)?.toDouble() ?? 0,
      grossSalary: (json['gross_salary'] as num?)?.toDouble() ?? 0,
      bpjsDeduction: (json['bpjs_deduction'] as num?)?.toDouble() ?? 0,
      taxPPh21: (json['tax_pph21'] as num?)?.toDouble() ?? 0,
      totalDeductions: (json['total_deductions'] as num?)?.toDouble() ?? 0,
      netSalary: (json['net_salary'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'approved',
      items: rawItems
          .map((e) => PayrollSlipItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    this.employee,
  });

  final String token;
  final UserProfile user;
  final EmployeeProfile? employee;
}
