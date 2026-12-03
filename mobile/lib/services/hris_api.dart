import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:hris_mobile/models/hris_models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class HrisApiClient {
  HrisApiClient({
    required this.baseUrl,
    this.token,
    http.Client? client,
  }) : _client = client ?? http.Client();

  String baseUrl;
  String? token;
  final http.Client _client;

  Map<String, String> _headers({bool hasBody = false}) {
    final map = <String, String>{
      'Accept': 'application/json',
    };
    if (hasBody) {
      map['Content-Type'] = 'application/json';
    }
    if (token != null && token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $token';
    }
    return map;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    late final http.Response res;
    try {
      final encoded = body != null ? jsonEncode(body) : null;
      switch (method) {
        case 'GET':
          res = await _client
              .get(uri, headers: _headers())
              .timeout(const Duration(seconds: 12));
          break;
        case 'POST':
          res = await _client
              .post(uri, headers: _headers(hasBody: true), body: encoded)
              .timeout(const Duration(seconds: 12));
          break;
        case 'PUT':
          res = await _client
              .put(uri, headers: _headers(hasBody: true), body: encoded)
              .timeout(const Duration(seconds: 12));
          break;
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }
    } on http.ClientException {
      throw ApiException(
        'Tidak dapat terhubung ke server ($baseUrl). Pastikan backend Golang aktif dan alamat server benar.',
      );
    } catch (err) {
      if (err is ApiException) rethrow;
      throw ApiException('Koneksi gagal: $err');
    }

    return _unwrapResponse(res.statusCode, res.body);
  }

  dynamic _unwrapResponse(int statusCode, String rawBody) {
    Map<String, dynamic> parsed = <String, dynamic>{};
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) {
        parsed = decoded;
      }
    } catch (_) {
      // Fallback handled below using HTTP status code.
    }

    if (statusCode < 200 || statusCode >= 300 || parsed['success'] == false) {
      final msg =
          parsed['message']?.toString() ?? 'Permintaan gagal ($statusCode)';
      throw ApiException(msg, statusCode: statusCode);
    }

    return parsed['data'];
  }

  Future<String> uploadBytes(Uint8List bytes, String filename) async {
    final uri = Uri.parse('$baseUrl/uploads');
    final req = http.MultipartRequest('POST', uri);
    if (token != null && token!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    req.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    try {
      final streamed = await _client.send(req).timeout(const Duration(seconds: 20));
      final body = await streamed.stream.bytesToString();
      final data = _unwrapResponse(streamed.statusCode, body) as Map<String, dynamic>;
      return data['url']?.toString() ?? '';
    } on http.ClientException {
      throw ApiException('Gagal mengunggah berkas ke server ($baseUrl).');
    }
  }

  Future<AuthSession> login(String email, String password) async {
    final data = await _request(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
    ) as Map<String, dynamic>;

    final jwt = data['token']?.toString() ?? '';
    final user = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    final empJson = data['employee'] as Map<String, dynamic>?;
    token = jwt;

    return AuthSession(
      token: jwt,
      user: user,
      employee: empJson != null ? EmployeeProfile.fromJson(empJson) : null,
    );
  }

  Future<({UserProfile user, EmployeeProfile? employee})> getMe() async {
    final data = await _request('GET', '/auth/me') as Map<String, dynamic>;
    final user = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    final empJson = data['employee'] as Map<String, dynamic>?;
    return (
      user: user,
      employee: empJson != null ? EmployeeProfile.fromJson(empJson) : null,
    );
  }

  Future<EmployeeProfile> updateProfile(String phone) async {
    final data = await _request(
      'PUT',
      '/auth/me',
      body: {'phone': phone},
    ) as Map<String, dynamic>;
    return EmployeeProfile.fromJson(data);
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    await _request(
      'POST',
      '/auth/change-password',
      body: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
  }

  Future<OfficeLocation> getOfficeLocation() async {
    final data = await _request('GET', '/attendances/office-location')
        as Map<String, dynamic>;
    return OfficeLocation.fromJson(data);
  }

  Future<List<AttendanceRecord>> getAttendances({int? employeeId}) async {
    final path = employeeId != null
        ? '/attendances?employee_id=$employeeId'
        : '/attendances';
    final data = await _request('GET', path) as List<dynamic>;
    return data
        .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AttendanceRecord> clockIn({
    required double lat,
    required double lng,
    String? photoUrl,
    String? notes,
  }) async {
    final data = await _request(
      'POST',
      '/attendances/clock-in',
      body: {
        'lat': lat,
        'lng': lng,
        'photo_url': photoUrl,
        'notes': notes ?? 'Clock-in GPS via Flutter Mobile',
      },
    ) as Map<String, dynamic>;
    return AttendanceRecord.fromJson(data);
  }

  Future<AttendanceRecord> clockOut() async {
    final data = await _request('POST', '/attendances/clock-out')
        as Map<String, dynamic>;
    return AttendanceRecord.fromJson(data);
  }

  Future<List<LeaveType>> getLeaveTypes() async {
    final data = await _request('GET', '/leaves/types') as List<dynamic>;
    return data
        .map((e) => LeaveType.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<LeaveBalance>> getLeaveBalances() async {
    final data = await _request('GET', '/leaves/balances') as List<dynamic>;
    return data
        .map((e) => LeaveBalance.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<LeaveRequest>> getLeaveRequests() async {
    final data = await _request('GET', '/leaves') as List<dynamic>;
    return data
        .map((e) => LeaveRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<LeaveRequest> createLeaveRequest({
    required int leaveTypeId,
    required String startDate,
    required String endDate,
    required String reason,
    String? attachmentUrl,
  }) async {
    final data = await _request(
      'POST',
      '/leaves',
      body: {
        'leave_type_id': leaveTypeId,
        'start_date': startDate,
        'end_date': endDate,
        'reason': reason,
        'attachment_url': attachmentUrl,
      },
    ) as Map<String, dynamic>;
    return LeaveRequest.fromJson(data);
  }

  Future<void> cancelLeaveRequest(int id) async {
    await _request('POST', '/leaves/$id/cancel');
  }

  Future<List<OvertimeRequest>> getOvertimes() async {
    final data = await _request('GET', '/overtimes') as List<dynamic>;
    return data
        .map((e) => OvertimeRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<OvertimeRequest> createOvertime({
    required String overtimeDate,
    required String startTime,
    required String endTime,
    required String reason,
  }) async {
    final data = await _request(
      'POST',
      '/overtimes',
      body: {
        'overtime_date': overtimeDate,
        'start_time': startTime,
        'end_time': endTime,
        'reason': reason,
      },
    ) as Map<String, dynamic>;
    return OvertimeRequest.fromJson(data);
  }

  Future<void> cancelOvertime(int id) async {
    await _request('POST', '/overtimes/$id/cancel');
  }

  Future<List<AttendanceCorrection>> getCorrections() async {
    final data = await _request('GET', '/attendance-corrections') as List<dynamic>;
    return data
        .map((e) => AttendanceCorrection.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AttendanceCorrection> createCorrection({
    required String attendanceDate,
    required String requestedClockIn,
    String? requestedClockOut,
    required String reason,
  }) async {
    final data = await _request(
      'POST',
      '/attendance-corrections',
      body: {
        'attendance_date': attendanceDate,
        'requested_clock_in': requestedClockIn,
        'requested_clock_out': requestedClockOut,
        'reason': reason,
      },
    ) as Map<String, dynamic>;
    return AttendanceCorrection.fromJson(data);
  }

  Future<List<PayrollSlip>> getMyPayslips() async {
    final data = await _request('GET', '/payroll/my') as List<dynamic>;
    return data
        .map((e) => PayrollSlip.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<AnnouncementItem>> getAnnouncements() async {
    final data = await _request('GET', '/announcements') as List<dynamic>;
    return data
        .map((e) => AnnouncementItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<HolidayItem>> getHolidays() async {
    final data = await _request('GET', '/holidays') as List<dynamic>;
    return data
        .map((e) => HolidayItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
