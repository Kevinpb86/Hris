import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/main.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/company_profile_screen.dart';
import 'package:hris_mobile/screens/login_screen.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    'CompanyProfileScreen renders company overview and Login Karyawan CTA',
    (tester) async {
      var openedLogin = false;
      tester.view.physicalSize = const Size(390, 844);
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
      expect(find.text('Tentang Perusahaan'), findsOneWidget);
      expect(find.text('Layanan Portal Karyawan'), findsOneWidget);
      expect(find.text('Login Karyawan'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);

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
}
