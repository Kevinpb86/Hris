import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hris_mobile/main.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/attendance_tab.dart';
import 'package:hris_mobile/screens/company_profile_screen.dart';
import 'package:hris_mobile/screens/edit_profile_screen.dart';
import 'package:hris_mobile/screens/home_shell.dart';
import 'package:hris_mobile/screens/login_screen.dart';
import 'package:hris_mobile/screens/payslip_tab.dart';
import 'package:hris_mobile/screens/profile_tab.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHrisApiClient extends HrisApiClient {
  _FakeHrisApiClient() : super(baseUrl: 'http://localhost:8080/api/v1');

  @override
  Future<OfficeLocation> getOfficeLocation() async => const OfficeLocation(
    id: 1,
    name: 'Kantor Pusat Jakarta',
    latitude: -6.225014,
    longitude: 106.809561,
    radiusMeters: 200,
    enforceGeofence: true,
  );

  @override
  Future<List<AttendanceRecord>> getAttendances({int? employeeId}) async => [
    AttendanceRecord.fromJson({
      'id': 1,
      'attendance_date': '2026-11-30T00:00:00+07:00',
      'clock_in': '2026-11-30T07:55:00+07:00',
      'clock_out': '2026-11-30T17:05:00+07:00',
      'status': 'present',
      'work_minutes': 550,
      'overtime_minutes': 15,
      'clock_in_distance_meters': 35,
    }),
  ];

  @override
  Future<List<OvertimeRequest>> getOvertimes({
    bool mine = false,
    int? employeeId,
  }) async => [];

  @override
  Future<List<AttendanceCorrection>> getCorrections({
    bool mine = false,
    int? employeeId,
  }) async => [];

  @override
  Future<void> cancelCorrection(int id) async {}

  @override
  Future<PublicCompanyProfile> getPublicCompanyProfile() async =>
      const PublicCompanyProfile(
        companyName: 'PT Nusantara Digital Teknologi',
        tagline: 'Portal Resmi Karyawan',
        description: 'Solusi HRIS terpadu.',
        address: 'Jl. Jend. Sudirman Kav. 52-53, Jakarta Selatan',
        workHoursLabel: '08:00 - 17:00 WIB',
        departmentCount: 5,
        officeName: 'Head Office',
        geofenceRadiusMeters: 250,
        defaultShift: ShiftInfo.standard,
      );

  @override
  Future<DigitalIdCard> getDigitalIdCard() async => const DigitalIdCard(
    companyName: 'PT Nusantara Digital Teknologi',
    employeeId: 10,
    employeeCode: 'EMP-010',
    fullName: 'Fajar Nugroho',
    department: 'Engineering',
    position: 'Backend Engineer (Go)',
    employmentStatus: 'permanent',
    joinDate: '2023-04-10',
    token: 'signed-badge-token-demo',
    verifyPath: '/api/v1/public/verify-badge?token=signed-badge-token-demo',
    issuedAt: '2026-12-03T08:00:00Z',
  );

  @override
  Future<List<UserSessionInfo>> getSessions() async => const [
    UserSessionInfo(
      id: 1,
      deviceName: 'HRIS Mobile Android',
      ipAddress: '10.0.2.2',
      lastActiveAt: '2026-12-03T08:00:00Z',
      expiresAt: '2026-12-06T08:00:00Z',
      createdAt: '2026-12-03T08:00:00Z',
      isCurrent: true,
    ),
    UserSessionInfo(
      id: 2,
      deviceName: 'Chrome Web Portal',
      ipAddress: '127.0.0.1',
      lastActiveAt: '2026-12-02T14:00:00Z',
      expiresAt: '2026-12-05T14:00:00Z',
      createdAt: '2026-12-02T14:00:00Z',
      isCurrent: false,
    ),
  ];

  @override
  Future<void> revokeSession(int id) async {}

  @override
  Future<void> logoutAllOther() async {}

  @override
  Future<NotificationFeed> getNotifications() async => const NotificationFeed(
    unreadCount: 1,
    items: [
      AppNotificationItem(
        id: 1,
        title: 'Cuti Tahunan Disetujui',
        body: 'Pengajuan cuti tanggal 1-2 Des telah disetujui HR.',
        category: 'approval',
        isRead: false,
        createdAt: '2026-12-03T07:30:00Z',
      ),
    ],
  );

  @override
  Future<void> markNotificationRead(int id) async {}

  @override
  Future<void> markAllNotificationsRead() async {}

  String? lastChangedOldPassword;
  String? lastChangedNewPassword;

  @override
  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    lastChangedOldPassword = currentPassword;
    lastChangedNewPassword = newPassword;
  }

  @override
  Future<Uint8List> getPayslipPdfBytes(int payrollId) async =>
      Uint8List.fromList('%PDF-1.4\n%%EOF\n'.codeUnits);

  @override
  Future<EmployeeProfile> updateProfile({
    String? fullName,
    String? email,
    String? phone,
    String? avatarUrl,
    String? bankName,
    String? bankAccountNumber,
    String? npwp,
    String? bpjsKesehatanNo,
    String? bpjsKetenagakerjaanNo,
  }) async => EmployeeProfile(
    id: 10,
    employeeCode: 'EMP-010',
    fullName: fullName ?? 'Fajar Nugroho',
    email: email ?? 'fajar@hris.local',
    phone: phone ?? '08123456789',
    avatarUrl: (avatarUrl != null && avatarUrl.isEmpty) ? null : avatarUrl,
    departmentName: 'Engineering',
    positionTitle: 'Backend Engineer (Go)',
    managerName: 'Budi Santoso',
    employmentStatus: 'permanent',
    joinDate: '2023-04-10',
    bankName: bankName ?? 'BCA',
    bankAccountNumber: bankAccountNumber ?? '1234567890',
    npwp: npwp ?? '12.345.678.9-012.000',
    bpjsKesehatanNo: bpjsKesehatanNo ?? '000123456789',
    bpjsKetenagakerjaanNo: bpjsKetenagakerjaanNo ?? '9988776655',
  );

  @override
  Future<List<LeaveType>> getLeaveTypes() async => [
    const LeaveType(
      id: 1,
      code: 'ANNUAL',
      name: 'Cuti Tahunan',
      defaultDaysPerYear: 12,
      requiresAttachment: false,
    ),
    const LeaveType(
      id: 2,
      code: 'SICK',
      name: 'Cuti Sakit',
      defaultDaysPerYear: 14,
      requiresAttachment: true,
    ),
    const LeaveType(
      id: 3,
      code: 'MARRIAGE',
      name: 'Cuti Menikah',
      defaultDaysPerYear: 3,
      requiresAttachment: false,
    ),
    const LeaveType(
      id: 4,
      code: 'IMPORTANT',
      name: 'Cuti Penting',
      defaultDaysPerYear: 3,
      requiresAttachment: false,
    ),
  ];

  @override
  Future<List<LeaveBalance>> getLeaveBalances({bool mine = false}) async => [
    const LeaveBalance(
      id: 1,
      leaveTypeId: 1,
      leaveTypeName: 'Cuti Tahunan',
      year: 2026,
      allocatedDays: 12,
      usedDays: 0,
      remainingDays: 12,
    ),
    const LeaveBalance(
      id: 2,
      leaveTypeId: 2,
      leaveTypeName: 'Cuti Sakit',
      year: 2026,
      allocatedDays: 14,
      usedDays: 0,
      remainingDays: 14,
    ),
    const LeaveBalance(
      id: 3,
      leaveTypeId: 3,
      leaveTypeName: 'Cuti Menikah',
      year: 2026,
      allocatedDays: 3,
      usedDays: 0,
      remainingDays: 3,
    ),
    const LeaveBalance(
      id: 4,
      leaveTypeId: 4,
      leaveTypeName: 'Cuti Penting',
      year: 2026,
      allocatedDays: 3,
      usedDays: 0,
      remainingDays: 3,
    ),
  ];

  @override
  Future<List<LeaveRequest>> getLeaveRequests({
    bool mine = false,
    int? employeeId,
  }) async => [
    LeaveRequest.fromJson({
      'id': 5,
      'leave_type': {'name': 'Cuti Tahunan'},
      'start_date': '2026-12-01',
      'end_date': '2026-12-02',
      'total_days': 2,
      'reason': 'Keperluan keluarga',
      'status': 'pending_manager',
      'submitted_at': '2026-11-27T10:00:00Z',
    }),
  ];

  @override
  Future<List<PayrollSlip>> getMyPayslips() async => [
    PayrollSlip.fromJson({
      'id': 7,
      'payroll_period': {'period_name': 'November 2026'},
      'base_salary': 14500000,
      'total_allowances': 1650000,
      'overtime_pay': 250000,
      'gross_salary': 16400000,
      'bpjs_deduction': 410000,
      'tax_pph21': 550000,
      'total_deductions': 960000,
      'net_salary': 15440000,
      'status': 'paid',
      'items': [
        {
          'component_name': 'Gaji Pokok',
          'component_type': 'earning',
          'amount': 14500000,
        },
        {
          'component_name': 'PPh 21',
          'component_type': 'deduction',
          'amount': 550000,
        },
      ],
    }),
  ];

  @override
  Future<List<AnnouncementItem>> getAnnouncements() async => [
    const AnnouncementItem(
      id: 1,
      title: 'Pengumuman Libur Akhir Tahun',
      content: 'Jadwal operasional kantor tetap berjalan normal.',
      category: 'general',
      isPinned: true,
      publishedAt: '2026-11-25',
    ),
  ];

  @override
  Future<List<HolidayItem>> getHolidays() async => [
    const HolidayItem(
      id: 1,
      holidayDate: '2026-12-25',
      name: 'Hari Raya Natal',
      isNational: true,
    ),
  ];

  final List<ApprovalItem> _mockApprovals = [
    const ApprovalItem(
      id: 101,
      entityType: 'leave_request',
      entityId: 5,
      approverRole: 'manager',
      status: 'pending',
      title: 'Cuti Tahunan',
      requester: 'Nadia Putri',
      department: 'Product',
      summaryInfo: '08 Dec 2026 - 10 Dec 2026',
    ),
  ];

  String? lastApprovalDecision;

  @override
  Future<List<ApprovalItem>> getApprovals({String status = 'pending'}) async =>
      List<ApprovalItem>.from(_mockApprovals);

  @override
  Future<void> decideApproval({
    required int id,
    required String action,
    String? comment,
  }) async {
    lastApprovalDecision = '$id:$action';
    _mockApprovals.removeWhere((e) => e.id == id);
  }

  @override
  Future<List<DirectoryMember>> getDirectory() async => const [
    DirectoryMember(
      id: 20,
      employeeCode: 'EMP-002',
      fullName: 'Budi Santoso',
      email: 'manager@hris.local',
      phone: '081299001122',
      departmentName: 'Engineering',
      positionTitle: 'Engineering Manager',
      isManager: true,
      isOnLeave: false,
    ),
    DirectoryMember(
      id: 21,
      employeeCode: 'EMP-003',
      fullName: 'Nadia Putri',
      email: 'nadia.putri@hris.local',
      phone: '081277889900',
      departmentName: 'Product',
      positionTitle: 'Product Designer',
      isManager: false,
      isOnLeave: true,
      leaveUntil: '2026-12-08',
    ),
  ];
}

