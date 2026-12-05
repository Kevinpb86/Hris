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

  UserProfile copyWith({String? email, String? role, bool? isActive}) {
    return UserProfile(
      id: id,
      email: email ?? this.email,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
    );
  }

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
    this.avatarUrl,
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
  final String? avatarUrl;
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
      avatarUrl: json['avatar_url']?.toString(),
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

class ShiftInfo {
  const ShiftInfo({
    required this.id,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.lateToleranceMinutes,
  });

  static const ShiftInfo standard = ShiftInfo(
    id: 0,
    name: 'Shift Reguler',
    startTime: '08:00',
    endTime: '17:00',
    lateToleranceMinutes: 15,
  );

  final int id;
  final String name;
  final String startTime;
  final String endTime;
  final int lateToleranceMinutes;

  int get startHour => _parseHour(startTime, fallback: 8);
  int get startMinute => _parseMinute(startTime, fallback: 0);
  int get endHour => _parseHour(endTime, fallback: 17);
  int get endMinute => _parseMinute(endTime, fallback: 0);
  String get windowLabel => '$startTime - $endTime';

  static int _parseHour(String value, {required int fallback}) {
    final parts = value.split(':');
    return parts.isNotEmpty ? (int.tryParse(parts[0]) ?? fallback) : fallback;
  }

  static int _parseMinute(String value, {required int fallback}) {
    final parts = value.split(':');
    return parts.length > 1 ? (int.tryParse(parts[1]) ?? fallback) : fallback;
  }

  factory ShiftInfo.fromJson(Map<String, dynamic> json) {
    return ShiftInfo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? 'Shift Reguler',
      startTime: _normalizeHHmm(json['start_time']?.toString(), '08:00'),
      endTime: _normalizeHHmm(json['end_time']?.toString(), '17:00'),
      lateToleranceMinutes:
          (json['late_tolerance_minutes'] as num?)?.toInt() ?? 15,
    );
  }

  static String _normalizeHHmm(String? raw, String fallback) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final parts = raw.trim().split(':');
    if (parts.length < 2) return fallback;
    final hh = parts[0].padLeft(2, '0');
    final mm = parts[1].padLeft(2, '0');
    return '$hh:$mm';
  }
}

class PublicCompanyProfile {
  const PublicCompanyProfile({
    required this.companyName,
    required this.tagline,
    required this.description,
    required this.address,
    required this.workHoursLabel,
    required this.departmentCount,
    required this.officeName,
    required this.geofenceRadiusMeters,
    this.defaultShift,
  });

  final String companyName;
  final String tagline;
  final String description;
  final String address;
  final String workHoursLabel;
  final int departmentCount;
  final String officeName;
  final int geofenceRadiusMeters;
  final ShiftInfo? defaultShift;

  factory PublicCompanyProfile.fromJson(Map<String, dynamic> json) {
    final shiftJson = json['default_shift'] as Map<String, dynamic>?;
    return PublicCompanyProfile(
      companyName:
          json['company_name']?.toString() ?? 'PT Nusantara Digital Teknologi',
      tagline: json['tagline']?.toString() ??
          'Technology & Digital Solutions Company',
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      workHoursLabel:
          json['work_hours_label']?.toString() ?? '08:00 - 17:00 WIB',
      departmentCount: (json['department_count'] as num?)?.toInt() ?? 5,
      officeName: json['office_name']?.toString() ?? 'Head Office',
      geofenceRadiusMeters:
          (json['geofence_radius_meters'] as num?)?.toInt() ?? 250,
      defaultShift: shiftJson != null ? ShiftInfo.fromJson(shiftJson) : null,
    );
  }
}

class DigitalIdCard {
  const DigitalIdCard({
    required this.companyName,
    required this.employeeId,
    required this.employeeCode,
    required this.fullName,
    required this.department,
    required this.position,
    required this.employmentStatus,
    this.joinDate,
    this.avatarUrl,
    required this.token,
    required this.verifyPath,
    required this.issuedAt,
  });

  final String companyName;
  final int employeeId;
  final String employeeCode;
  final String fullName;
  final String department;
  final String position;
  final String employmentStatus;
  final String? joinDate;
  final String? avatarUrl;
  final String token;
  final String verifyPath;
  final String issuedAt;

