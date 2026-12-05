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
        case 'DELETE':
          res = await _client
              .delete(uri, headers: _headers())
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

  String? resolveMediaUrl(String? path) {
    final trimmed = path?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final parsed = Uri.tryParse(baseUrl);
    if (parsed == null || !parsed.hasAuthority) return trimmed;
    final origin = '${parsed.scheme}://${parsed.authority}';
    return '$origin${trimmed.startsWith('/') ? trimmed : '/$trimmed'}';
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

  Future<AuthSession> login(
    String email,
    String password, {
    String? deviceName,
  }) async {
    final data = await _request(
      'POST',
      '/auth/login',
      body: {
        'email': email,
        'password': password,
        if (deviceName != null && deviceName.isNotEmpty)
          'device_name': deviceName,
      },
    ) as Map<String, dynamic>;

    final jwt = data['token']?.toString() ?? '';
    final user = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    final empJson = data['employee'] as Map<String, dynamic>?;
    final shiftJson = data['default_shift'] as Map<String, dynamic>?;
    token = jwt;

    return AuthSession(
      token: jwt,
      user: user,
      employee: empJson != null ? EmployeeProfile.fromJson(empJson) : null,
      defaultShift: shiftJson != null ? ShiftInfo.fromJson(shiftJson) : null,
    );
  }

  Future<({UserProfile user, EmployeeProfile? employee, ShiftInfo? defaultShift})>
      getMe() async {
    final data = await _request('GET', '/auth/me') as Map<String, dynamic>;
    final user = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    final empJson = data['employee'] as Map<String, dynamic>?;
    final shiftJson = data['default_shift'] as Map<String, dynamic>?;
    return (
      user: user,
      employee: empJson != null ? EmployeeProfile.fromJson(empJson) : null,
      defaultShift: shiftJson != null ? ShiftInfo.fromJson(shiftJson) : null,
    );
  }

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
  }) async {
    final payload = <String, dynamic>{};
    if (fullName != null) payload['full_name'] = fullName;
    if (email != null) payload['email'] = email;
    if (phone != null) payload['phone'] = phone;
    if (avatarUrl != null) payload['avatar_url'] = avatarUrl;
    if (bankName != null) payload['bank_name'] = bankName;
    if (bankAccountNumber != null) {
      payload['bank_account_number'] = bankAccountNumber;
    }
    if (npwp != null) payload['npwp'] = npwp;
    if (bpjsKesehatanNo != null) {
      payload['bpjs_kesehatan_no'] = bpjsKesehatanNo;
    }
    if (bpjsKetenagakerjaanNo != null) {
      payload['bpjs_ketenagakerjaan_no'] = bpjsKetenagakerjaanNo;
    }
    final data = await _request(
      'PUT',
      '/auth/me',
      body: payload,
    ) as Map<String, dynamic>;
    return EmployeeProfile.fromJson(data);
  }

  Future<PublicCompanyProfile> getPublicCompanyProfile() async {
    final data = await _request('GET', '/public/company-profile')
        as Map<String, dynamic>;
    return PublicCompanyProfile.fromJson(data);
  }

  Future<void> logout() async {
    await _request('POST', '/auth/logout');
  }

  Future<List<UserSessionInfo>> getSessions() async {
    final data = await _request('GET', '/auth/sessions') as List<dynamic>;
    return data
        .map((e) => UserSessionInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> revokeSession(int id) async {
    await _request('DELETE', '/auth/sessions/$id');
  }

  Future<void> logoutAllOther() async {
    await _request('POST', '/auth/logout-all');
  }

  Future<DigitalIdCard> getDigitalIdCard() async {
    final data =
        await _request('GET', '/employees/me/id-card') as Map<String, dynamic>;
    return DigitalIdCard.fromJson(data);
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

  String _withFilter(String path, {bool mine = false, int? employeeId}) {
    final params = <String, String>{};
    if (mine) params['mine'] = 'true';
    if (employeeId != null && employeeId > 0) {
      params['employee_id'] = employeeId.toString();
    }
    if (params.isEmpty) return path;
    return '$path?${Uri(queryParameters: params).query}';
  }

  Future<List<LeaveBalance>> getLeaveBalances({bool mine = false}) async {
    final data = await _request(
      'GET',
      _withFilter('/leaves/balances', mine: mine),
    ) as List<dynamic>;
    return data
        .map((e) => LeaveBalance.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<LeaveRequest>> getLeaveRequests({
    bool mine = false,
    int? employeeId,
  }) async {
    final data = await _request(
      'GET',
      _withFilter('/leaves', mine: mine, employeeId: employeeId),
    ) as List<dynamic>;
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

  Future<List<OvertimeRequest>> getOvertimes({
    bool mine = false,
    int? employeeId,
  }) async {
    final data = await _request(
      'GET',
      _withFilter('/overtimes', mine: mine, employeeId: employeeId),
    ) as List<dynamic>;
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

  Future<List<AttendanceCorrection>> getCorrections({
    bool mine = false,
    int? employeeId,
  }) async {
    final data = await _request(
      'GET',
      _withFilter('/attendance-corrections', mine: mine, employeeId: employeeId),
    ) as List<dynamic>;
    return data
        .map((e) => AttendanceCorrection.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> cancelCorrection(int id) async {
    await _request('POST', '/attendance-corrections/$id/cancel');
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

  Future<Uint8List> getPayslipPdfBytes(int payrollId) async {
    final uri = Uri.parse('$baseUrl/payroll/my/$payrollId/pdf');
    late final http.Response res;
    try {
      res = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/pdf',
              if (token != null && token!.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));
    } on http.ClientException {
      throw ApiException('Gagal mengunduh PDF slip gaji ($baseUrl).');
    } catch (err) {
      throw ApiException('Unduh PDF gagal: $err');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      _unwrapResponse(res.statusCode, res.body);
    }
    return res.bodyBytes;
  }

  Future<NotificationFeed> getNotifications() async {
    final data = await _request('GET', '/notifications') as Map<String, dynamic>;
    return NotificationFeed.fromJson(data);
  }

  Future<void> markNotificationRead(int id) async {
    await _request('POST', '/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _request('POST', '/notifications/read-all');
  }

  Future<void> registerDeviceToken({
    required String platform,
    required String deviceToken,
  }) async {
    await _request(
      'POST',
      '/devices/token',
      body: {'platform': platform, 'token': deviceToken},
    );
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

  Future<List<DirectoryMember>> getDirectory() async {
    final data = await _request('GET', '/directory') as List<dynamic>;
    return data
        .map((e) => DirectoryMember.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ApprovalItem>> getApprovals({String status = 'pending'}) async {
    final data =
        await _request('GET', '/approvals?status=$status') as List<dynamic>;
    return data
        .map((e) => ApprovalItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> decideApproval({
    required int id,
    required String action,
    String? comment,
  }) async {
    await _request(
      'POST',
      '/approvals/$id/decide',
      body: {
        'action': action,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      },
    );
  }
}