void main() {
  test('LocationService calculates Haversine distance accurately', () {
    expect(
      LocationService.calculateDistanceMeters(
        -6.225014,
        106.809561,
        -6.225014,
        106.809561,
      ),
      0,
    );

    final dist = LocationService.calculateDistanceMeters(
      -6.225014,
      106.809561,
      -6.226014,
      106.809561,
    );
    expect(dist, inInclusiveRange(108, 114));
    expect(LocationService.formatDistance(85), '85 m');
    expect(LocationService.formatDistance(1450), '1.45 km');
  });

  test('AttendanceRecord & LeaveRequest deserialize Go API JSON', () {
    final att = AttendanceRecord.fromJson({
      'id': 10,
      'attendance_date': '2026-11-27T00:00:00+07:00',
      'clock_in': '2026-11-27T07:55:00+07:00',
      'status': 'present',
      'work_minutes': 480,
      'overtime_minutes': 30,
      'clock_in_distance_meters': 42,
    });
    expect(att.id, 10);
    expect(att.status, 'present');
    expect(att.clockInDistanceMeters, 42);

    final lr = LeaveRequest.fromJson({
      'id': 5,
      'leave_type': {'name': 'Cuti Tahunan'},
      'start_date': '2026-12-01',
      'end_date': '2026-12-02',
      'total_days': 2,
      'reason': 'Keperluan keluarga',
      'status': 'pending_manager',
      'submitted_at': '2026-11-27T10:00:00Z',
    });
    expect(lr.leaveTypeName, 'Cuti Tahunan');
    expect(lr.totalDays, 2);
    expect(lr.status, 'pending_manager');

    final slip = PayrollSlip.fromJson({
      'id': 7,
      'payroll_period': {'period_name': 'November 2026'},
      'base_salary': 14500000,
      'total_allowances': 1650000,
      'overtime_pay': 250000,
      'gross_salary': 16400000,
      'bpjs_deduction': 410000,
      'tax_pph21': 550000,
      'total_deductions': 960000,
      'net_salary': 15440000,
      'status': 'approved',
      'items': [
        {
          'component_name': 'Gaji Pokok',
          'component_type': 'earning',
          'amount': 14500000,
        },
      ],
    });
    expect(slip.periodName, 'November 2026');
    expect(slip.netSalary, 15440000);
    expect(slip.items.length, 1);
  });

  testWidgets(
    'CompanyProfileScreen renders Concept E welcome, details modal, and Login Karyawan CTA',
    (tester) async {
      var openedLogin = false;
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: CompanyProfileScreen(
            onEmployeeLoginPressed: () => openedLogin = true,
          ),
        ),
      );

      expect(find.text('PT Nusantara Digital Teknologi'), findsOneWidget);
      expect(
        find.text('Semua urusan kerja, dalam satu genggaman.'),
        findsOneWidget,
      );
      expect(find.text('Login Karyawan'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);

      // Open details modal bottom sheet
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      expect(find.text('Tentang Perusahaan'), findsOneWidget);
      expect(find.text('Layanan Portal Karyawan'), findsOneWidget);
      expect(find.text('Lanjut Login Karyawan'), findsOneWidget);

      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Login Karyawan'));
      await tester.pump();
      expect(openedLogin, isTrue);
    },
  );

  testWidgets(
    'LoginScreen renders responsive desktop & mobile layouts cleanly',
    (tester) async {
      final api = HrisApiClient(baseUrl: 'http://10.0.2.2:8080/api/v1');
      var wentBack = false;

      // Desktop / tablet viewport
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            api: api,
            onBack: () => wentBack = true,
            onAuthenticated: (_) {},
          ),
        ),
      );

      expect(find.text('HRIS Mobile'), findsOneWidget);
      expect(find.text('Profil Perusahaan'), findsOneWidget);
      expect(find.text('Masuk Akun Karyawan'), findsOneWidget);
      expect(find.text('Masuk Sekarang'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);

      // Toggle server settings drawer
      await tester.tap(find.text('Emulator'));
      await tester.pumpAndSettle();
      expect(find.text('Endpoint API Golang'), findsOneWidget);

      // Mobile narrow viewport
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      expect(find.text('PT Nusantara Digital Teknologi'), findsOneWidget);
      expect(find.text('Masuk Akun Karyawan'), findsOneWidget);
      expect(find.text('Masuk Sekarang'), findsOneWidget);

      await tester.tap(find.text('Profil Perusahaan'));
      await tester.pump();
      expect(wentBack, isTrue);
    },
  );

  testWidgets(
    'HrisMobileApp transitions smoothly between CompanyProfileScreen and LoginScreen',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const HrisMobileApp());
      await tester.pumpAndSettle();

      // Starts on Company Profile landing screen
      expect(find.byType(CompanyProfileScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);

      // Tap Login Karyawan -> verifies modal rise transition widgets mid-flight
      await tester.tap(find.text('Login Karyawan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));

      expect(find.byType(SlideTransition), findsWidgets);
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(CompanyProfileScreen), findsNothing);

      // Navigate back to CompanyProfileScreen
      await tester.tap(find.text('Profil Perusahaan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.byType(CompanyProfileScreen), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byType(CompanyProfileScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    },
  );

  testWidgets(
    'HomeShell renders rebuilt Attendance, Leave, Payslip, and Profile tabs cleanly',
    (tester) async {
      final api = _FakeHrisApiClient();
      const user = UserProfile(
        id: 1,
        email: 'fajar@hris.local',
        role: 'employee',
        isActive: true,
      );
      const employee = EmployeeProfile(
        id: 10,
        employeeCode: 'EMP-010',
        fullName: 'Fajar Nugroho',
        email: 'fajar@hris.local',
        phone: '08123456789',
        departmentName: 'Engineering',
        positionTitle: 'Backend Engineer (Go)',
        managerName: 'Budi Santoso',
        employmentStatus: 'active',
        bankName: 'BCA',
        bankAccountNumber: '1234567890',
        npwp: '12.345.678.9-012.000',
        bpjsKesehatanNo: '000123456789',
        bpjsKetenagakerjaanNo: '9988776655',
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            api: api,
            user: user,
            employee: employee,
            onEmployeeUpdated: (_) {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Tab 0: Absensi
      expect(find.text('Fajar Nugroho'), findsWidgets);
      expect(find.text('Clock In (GPS)'), findsOneWidget);
      await tester.drag(find.text('Clock In (GPS)'), const Offset(0, -340));
      await tester.pump();
      expect(find.text('Ajukan Lembur'), findsOneWidget);
      expect(find.text('Koreksi Absen'), findsOneWidget);

      // Tab 1: Cuti
      await tester.tap(find.text('Cuti'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Portal Cuti Karyawan'), findsOneWidget);
      expect(find.text('Ajukan Cuti Baru'), findsOneWidget);
      expect(find.text('Kuota Cuti Saya'), findsOneWidget);
      expect(find.text('Cuti Menikah'), findsOneWidget);
      expect(find.text('Cuti Penting'), findsOneWidget);
      final menikahPos = tester.getTopLeft(find.text('Cuti Menikah'));
      final pentingPos = tester.getTopLeft(find.text('Cuti Penting'));
      expect(pentingPos.dx, greaterThan(menikahPos.dx));
      expect((pentingPos.dy - menikahPos.dy).abs(), lessThan(4.0));
      await tester.drag(find.text('Kuota Cuti Saya'), const Offset(0, -450));
      await tester.pump();
      expect(find.text('Hari Libur Nasional'), findsOneWidget);
      expect(find.text('Buka Kalender'), findsOneWidget);
      await tester.ensureVisible(find.text('Buka Kalender'));
      await tester.pump();
      await tester.tap(find.text('Buka Kalender'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.text('Kalender Libur Nasional'), findsOneWidget);
      expect(find.text('Salin Link Google Calendar'), findsOneWidget);
      await tester.ensureVisible(find.text('Tutup Kalender'));
      await tester.pump();
      await tester.tap(find.text('Tutup Kalender'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Kalender Libur Nasional'), findsNothing);
      expect(find.text('Riwayat Pengajuan Cuti'), findsOneWidget);
      expect(find.text('Menunggu Manager'), findsOneWidget);

      // Tab 2: Slip Gaji + modal detail
      await tester.tap(find.text('Slip Gaji'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Slip Gaji Pribadi'), findsOneWidget);
      expect(find.text('Periode Terbaru · November 2026'), findsOneWidget);

      await tester.tap(find.text('Lihat Rincian Komponen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Rincian Slip Gaji Karyawan'), findsOneWidget);
      expect(find.text('PENDAPATAN'), findsOneWidget);
      expect(find.text('POTONGAN & PAJAK'), findsOneWidget);

      // Dismiss bottom sheet before switching tab
      Navigator.of(
        tester.element(find.text('Rincian Slip Gaji Karyawan')),
      ).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Tab 3: Profil
      await tester.tap(find.text('Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('DATA KEPEGAWAIAN'), findsOneWidget);
      expect(find.text('EMP-010'), findsOneWidget);
      await tester.tap(find.text('Keamanan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Ganti Password Akun'), findsOneWidget);
    },
  );

  testWidgets(
    'AttendanceTab switches smoothly between Utama, Lembur, and Koreksi views',
    (tester) async {
      final api = _AttendanceMockApiClient();
      const user = UserProfile(
        id: 1,
        email: 'fajar@hris.local',
        role: 'employee',
        isActive: true,
      );
      const employee = EmployeeProfile(
        id: 10,
        employeeCode: 'EMP-010',
        fullName: 'Fajar Nugroho',
        email: 'fajar@hris.local',
        departmentName: 'Engineering',
        positionTitle: 'Backend Engineer (Go)',
      );

      // Test on compact 360x780 mobile viewport for overflow safety
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            api: api,
            user: user,
            employee: employee,
            defaultShift: const ShiftInfo(
              id: 2,
              name: 'Shift Siang',
              startTime: '09:00',
              endTime: '18:00',
              lateToleranceMinutes: 15,
            ),
            onEmployeeUpdated: (_) {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Utama view
      expect(find.text('Kantor Pusat Jakarta'), findsOneWidget);
      expect(find.text('Progres Jam Kerja (09:00 - 18:00)'), findsOneWidget);
      expect(find.text('Clock In (GPS)'), findsOneWidget);
      expect(find.text('Clock Out'), findsOneWidget);

      // Scroll down to reveal Quick Services & Segmented Tabs
      await tester.drag(find.text('Clock In (GPS)'), const Offset(0, -360));
      await tester.pump();
      expect(find.text('Riwayat (1)'), findsOneWidget);
      expect(find.text('Lembur (2)'), findsOneWidget);
      expect(find.text('Koreksi (1)'), findsOneWidget);

      // Switch to Lembur view
      await tester.ensureVisible(find.text('Lembur (2)'));
      await tester.pump();
      await tester.tap(find.text('Lembur (2)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Lembur & Koreksi Absensi'), findsOneWidget);
      expect(find.text('Total Bulan Ini'), findsOneWidget);
      expect(find.text('Ajukan Lembur Baru'), findsOneWidget);
      expect(find.text('Batalkan Pengajuan'), findsOneWidget);
      expect(
        find.text('Catatan Approval: Disetujui Manager Engineering'),
        findsOneWidget,
      );

      // Switch to Koreksi view
      await tester.tap(find.text('Koreksi (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Koreksi Absensi'), findsOneWidget);
      expect(find.text('Ajukan Koreksi Baru'), findsOneWidget);
      expect(find.textContaining('Lupa clock-out'), findsOneWidget);
      expect(find.text('Batalkan Pengajuan'), findsOneWidget);
    },
  );

  testWidgets(
    'AttendanceTab immediately displays Jam Masuk matching Clock-In GPS timestamp',
    (tester) async {
      final now = DateTime.now();
      final clockInAt = DateTime(now.year, now.month, now.day, 8, 12);
      final expectedHhMm =
          '${clockInAt.hour.toString().padLeft(2, '0')}:${clockInAt.minute.toString().padLeft(2, '0')}';
      final api = _ClockInFlowApiClient(clockInAt: clockInAt);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AttendanceTab(
              api: api,
              employeeName: 'Fajar Nugroho',
              employeeId: 10,
              locationProvider: () async => const DeviceLocation(
                latitude: -6.225014,
                longitude: 106.809561,
                accuracyMeters: 12,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Belum Absen'), findsOneWidget);
      expect(find.text('$expectedHhMm WIB'), findsNothing);

      await tester.tap(find.text('Clock In (GPS)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(api.lastQueriedEmployeeId, 10);
      expect(find.text('Sedang Bekerja'), findsOneWidget);
      expect(find.text('$expectedHhMm WIB'), findsOneWidget);
      expect(find.text('Siap Clock-In (Dalam Radius)'), findsOneWidget);
    },
  );

  testWidgets(
    'PayslipTab matches mockup: ratio bar, bank strip, status filters, privacy toggle, and detail modal',
    (tester) async {
      final api = _PayslipMockApiClient();
      const employee = EmployeeProfile(
        id: 10,
        employeeCode: 'EMP-010',
        fullName: 'Fajar Nugroho',
        email: 'fajar@hris.local',
        departmentName: 'Engineering',
        positionTitle: 'Backend Engineer (Go)',
        bankName: 'BCA',
        bankAccountNumber: '1234567890',
      );

      // Compact 360x780 viewport verifies overflow safety
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? downloadedPdfName;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PayslipTab(
              api: api,
              employee: employee,
              pdfSaver: (bytes, filename) async {
                downloadedPdfName = filename;
                return 'Tersimpan ($filename)';
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Slip Gaji Pribadi'), findsOneWidget);
      expect(find.text('Periode Terbaru · November 2026'), findsOneWidget);
      expect(find.text('Take Home Pay (Gaji Bersih)'), findsOneWidget);
      expect(find.text('Rasio Bersih vs Potongan'), findsOneWidget);
      expect(find.text('94% Bersih'), findsOneWidget);
      expect(find.text('BCA · ••••7890'), findsOneWidget);
      expect(find.text('Semua (2)'), findsOneWidget);
      expect(find.text('Dibayarkan (1)'), findsOneWidget);
      expect(find.text('Disetujui (1)'), findsOneWidget);
      expect(find.text('2 periode'), findsOneWidget);

      // Filter by Disetujui
      await tester.tap(find.text('Disetujui (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('1 periode'), findsOneWidget);
      expect(find.text('Desember 2026'), findsOneWidget);
      expect(find.text('November 2026'), findsNothing);

      // Restore Semua
      await tester.tap(find.text('Semua (2)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2 periode'), findsOneWidget);

      // Toggle privacy masking
      await tester.tap(find.byTooltip('Sembunyikan Nominal'));
      await tester.pump();
      expect(find.text('Rp ••••••••'), findsWidgets);

      // Open detail bottom sheet and close with Tutup Rincian
      await tester.tap(find.text('Lihat Rincian Komponen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Rincian Slip Gaji Karyawan'), findsOneWidget);
      expect(find.text('Tgl Bayar: 25 Nov 2026'), findsOneWidget);
      expect(find.text('PENDAPATAN'), findsOneWidget);
      expect(find.text('POTONGAN & PAJAK'), findsOneWidget);
      expect(
        find.text('Komposisi Pendapatan (Pokok + Tunjangan + Lembur)'),
        findsOneWidget,
      );
      expect(find.text('Unduh PDF Slip Gaji'), findsOneWidget);
      expect(find.text('Tutup Rincian'), findsOneWidget);

      await tester.ensureVisible(find.text('Unduh PDF Slip Gaji'));
      await tester.tap(find.text('Unduh PDF Slip Gaji'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(downloadedPdfName, 'slip-gaji-november-2026.pdf');
      expect(find.textContaining('Slip gaji PDF siap:'), findsOneWidget);

      await tester.ensureVisible(find.text('Tutup Rincian'));
      await tester.tap(find.text('Tutup Rincian'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Rincian Slip Gaji Karyawan'), findsNothing);
    },
  );

  testWidgets(
    'ProfileTab matches mockup: hero ID card, segmented tabs, privacy mask, password sheet, and HR info',
    (tester) async {
      final api = _FakeHrisApiClient();
      const user = UserProfile(
        id: 1,
        email: 'fajar@hris.local',
        role: 'employee',
        isActive: true,
      );
      const employee = EmployeeProfile(
        id: 10,
        employeeCode: 'EMP-010',
        fullName: 'Fajar Nugroho',
        email: 'fajar@hris.local',
        phone: '08123456789',
        departmentName: 'Engineering',
        positionTitle: 'Backend Engineer (Go)',
        managerName: 'Budi Santoso',
        employmentStatus: 'permanent',
        joinDate: '2023-04-10',
        bankName: 'BCA',
        bankAccountNumber: '1234567890',
        npwp: '12.345.678.9-012.000',
        bpjsKesehatanNo: '000123456789',
        bpjsKetenagakerjaanNo: '9988776655',
      );

      // Compact 360x780 viewport verifies overflow safety
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var currentUser = user;
      var currentEmployee = employee;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setHostState) => ProfileTab(
                api: api,
                user: currentUser,
                employee: currentEmployee,
                onEmployeeUpdated: (updated) {
                  setHostState(() {
                    currentEmployee = updated;
                    if (updated.email.isNotEmpty) {
                      currentUser = currentUser.copyWith(email: updated.email);
                    }
                  });
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Hero + Biodata tab
      expect(find.text('Fajar Nugroho'), findsOneWidget);
      expect(find.text('EMP-010'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('DATA KEPEGAWAIAN'), findsOneWidget);
      expect(find.text('PAYROLL, PAJAK & BPJS'), findsOneWidget);
      expect(find.text('BCA · ••••7890'), findsOneWidget);
      expect(find.text('12.345.678.9-012.000'), findsNothing);

      // Open unified full-screen EditProfileScreen from Biodata
      expect(find.text('Edit Profil'), findsOneWidget);
      await tester.ensureVisible(find.text('Edit Profil'));
      await tester.tap(find.text('Edit Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Edit Profil Karyawan'), findsOneWidget);
      expect(find.text('Identitas & Kontak Akun'), findsOneWidget);
      expect(find.text('Pilih Foto'), findsOneWidget);
      expect(find.text('Data Diri'), findsOneWidget);
      expect(find.text('Payroll & Pajak'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Tersimpan'), findsOneWidget);
      expect(find.text('Simpan Profil'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Email Login & Perusahaan'),
        'fajar.baru@hris.local',
      );
      await tester.pump();
      expect(find.text('1 diubah'), findsOneWidget);

      // Verify switching to Payroll & Pajak + selecting bank chip
      await tester.tap(find.text('Payroll & Pajak'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('Rekening Payroll & Pajak'), findsOneWidget);
      await tester.tap(find.text('Mandiri'));
      await tester.pump();
      expect(find.text('2 diubah'), findsOneWidget);

      await tester.ensureVisible(find.text('Simpan Profil'));
      await tester.tap(find.text('Simpan Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Edit Profil Karyawan'), findsNothing);
      await tester.drag(find.byType(ListView).first, const Offset(0, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('Profil karyawan berhasil diperbarui.'), findsOneWidget);
      expect(find.text('fajar.baru@hris.local'), findsWidgets);

      // Reveal sensitive data
      await tester.ensureVisible(find.text('Tampilkan'));
      await tester.pump();
      await tester.tap(find.text('Tampilkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Samarkan'), findsOneWidget);
      expect(find.text('Mandiri · 1234567890'), findsOneWidget);
      expect(find.text('12.345.678.9-012.000'), findsOneWidget);

      // Switch to Keamanan tab and open Password modal
      await tester.ensureVisible(find.text('Keamanan'));
      await tester.tap(find.text('Keamanan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Kontak Aktif (WhatsApp)'), findsOneWidget);
      expect(find.text('Simpan Nomor HP'), findsOneWidget);
      expect(find.text('Ubah Email, Foto & Biodata'), findsOneWidget);
      expect(find.text('Ganti Password Akun'), findsOneWidget);
      expect(find.text('SESI LOGIN AKTIF (2)'), findsOneWidget);
      expect(find.text('Keluar Perangkat Lain'), findsOneWidget);
      expect(find.text('Saat Ini'), findsOneWidget);

      await tester.tap(find.text('Ganti Password Akun'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Password Saat Ini'), findsOneWidget);
      expect(find.text('Simpan Password'), findsOneWidget);

      await tester.ensureVisible(find.text('Batal'));
      await tester.tap(find.text('Batal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Password Saat Ini'), findsNothing);

      // Switch to Info HR tab
      await tester.tap(find.text('Info HR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Notifikasi HRIS'), findsOneWidget);
      expect(find.text('Cuti Tahunan Disetujui'), findsOneWidget);
      expect(find.text('Tandai Dibaca (1)'), findsOneWidget);
      expect(find.text('Pengumuman Perusahaan'), findsOneWidget);
      expect(find.text('Kalender Hari Libur'), findsOneWidget);
      expect(find.text('Hari Raya Natal'), findsOneWidget);
      expect(find.text('Buka Kalender'), findsOneWidget);

      await tester.ensureVisible(find.text('Buka Kalender'));
      await tester.pump();
      await tester.tap(find.text('Buka Kalender'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.text('Kalender Libur Nasional'), findsOneWidget);
      expect(find.text('Desember 2026'), findsOneWidget);
      expect(find.text('Salin Link Google Calendar'), findsOneWidget);
      await tester.ensureVisible(find.text('Tutup Kalender'));
      await tester.pump();
      await tester.tap(find.text('Tutup Kalender'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Kalender Libur Nasional'), findsNothing);

      // Open full-screen Digital Access Card from Hero footer
      await tester.ensureVisible(find.text('Kartu ID Digital'));
      await tester.pump();
      await tester.tap(find.text('Kartu ID Digital'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Kartu Akses Karyawan'), findsOneWidget);
      expect(find.text('EMPLOYEE PASS'), findsOneWidget);
      expect(find.text('Balik Kartu · QR Besar'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);

      // Flip 3D to back side (large HMAC QR scan mode)
      await tester.tap(find.text('Balik Kartu · QR Besar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 620));
      expect(find.text('HMAC-SHA256'), findsOneWidget);
      expect(find.text('Terverifikasi Digital'), findsOneWidget);
      expect(find.text('Siap Dipindai Gate & Resepsionis'), findsOneWidget);
      expect(find.text('Lihat Sisi Depan'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);

      // Toggle gate brightness mode
      await tester.tap(find.text('Terang'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Navigate back to ProfileTab
      await tester.tap(find.byTooltip('Tutup Kartu ID'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Kartu Akses Karyawan'), findsNothing);
    },
  );

  testWidgets(
    'EditProfileScreen supports photo upload/remove, strength meter, and password change',
    (tester) async {
      final api = _FakeHrisApiClient();
      const user = UserProfile(
        id: 1,
        email: 'fajar@hris.local',
        role: 'employee',
        isActive: true,
      );
      const employee = EmployeeProfile(
        id: 10,
        employeeCode: 'EMP-010',
        fullName: 'Fajar Nugroho',
        email: 'fajar@hris.local',
        phone: '08123456789',
        departmentName: 'Engineering',
        positionTitle: 'Backend Engineer (Go)',
        bankName: 'BCA',
        bankAccountNumber: '1234567890',
      );

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      EditProfileResult? returnedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    final res = await Navigator.of(ctx).push<EditProfileResult>(
                      EditProfileScreen.route(
                        api: api,
                        user: user,
                        employee: employee,
                        onPickAndUploadAvatar: () async =>
                            '/uploads/avatar-new.jpg',
                      ),
                    );
                    returnedResult = res;
                  },
                  child: const Text('Buka Edit'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka Edit'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));

      expect(find.text('Edit Profil Karyawan'), findsOneWidget);
      expect(find.text('Data Kepegawaian (Dikelola HR)'), findsOneWidget);

      // Upload new photo -> shows Hapus button & increments dirty badge
      await tester.tap(find.text('Pilih Foto'));
      await tester.pump();
      expect(find.text('Hapus'), findsOneWidget);
      expect(find.text('1 diubah'), findsOneWidget);

      // Switch to Password tab and verify live strength meter + changePassword
      await tester.tap(find.text('Password'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('Ganti Password Akun'), findsOneWidget);
      expect(find.text('Belum diisi'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Password Saat Ini'),
        'OldPass123',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password Baru (min. 8 karakter)'),
        'Nusantara#2026',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Konfirmasi Password Baru'),
        'Nusantara#2026',
      );
      await tester.pump();

      expect(find.text('Sangat Kuat'), findsOneWidget);
      expect(find.text('✓ Konfirmasi password cocok'), findsOneWidget);

      await tester.tap(find.text('Simpan Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));

      expect(returnedResult, isNotNull);
      expect(returnedResult!.passwordChanged, isTrue);
      expect(returnedResult!.employee?.avatarUrl, '/uploads/avatar-new.jpg');
      expect(api.lastChangedOldPassword, 'OldPass123');
      expect(api.lastChangedNewPassword, 'Nusantara#2026');
    },
  );

  testWidgets(
    'AttendanceTab selfie picker supports camera and rejects gallery photos older than 1 day',
    (tester) async {
      final api = _ClockInFlowApiClient(clockInAt: DateTime.now());
      var returnOldGallery = true;

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AttendanceTab(
              api: api,
              employeeName: 'Fajar Nugroho',
              employeeId: 10,
              selfiePicker: (source) async {
                if (source == ImageSource.gallery) {
                  return _FakeSelfieXFile(
                    name: returnOldGallery
                        ? 'old-gallery.jpg'
                        : 'fresh-gallery.jpg',
                    modifiedAt: returnOldGallery
                        ? DateTime.now().subtract(const Duration(days: 2))
                        : DateTime.now().subtract(const Duration(hours: 2)),
                  );
                }
                return _FakeSelfieXFile(
                  name: 'camera-selfie.jpg',
                  modifiedAt: DateTime.now(),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Pick from gallery with photo > 1 day old -> rejected
      await tester.tap(find.text('Ambil Selfie Check-In (Opsional)'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih Sumber Foto Selfie'), findsOneWidget);
      await tester.tap(find.text('Pilih dari Galeri'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Foto dari galeri sudah lebih dari 1 hari'),
        findsOneWidget,
      );
      expect(find.text('Selfie siap: old-gallery.jpg'), findsNothing);

      // 2. Pick from gallery with photo <= 1 day old -> accepted
      returnOldGallery = false;
      await tester.ensureVisible(find.text('Ambil Selfie Check-In (Opsional)'));
      await tester.pump();
      await tester.tap(find.text('Ambil Selfie Check-In (Opsional)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih dari Galeri'));
      await tester.pumpAndSettle();
      await tester.pump();

      expect(find.text('Selfie siap: fresh-gallery.jpg'), findsOneWidget);
    },
  );

  testWidgets(
    'HomeShell shows 5th Approval tab for manager and approves pending request',
    (tester) async {
      final api = _FakeHrisApiClient();
      const managerUser = UserProfile(
        id: 2,
        email: 'budi@hris.local',
        role: 'manager',
        isActive: true,
      );
      const managerEmp = EmployeeProfile(
        id: 20,
        employeeCode: 'EMP-002',
        fullName: 'Budi Santoso',
        email: 'budi@hris.local',
        departmentName: 'Engineering',
        positionTitle: 'Engineering Manager',
      );

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            api: api,
            user: managerUser,
            employee: managerEmp,
            onEmployeeUpdated: (_) {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.text('Approval'), findsOneWidget);
      await tester.tap(find.text('Approval'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      expect(find.text('Pusat Approval Tim'), findsOneWidget);
      expect(find.text('Nadia Putri'), findsOneWidget);
      expect(find.text('Setujui'), findsOneWidget);

      await tester.tap(find.text('Setujui'));
      await tester.pumpAndSettle();
      expect(find.text('Setujui Pengajuan?'), findsOneWidget);

      await tester.tap(find.text('Konfirmasi Setujui'));
      await tester.pumpAndSettle();

      expect(api.lastApprovalDecision, '101:approve');
      expect(
        find.text('Pengajuan Nadia Putri berhasil disetujui.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'HomeShell shows Tim directory tab for employee and opens contact sheet',
    (tester) async {
      final api = _FakeHrisApiClient();
      const empUser = UserProfile(
        id: 1,
        email: 'fajar@hris.local',
        role: 'employee',
        isActive: true,
      );
      const emp = EmployeeProfile(
        id: 10,
        employeeCode: 'EMP-010',
        fullName: 'Fajar Nugroho',
        email: 'fajar@hris.local',
        departmentName: 'Engineering',
        positionTitle: 'Backend Engineer',
        managerName: 'Budi Santoso',
      );

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            api: api,
            user: empUser,
            employee: emp,
            onEmployeeUpdated: (_) {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.text('Tim'), findsOneWidget);
      await tester.tap(find.text('Tim'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      expect(find.text('Direktori & Tim Kerja'), findsOneWidget);
      expect(find.text('Sedang Cuti Hari Ini'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsWidgets);

      await tester.tap(find.text('Budi Santoso').last);
      await tester.pumpAndSettle();
      expect(find.text('Salin Email'), findsOneWidget);
      expect(find.text('Salin No. HP'), findsOneWidget);
    },
  );
}

class _FakeSelfieXFile extends XFile {
  _FakeSelfieXFile({
    required String name,
    required DateTime modifiedAt,
  })  : _fileName = name,
        _modifiedAt = modifiedAt,
        super.fromData(Uint8List.fromList([1, 2, 3]), name: name);

  final String _fileName;
  final DateTime _modifiedAt;

  @override
  String get name => _fileName;

  @override
  Future<DateTime> lastModified() async => _modifiedAt;
}

class _PayslipMockApiClient extends _FakeHrisApiClient {
  @override
  Future<List<PayrollSlip>> getMyPayslips() async => [
    PayrollSlip.fromJson({
      'id': 11,
      'payroll_period': {
        'period_name': 'November 2026',
        'pay_date': '2026-11-25',
      },
      'base_salary': 14500000,
      'total_allowances': 1650000,
      'overtime_pay': 450000,
      'gross_salary': 16600000,
      'bpjs_deduction': 410000,
      'tax_pph21': 580000,
      'total_deductions': 990000,
      'net_salary': 15610000,
      'status': 'paid',
      'items': [
        {
          'component_name': 'Gaji Pokok',
          'component_type': 'earning',
          'amount': 14500000,
        },
        {
          'component_name': 'Tunjangan Jabatan & Transport',
          'component_type': 'earning',
          'amount': 1650000,
        },
        {
          'component_name': 'Upah Lembur (4.0 Jam)',
          'component_type': 'earning',
          'amount': 450000,
        },
        {
          'component_name': 'BPJS Kesehatan & Ketenagakerjaan',
          'component_type': 'deduction',
          'amount': 410000,
        },
        {
          'component_name': 'Pajak Penghasilan (PPh 21)',
          'component_type': 'deduction',
          'amount': 580000,
        },
      ],
    }),
    PayrollSlip.fromJson({
      'id': 12,
      'payroll_period': {
        'period_name': 'Desember 2026',
        'pay_date': '2026-12-24',
      },
      'base_salary': 14500000,
      'total_allowances': 1650000,
      'overtime_pay': 180000,
      'gross_salary': 16330000,
      'bpjs_deduction': 410000,
      'tax_pph21': 540000,
      'total_deductions': 950000,
      'net_salary': 15380000,
      'status': 'approved',
      'items': [],
    }),
  ];
}

class _ClockInFlowApiClient extends _FakeHrisApiClient {
  _ClockInFlowApiClient({required this.clockInAt});

  final DateTime clockInAt;
  final List<AttendanceRecord> _stored = [];
  int? lastQueriedEmployeeId;

  @override
  Future<List<AttendanceRecord>> getAttendances({int? employeeId}) async {
    lastQueriedEmployeeId = employeeId;
    return List<AttendanceRecord>.from(_stored);
  }

  @override
  Future<AttendanceRecord> clockIn({
    required double lat,
    required double lng,
    String? photoUrl,
    String? notes,
  }) async {
    // Simulate cloud server sending UTC date & timestamp
    final utcClockIn = clockInAt.toUtc();
    final record = AttendanceRecord.fromJson({
      'id': 99,
      'attendance_date': utcClockIn.toIso8601String(),
      'clock_in': utcClockIn.toIso8601String(),
      'status': 'present',
      'work_minutes': 0,
      'overtime_minutes': 0,
      'clock_in_distance_meters': 24,
    });
    _stored.insert(0, record);
    return record;
  }
}

class _AttendanceMockApiClient extends _FakeHrisApiClient {
  @override
  Future<List<OvertimeRequest>> getOvertimes({
    bool mine = false,
    int? employeeId,
  }) async {
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    return [
      OvertimeRequest.fromJson({
        'id': 1,
        'overtime_date': '$y-$m-01',
        'start_time': '17:30:00',
        'end_time': '20:00:00',
        'duration_minutes': 150,
        'reason': 'Deploy API Payroll V2',
        'status': 'pending_manager',
      }),
      OvertimeRequest.fromJson({
        'id': 2,
        'overtime_date': '$y-$m-02',
        'start_time': '18:00:00',
        'end_time': '19:30:00',
        'duration_minutes': 90,
        'reason': 'Closing rekonsiliasi data absensi',
        'status': 'approved',
        'decision_comment': 'Disetujui Manager Engineering',
      }),
    ];
  }

  @override
  Future<List<AttendanceCorrection>> getCorrections({
    bool mine = false,
    int? employeeId,
  }) async => [
    AttendanceCorrection.fromJson({
      'id': 1,
      'attendance_date': '2026-11-27',
      'requested_clock_in': '2026-11-27T08:00:00+07:00',
      'requested_clock_out': '2026-11-27T17:15:00+07:00',
      'reason': 'Lupa clock-out setelah meeting klien',
      'status': 'pending_hr',
    }),
  ];
}
