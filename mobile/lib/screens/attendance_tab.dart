import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:hris_mobile/theme/app_theme.dart';

class AttendanceTab extends StatefulWidget {
  const AttendanceTab({
    super.key,
    required this.api,
    required this.employeeName,
  });

  final HrisApiClient api;
  final String employeeName;

  @override
  State<AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<AttendanceTab> {
  bool _loading = true;
  bool _acting = false;
  bool _locating = false;
  int _subTab = 0; // 0: Log, 1: Lembur, 2: Koreksi
  OfficeLocation? _office;
  DeviceLocation? _myLocation;
  XFile? _selfieFile;
  List<AttendanceRecord> _records = [];
  List<OvertimeRequest> _overtimes = [];
  List<AttendanceCorrection> _corrections = [];
  AnnouncementItem? _pinnedAnnouncement;
  String? _feedback;
  bool _isError = false;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
    _loadAll();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _isError = false;
    });
    try {
      final results = await Future.wait([
        widget.api.getAttendances(),
        widget.api.getOfficeLocation().catchError(
              (_) => const OfficeLocation(
                id: 0,
                name: 'Kantor Pusat',
                latitude: 0,
                longitude: 0,
                radiusMeters: 200,
                enforceGeofence: true,
              ),
            ),
        widget.api.getOvertimes().catchError((_) => <OvertimeRequest>[]),
        widget.api.getCorrections().catchError((_) => <AttendanceCorrection>[]),
        widget.api.getAnnouncements().catchError((_) => <AnnouncementItem>[]),
      ]);
      if (!mounted) return;
      final announcements = results[4] as List<AnnouncementItem>;
      AnnouncementItem? pinned;
      for (final a in announcements) {
        if (a.isPinned) {
          pinned = a;
          break;
        }
      }
      pinned ??= announcements.isNotEmpty ? announcements.first : null;

      setState(() {
        _records = results[0] as List<AttendanceRecord>;
        final loadedOffice = results[1] as OfficeLocation;
        _office = loadedOffice.id > 0 ? loadedOffice : null;
        _overtimes = results[2] as List<OvertimeRequest>;
        _corrections = results[3] as List<AttendanceCorrection>;
        _pinnedAnnouncement = pinned;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _pickSelfie() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: kIsWeb ? ImageSource.gallery : ImageSource.camera,
        imageQuality: 70,
        maxWidth: 1080,
      );
      if (picked != null && mounted) {
        setState(() => _selfieFile = picked);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = 'Gagal mengambil foto selfie: $err';
      });
    }
  }

  Future<void> _detectGps() async {
    setState(() {
      _locating = true;
      _feedback = null;
      _isError = false;
    });
    try {
      final loc = await LocationService.getCurrentLocation();
      if (!mounted) return;
      setState(() => _myLocation = loc);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _locating = false);
      }
    }
  }

  Future<void> _clockIn() async {
    setState(() {
      _acting = true;
      _feedback = null;
      _isError = false;
    });
    try {
      final loc = await LocationService.getCurrentLocation();
      if (!mounted) return;
      setState(() => _myLocation = loc);

      String? photoUrl;
      if (_selfieFile != null) {
        final bytes = await _selfieFile!.readAsBytes();
        photoUrl = await widget.api.uploadBytes(bytes, _selfieFile!.name);
      }

      final created = await widget.api.clockIn(
        lat: loc.latitude,
        lng: loc.longitude,
        photoUrl: photoUrl,
      );
      if (!mounted) return;
      final distText = created.clockInDistanceMeters != null
          ? ' (${LocationService.formatDistance(created.clockInDistanceMeters!)} dari kantor)'
          : '';
      setState(() {
        _selfieFile = null;
        _isError = false;
        _feedback = 'Clock-In GPS berhasil dicatat$distText.';
      });
      await _loadAll();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _acting = false);
      }
    }
  }

  Future<void> _clockOut() async {
    setState(() {
      _acting = true;
      _feedback = null;
      _isError = false;
    });
    try {
      await widget.api.clockOut();
      if (!mounted) return;
      setState(() {
        _isError = false;
        _feedback = 'Clock-Out berhasil dicatat.';
      });
      await _loadAll();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _acting = false);
      }
    }
  }

  Future<void> _openOvertimeModal() async {
    DateTime otDate = DateTime.now();
    TimeOfDay startT = const TimeOfDay(hour: 17, minute: 30);
    TimeOfDay endT = const TimeOfDay(hour: 19, minute: 30);
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;
    String? modalError;

    String fmtTod(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ajukan Lembur Baru',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                if (modalError != null) ...[
                  Text(
                    modalError!,
                    style: const TextStyle(color: AppColors.rose, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: otDate,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (d != null) setModalState(() => otDate = d);
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(
                    'Tanggal: ${DateFormat('dd MMM yyyy').format(otDate)}',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: startT,
                          );
                          if (t != null) setModalState(() => startT = t);
                        },
                        child: Text('Mulai: ${fmtTod(startT)}'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: endT,
                          );
                          if (t != null) setModalState(() => endT = t);
                        },
                        child: Text('Selesai: ${fmtTod(endT)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Pekerjaan / Alasan Lembur',
                  ),
                  validator: (v) => v == null || v.trim().length < 5
                      ? 'Minimal 5 karakter'
                      : null,
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setModalState(() {
                            submitting = true;
                            modalError = null;
                          });
                          try {
                            await widget.api.createOvertime(
                              overtimeDate:
                                  DateFormat('yyyy-MM-dd').format(otDate),
                              startTime: fmtTod(startT),
                              endTime: fmtTod(endT),
                              reason: reasonCtrl.text.trim(),
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop(true);
                          } catch (err) {
                            setModalState(() {
                              modalError = err.toString();
                              submitting = false;
                            });
                          }
                        },
                  child: const Text('Kirim Pengajuan Lembur'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    reasonCtrl.dispose();
    if (saved == true && mounted) {
      setState(() {
        _isError = false;
        _subTab = 1;
        _feedback = 'Pengajuan lembur berhasil dikirim.';
      });
      await _loadAll();
    }
  }

  Future<void> _openCorrectionModal() async {
    DateTime attDate = DateTime.now();
    TimeOfDay inTime = const TimeOfDay(hour: 8, minute: 0);
    TimeOfDay outTime = const TimeOfDay(hour: 17, minute: 0);
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;
    String? modalError;

    String fmtTod(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ajukan Koreksi Absensi',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                if (modalError != null) ...[
                  Text(
                    modalError!,
                    style: const TextStyle(color: AppColors.rose, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: attDate,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (d != null) setModalState(() => attDate = d);
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(
                    'Tanggal: ${DateFormat('dd MMM yyyy').format(attDate)}',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: inTime,
                          );
                          if (t != null) setModalState(() => inTime = t);
                        },
                        child: Text('Masuk: ${fmtTod(inTime)}'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: outTime,
                          );
                          if (t != null) setModalState(() => outTime = t);
                        },
                        child: Text('Pulang: ${fmtTod(outTime)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Alasan Koreksi',
                  ),
                  validator: (v) => v == null || v.trim().length < 5
                      ? 'Minimal 5 karakter'
                      : null,
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setModalState(() {
                            submitting = true;
                            modalError = null;
                          });
                          try {
                            await widget.api.createCorrection(
                              attendanceDate:
                                  DateFormat('yyyy-MM-dd').format(attDate),
                              requestedClockIn: fmtTod(inTime),
                              requestedClockOut: fmtTod(outTime),
                              reason: reasonCtrl.text.trim(),
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop(true);
                          } catch (err) {
                            setModalState(() {
                              modalError = err.toString();
                              submitting = false;
                            });
                          }
                        },
                  child: const Text('Kirim Koreksi Absensi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    reasonCtrl.dispose();
    if (saved == true && mounted) {
      setState(() {
        _isError = false;
        _subTab = 2;
        _feedback = 'Pengajuan koreksi absensi berhasil dikirim.';
      });
      await _loadAll();
    }
  }

  Future<void> _cancelOvertime(int id) async {
    try {
      await widget.api.cancelOvertime(id);
      if (!mounted) return;
      setState(() {
        _isError = false;
        _feedback = 'Pengajuan lembur dibatalkan.';
      });
      await _loadAll();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    }
  }

  AttendanceRecord? _todayRecord() {
    final todayKey = DateFormat('yyyy-MM-dd').format(_now);
    for (final rec in _records) {
      if (rec.attendanceDate.startsWith(todayKey)) {
        return rec;
      }
    }
    return null;
  }

  String _formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return '--:--';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return '--:--';
    return DateFormat('HH:mm').format(parsed.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final office = _office;
    final myLoc = _myLocation;
    int? previewDistance;
    bool? insideRadius;
    if (office != null && myLoc != null) {
      previewDistance = LocationService.calculateDistanceMeters(
        myLoc.latitude,
        myLoc.longitude,
        office.latitude,
        office.longitude,
      );
      insideRadius = previewDistance <= office.radiusMeters;
    }

    final today = _todayRecord();
    final todayClockIn = _formatTime(today?.clockIn);
    final todayClockOut = _formatTime(today?.clockOut);

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (_pinnedAnnouncement != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFC7D2FE)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.campaign_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pinnedAnnouncement!.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _pinnedAnnouncement!.content,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          if (_feedback != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isError ? AppColors.roseSoft : AppColors.emeraldSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _isError
                      ? const Color(0xFFFECDD3)
                      : const Color(0xFFA7F3D0),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isError
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_outline_rounded,
                    color: _isError ? AppColors.rose : AppColors.emerald,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _feedback!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _isError
                            ? const Color(0xFFBE123C)
                            : const Color(0xFF047857),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Live Digital Clock & Action Hero Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primaryDark,
                  AppColors.primary,
                  AppColors.accentBlue,
                ],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x2E4F46E5),
                  blurRadius: 22,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      DateFormat('EEEE, dd MMM yyyy').format(_now),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Shift 08:00 - 17:00',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  DateFormat('HH:mm:ss').format(_now),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Jam Masuk',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              todayClockIn,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Jam Pulang',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                todayClockOut,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Selfie Check-In Selector
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _pickSelfie,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.camera_alt_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selfieFile != null
                                ? 'Selfie siap: ${_selfieFile!.name}'
                                : 'Ambil Selfie Check-In (Opsional)',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_selfieFile != null)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _acting ? null : _clockIn,
                        icon: _acting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.login_rounded, size: 18),
                        label: const Text('Clock In (GPS)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryDark,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _acting ? null : _clockOut,
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Clock Out'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Geofence Radar Card
          ModernCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.radar_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            office?.name ?? 'Lokasi Kantor',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            office != null
                                ? 'Batas radius absensi: ${office.radiusMeters} m'
                                : 'Geofence aktif',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _locating ? null : _detectGps,
                      icon: _locating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 16),
                      label: Text(_locating ? 'GPS...' : 'Cek GPS'),
                    ),
                  ],
                ),
                if (myLoc != null && previewDistance != null && office != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: insideRadius == true
                          ? AppColors.emeraldSoft
                          : AppColors.roseSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              insideRadius == true
                                  ? 'Siap Clock-In (Dalam Radius)'
                                  : 'Di Luar Radius Kantor',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: insideRadius == true
                                    ? AppColors.emerald
                                    : AppColors.rose,
                              ),
                            ),
                            Text(
                              '${LocationService.formatDistance(previewDistance)} / ${office.radiusMeters} m',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: insideRadius == true
                                    ? AppColors.emerald
                                    : AppColors.rose,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            minHeight: 6,
                            value: (previewDistance / office.radiusMeters)
                                .clamp(0.0, 1.0),
                            backgroundColor: Colors.white,
                            color: insideRadius == true
                                ? AppColors.emerald
                                : AppColors.rose,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Quick Action Buttons for Overtime & Attendance Correction
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openOvertimeModal,
                  icon: const Icon(Icons.more_time_rounded, size: 18),
                  label: const Text('Ajukan Lembur'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openCorrectionModal,
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                  label: const Text('Koreksi Absen'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Segmented Tab Bar
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text('Log (${_records.length})')),
              ButtonSegment(
                  value: 1, label: Text('Lembur (${_overtimes.length})')),
              ButtonSegment(
                  value: 2, label: Text('Koreksi (${_corrections.length})')),
            ],
            selected: {_subTab},
            onSelectionChanged: (s) => setState(() => _subTab = s.first),
          ),

          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_subTab == 0) ...[
            if (_records.isEmpty)
              const ModernCard(
                child: Center(
                  child: Text('Belum ada catatan absensi.',
                      style: TextStyle(color: AppColors.inkMuted)),
                ),
              )
            else
              ..._records.map((att) => _AttendanceTimelineTile(record: att)),
          ] else if (_subTab == 1) ...[
            if (_overtimes.isEmpty)
              const ModernCard(
                child: Center(
                  child: Text('Belum ada pengajuan lembur.',
                      style: TextStyle(color: AppColors.inkMuted)),
                ),
              )
            else
              ..._overtimes.map(
                (ot) => ModernCard(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${ot.startTime.substring(0, 5)} – ${ot.endTime.substring(0, 5)} (${ot.durationMinutes} mnt)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          StatusPill(
                            label: ot.status,
                            bgColor: AppColors.primarySoft,
                            fgColor: AppColors.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tanggal: ${ot.overtimeDate.split('T').first}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(ot.reason, style: const TextStyle(fontSize: 12.5)),
                      if (ot.decisionComment != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Catatan: ${ot.decisionComment}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (ot.status == 'pending_manager' ||
                          ot.status == 'pending_hr')
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => _cancelOvertime(ot.id),
                            child: const Text(
                              'Batalkan',
                              style: TextStyle(color: AppColors.rose),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ] else ...[
            if (_corrections.isEmpty)
              const ModernCard(
                child: Center(
                  child: Text('Belum ada pengajuan koreksi absensi.',
                      style: TextStyle(color: AppColors.inkMuted)),
                ),
              )
            else
              ..._corrections.map(
                (ac) => ModernCard(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Tanggal ${ac.attendanceDate.split('T').first}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          StatusPill(
                            label: ac.status,
                            bgColor: AppColors.primarySoft,
                            fgColor: AppColors.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Jam: ${_formatTime(ac.requestedClockIn)} → ${_formatTime(ac.requestedClockOut)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(ac.reason, style: const TextStyle(fontSize: 12.5)),
                      if (ac.decisionComment != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Catatan: ${ac.decisionComment}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AttendanceTimelineTile extends StatelessWidget {
  const _AttendanceTimelineTile({required this.record});

  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final parsedDate = DateTime.tryParse(record.attendanceDate);
    final dayNum = parsedDate != null
        ? DateFormat('dd').format(parsedDate.toLocal())
        : '--';
    final monthStr = parsedDate != null
        ? DateFormat('MMM').format(parsedDate.toLocal()).toUpperCase()
        : '-';

    String fmtTime(String? raw) {
      if (raw == null || raw.isEmpty) return '--:--';
      final dt = DateTime.tryParse(raw);
      return dt != null ? DateFormat('HH:mm').format(dt.toLocal()) : '--:--';
    }

    Color pillBg = AppColors.primarySoft;
    Color pillFg = AppColors.primary;
    String statusLabel = record.status;
    if (record.status == 'present') {
      pillBg = AppColors.emeraldSoft;
      pillFg = AppColors.emerald;
      statusLabel = 'Tepat Waktu';
    } else if (record.status == 'late') {
      pillBg = AppColors.amberSoft;
      pillFg = AppColors.amber;
      statusLabel = 'Terlambat';
    } else if (record.status == 'leave') {
      pillBg = const Color(0xFFE0F2FE);
      pillFg = const Color(0xFF0284C7);
      statusLabel = 'Cuti';
    }

    return ModernCard(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 50,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  dayNum,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
                Text(
                  monthStr,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${fmtTime(record.clockIn)} → ${fmtTime(record.clockOut)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppColors.ink,
                      ),
                    ),
                    const Spacer(),
                    StatusPill(
                      label: statusLabel,
                      bgColor: pillBg,
                      fgColor: pillFg,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Durasi ${(record.workMinutes / 60).toStringAsFixed(1)} jam',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    if (record.clockInDistanceMeters != null)
                      Text(
                        '· GPS ${LocationService.formatDistance(record.clockInDistanceMeters!)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (record.clockInPhotoUrl != null &&
                        record.clockInPhotoUrl!.isNotEmpty)
                      const Text(
                        '· Selfie ✓',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (record.overtimeMinutes > 0)
                      Text(
                        '· +${record.overtimeMinutes}m OT',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
