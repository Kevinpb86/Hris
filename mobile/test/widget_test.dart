import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/login_screen.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/services/location_service.dart';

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
        }
      ],
    });
    expect(slip.periodName, 'November 2026');
    expect(slip.netSalary, 15440000);
    expect(slip.items.length, 1);
  });

  testWidgets('LoginScreen renders employee login form', (tester) async {
    final api = HrisApiClient(baseUrl: 'http://10.0.2.2:8080/api/v1');
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          api: api,
          onAuthenticated: (_) {},
        ),
      ),
    );

    expect(find.text('HRIS Mobile'), findsOneWidget);
    expect(find.text('Masuk Akun Karyawan'), findsOneWidget);
    expect(find.text('Isi Akun Demo Employee'), findsOneWidget);
  });
}