  factory DigitalIdCard.fromJson(Map<String, dynamic> json) {
    return DigitalIdCard(
      companyName:
          json['company_name']?.toString() ?? 'PT Nusantara Digital Teknologi',
      employeeId: (json['employee_id'] as num?)?.toInt() ?? 0,
      employeeCode: json['employee_code']?.toString() ?? '-',
      fullName: json['full_name']?.toString() ?? 'Karyawan',
      department: json['department']?.toString() ?? '-',
      position: json['position']?.toString() ?? '-',
      employmentStatus: json['employment_status']?.toString() ?? 'permanent',
      joinDate: json['join_date']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      token: json['token']?.toString() ?? '',
      verifyPath: json['verify_path']?.toString() ?? '',
      issuedAt: json['issued_at']?.toString() ?? '',
    );
  }
}

class UserSessionInfo {
  const UserSessionInfo({
    required this.id,
    required this.deviceName,
    required this.ipAddress,
    required this.lastActiveAt,
    required this.expiresAt,
    required this.createdAt,
    required this.isCurrent,
  });

  final int id;
  final String deviceName;
  final String ipAddress;
  final String lastActiveAt;
  final String expiresAt;
  final String createdAt;
  final bool isCurrent;

  factory UserSessionInfo.fromJson(Map<String, dynamic> json) {
    return UserSessionInfo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      deviceName: json['device_name']?.toString() ?? 'Perangkat',
      ipAddress: json['ip_address']?.toString() ?? '-',
      lastActiveAt: json['last_active_at']?.toString() ?? '',
      expiresAt: json['expires_at']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
      isCurrent: json['is_current'] == true,
    );
  }
}

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    this.referenceType,
    this.referenceId,
    required this.isRead,
    this.readAt,
    required this.createdAt,
  });

  final int id;
  final String title;
  final String body;
  final String category;
  final String? referenceType;
  final int? referenceId;
  final bool isRead;
  final String? readAt;
  final String createdAt;

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? 'Notifikasi',
      body: json['body']?.toString() ?? '',
      category: json['category']?.toString() ?? 'info',
      referenceType: json['reference_type']?.toString(),
      referenceId: (json['reference_id'] as num?)?.toInt(),
      isRead: json['is_read'] == true,
      readAt: json['read_at']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class NotificationFeed {
  const NotificationFeed({
    required this.items,
    required this.unreadCount,
  });

  final List<AppNotificationItem> items;
  final int unreadCount;

  factory NotificationFeed.fromJson(Map<String, dynamic> json) {
    final raw = json['items'] as List<dynamic>? ?? const [];
    return NotificationFeed(
      items: raw
          .map((e) => AppNotificationItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class ApprovalItem {
  const ApprovalItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.approverRole,
    required this.status,
    required this.title,
    required this.requester,
    required this.department,
    required this.summaryInfo,
    this.comment,
  });

  final int id;
  final String entityType;
  final int entityId;
  final String approverRole;
  final String status;
  final String title;
  final String requester;
  final String department;
  final String summaryInfo;
  final String? comment;

  factory ApprovalItem.fromJson(Map<String, dynamic> json) {
    return ApprovalItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      entityType: json['entity_type']?.toString() ?? '',
      entityId: (json['entity_id'] as num?)?.toInt() ?? 0,
      approverRole: json['approver_role']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      title: json['title']?.toString() ?? 'Pengajuan',
      requester: json['requester']?.toString() ?? 'Karyawan',
      department: json['department']?.toString() ?? '-',
      summaryInfo: json['summary_info']?.toString() ?? '-',
      comment: json['comment']?.toString(),
    );
  }
}

class DirectoryMember {
  const DirectoryMember({
    required this.id,
    required this.employeeCode,
    required this.fullName,
    required this.email,
    this.phone,
    this.avatarUrl,
    required this.departmentName,
    required this.positionTitle,
    required this.isManager,
    required this.isOnLeave,
    this.leaveUntil,
  });

  final int id;
  final String employeeCode;
  final String fullName;
  final String email;
  final String? phone;
  final String? avatarUrl;
  final String departmentName;
  final String positionTitle;
  final bool isManager;
  final bool isOnLeave;
  final String? leaveUntil;

  factory DirectoryMember.fromJson(Map<String, dynamic> json) {
    return DirectoryMember(
      id: (json['id'] as num?)?.toInt() ?? 0,
      employeeCode: json['employee_code']?.toString() ?? '-',
      fullName: json['full_name']?.toString() ?? 'Karyawan',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      departmentName: json['department_name']?.toString() ?? '-',
      positionTitle: json['position_title']?.toString() ?? '-',
      isManager: json['is_manager'] as bool? ?? false,
      isOnLeave: json['is_on_leave'] as bool? ?? false,
      leaveUntil: json['leave_until']?.toString(),
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    this.employee,
    this.defaultShift,
  });

  final String token;
  final UserProfile user;
  final EmployeeProfile? employee;
  final ShiftInfo? defaultShift;
}
