import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:hris_mobile/services/offline_attendance_queue.dart';
import 'package:hris_mobile/theme/app_theme.dart';

/// Employee attendance workspace matching the approved HRIS Figma/Mockup screens:
/// - Utama (`Riwayat`): announcement, live Hero Clock Card, GPS geofence card,
///   quick services, segmented tabs, and attendance timeline cards.
/// - Lembur: overtime summary Hero card, segmented tabs, and approval cards.
/// - Koreksi: attendance correction summary Hero card, tabs, and logs.
class AttendanceTab extends StatefulWidget {
  const AttendanceTab({
    super.key,
    required this.api,
    required this.employeeName,
    this.employeeId,
    this.defaultShift,
    this.locationProvider,
    this.selfiePicker,
  });

  final HrisApiClient api;
  final String employeeName;
  final int? employeeId;
  final ShiftInfo? defaultShift;
  final Future<DeviceLocation> Function()? locationProvider;
  final Future<XFile?> Function(ImageSource source)? selfiePicker;

  @override
  State<AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<AttendanceTab> {
  static const _weekdaysId = <int, String>{
    DateTime.monday: 'Senin',
    DateTime.tuesday: 'Selasa',
    DateTime.wednesday: 'Rabu',
    DateTime.thursday: 'Kamis',
    DateTime.friday: 'Jumat',
    DateTime.saturday: 'Sabtu',
    DateTime.sunday: 'Minggu',
  };

  static const _monthsId = <int, String>{
    1: 'Jan',
    2: 'Feb',
    3: 'Mar',
    4: 'Apr',
    5: 'Mei',
    6: 'Jun',
    7: 'Jul',
    8: 'Agu',
    9: 'Sep',
    10: 'Okt',
    11: 'Nov',
    12: 'Des',
  };

  bool _loading = true;
  bool _acting = false;
  bool _locating = false;
  int _subTab = 0; // 0: Riwayat, 1: Lembur, 2: Koreksi
  OfficeLocation? _office;
  DeviceLocation? _myLocation;
  XFile? _selfieFile;
  Uint8List? _selfiePreviewBytes;
  List<AttendanceRecord> _records = [];
  List<OvertimeRequest> _overtimes = [];
  List<AttendanceCorrection> _corrections = [];
  AnnouncementItem? _pinnedAnnouncement;
  String? _feedback;
  bool _isError = false;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;
  int _offlineQueueCount = 0;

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

  AttendanceRecord? _sessionTodayRecord;

  Future<void> _syncOfflineQueue() async {
    final queued = await OfflineAttendanceQueue.loadAll();
    if (queued.isEmpty) {
      if (mounted && _offlineQueueCount != 0) {
        setState(() => _offlineQueueCount = 0);
      }
      return;
    }
    final remaining = <OfflineAttendanceItem>[];
    var synced = 0;
    for (final item in queued) {
      try {
        if (item.type == 'clock_out') {
          await widget.api.clockOut();
        } else {
          await widget.api.clockIn(
            lat: item.latitude,
            lng: item.longitude,
            notes: 'Offline sync (${item.queuedAtIso})',
          );
        }
        synced++;
      } catch (_) {
        remaining.add(item);
      }
    }
    await OfflineAttendanceQueue.saveAll(remaining);
    if (!mounted) return;
    setState(() {
      _offlineQueueCount = remaining.length;
      if (synced > 0) {
        _isError = false;
        _feedback = '$synced absensi offline berhasil disinkronkan.';
      }
    });
  }

  bool _isNetworkError(String msg) {
    final lower = msg.toLowerCase();
    return lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('connection') ||
        lower.contains('failed host lookup') ||
        lower.contains('timed out');
  }

  Future<void> _loadAll({bool silent = false}) async {
    await _syncOfflineQueue();
    if (!silent) {
      setState(() {
        _loading = true;
        _isError = false;
      });
    }
    try {
      final results = await Future.wait([
        widget.api.getAttendances(employeeId: widget.employeeId),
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
        widget.api
            .getOvertimes(mine: true)
            .catchError((_) => <OvertimeRequest>[]),
        widget.api
            .getCorrections(mine: true)
            .catchError((_) => <AttendanceCorrection>[]),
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

      final fetchedRecords = List<AttendanceRecord>.from(
        results[0] as List<AttendanceRecord>,
      );
      if (_sessionTodayRecord != null &&
          _isRecordForDay(_sessionTodayRecord!, _now) &&
          _findTodayRecord(fetchedRecords, _now) == null) {
        fetchedRecords.insert(0, _sessionTodayRecord!);
      }

      setState(() {
        _records = fetchedRecords;
        final loadedOffice = results[1] as OfficeLocation;
        _office = loadedOffice.id > 0 ? loadedOffice : null;
        _overtimes = results[2] as List<OvertimeRequest>;
        _corrections = results[3] as List<AttendanceCorrection>;
        _pinnedAnnouncement = pinned;
      });
    } catch (err) {
      if (!mounted || silent) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted && !silent) {
        setState(() => _loading = false);
      }
    }
  }

  Future<DeviceLocation> _resolveLocation() {
    final provider = widget.locationProvider;
    return provider != null ? provider() : LocationService.getCurrentLocation();
  }

  void _upsertTodayRecord(AttendanceRecord record) {
    _sessionTodayRecord = record;
    final next = List<AttendanceRecord>.from(_records);
    final idx = next.indexWhere(
      (r) => (record.id > 0 && r.id == record.id) || _isRecordForDay(r, _now),
    );
    if (idx >= 0) {
      next[idx] = record;
    } else {
      next.insert(0, record);
    }
    _records = next;
  }

  Future<void> _pickSelfie() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Pilih Sumber Foto Selfie',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Foto dari galeri hanya berlaku maksimal 1 hari terakhir.',
                style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.border),
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Ambil Foto Langsung',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                subtitle: const Text(
                  'Gunakan kamera secara langsung saat check-in',
                  style: TextStyle(fontSize: 11.5, color: AppColors.inkMuted),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.border),
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.emerald,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Pilih dari Galeri',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                subtitle: const Text(
                  'Maksimal usia foto 1 hari (24 jam)',
                  style: TextStyle(fontSize: 11.5, color: AppColors.inkMuted),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    try {
      final picked = widget.selfiePicker != null
          ? await widget.selfiePicker!(source)
          : await ImagePicker().pickImage(
              source: (kIsWeb && source == ImageSource.camera)
                  ? ImageSource.gallery
                  : source,
              imageQuality: 70,
              maxWidth: 1080,
            );
      if (picked == null || !mounted) return;

      if (source == ImageSource.gallery) {
        final modifiedAt = await picked.lastModified();
        if (!mounted) return;
        if (DateTime.now().difference(modifiedAt) > const Duration(hours: 24)) {
          setState(() {
            _isError = true;
            _feedback =
                'Foto dari galeri sudah lebih dari 1 hari. Gunakan kamera atau pilih foto terbaru (maks. 24 jam).';
          });
          return;
        }
      }

      final previewBytes = await picked.readAsBytes().catchError(
        (_) => Uint8List(0),
      );
      if (!mounted) return;
      setState(() {
        _isError = false;
        _feedback = null;
        _selfieFile = picked;
        _selfiePreviewBytes = previewBytes.isNotEmpty ? previewBytes : null;
      });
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
      final loc = await _resolveLocation();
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
      final loc = await _resolveLocation();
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
      final jamMasukText = _formatTime(created.clockIn, withWibSuffix: true);
      setState(() {
        _upsertTodayRecord(created);
        _selfieFile = null;
        _selfiePreviewBytes = null;
        _isError = false;
        _feedback = jamMasukText != '--:--'
            ? 'Clock-In GPS berhasil dicatat ($jamMasukText)$distText.'
            : 'Clock-In GPS berhasil dicatat$distText.';
      });
      await _loadAll(silent: true);
    } catch (err) {
      if (!mounted) return;
      final msg = err.toString().replaceFirst('Exception: ', '');
      if (_isNetworkError(msg) && _myLocation != null) {
        await OfflineAttendanceQueue.enqueue(
          OfflineAttendanceItem(
            type: 'clock_in',
            latitude: _myLocation!.latitude,
            longitude: _myLocation!.longitude,
            queuedAtIso: DateTime.now().toIso8601String(),
          ),
        );
        final count = (await OfflineAttendanceQueue.loadAll()).length;
        if (!mounted) return;
        setState(() {
          _offlineQueueCount = count;
          _isError = false;
          _feedback =
              'Koneksi terputus. Clock-In disimpan offline ($count antrean) dan akan disinkronkan otomatis.';
        });
      } else {
        setState(() {
          _isError = true;
          _feedback = msg;
        });
        if (msg.toLowerCase().contains('already clocked in')) {
          await _loadAll(silent: true);
        }
      }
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
      final updated = await widget.api.clockOut();
      if (!mounted) return;
      setState(() {
        _upsertTodayRecord(updated);
        _isError = false;
        _feedback = 'Clock-Out berhasil dicatat.';
      });
      await _loadAll(silent: true);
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

  String _fmtTod(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _openOvertimeModal() async {
    DateTime otDate = DateTime.now();
    TimeOfDay startT = const TimeOfDay(hour: 17, minute: 30);
    TimeOfDay endT = const TimeOfDay(hour: 19, minute: 30);
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;
    String? modalError;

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
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Ajukan Lembur Baru',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Catat rencana atau realisasi jam kerja lembur.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: 14),
                  if (modalError != null)
                    FeedbackBanner(message: modalError!, isError: true),
                  _ModalPickerTile(
                    icon: Icons.calendar_today_rounded,
                    label: 'Tanggal Lembur',
                    value: _formatFullIndoDate(otDate, includeWeekday: false),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: otDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (d != null) setModalState(() => otDate = d);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ModalPickerTile(
                          icon: Icons.schedule_rounded,
                          label: 'Jam Mulai',
                          value: _fmtTod(startT),
                          onTap: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: startT,
                            );
                            if (t != null) setModalState(() => startT = t);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ModalPickerTile(
                          icon: Icons.alarm_on_rounded,
                          label: 'Jam Selesai',
                          value: _fmtTod(endT),
                          onTap: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: endT,
                            );
                            if (t != null) setModalState(() => endT = t);
                          },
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
                      hintText: 'Jelaskan tugas lembur (min. 5 karakter)...',
                    ),
                    validator: (v) => v == null || v.trim().length < 5
                        ? 'Minimal 5 karakter'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  GradientActionButton(
                    label: 'Kirim Pengajuan Lembur',
                    icon: Icons.send_rounded,
                    loading: submitting,
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      setModalState(() {
                        submitting = true;
                        modalError = null;
                      });
                      try {
                        await widget.api.createOvertime(
                          overtimeDate: DateFormat('yyyy-MM-dd').format(otDate),
                          startTime: _fmtTod(startT),
                          endTime: _fmtTod(endT),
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
                  ),
                ],
              ),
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
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Ajukan Koreksi Absensi',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ajukan penyesuaian jam masuk atau pulang apabila terjadi kendala.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: 14),
                  if (modalError != null)
                    FeedbackBanner(message: modalError!, isError: true),
                  _ModalPickerTile(
                    icon: Icons.calendar_today_rounded,
                    label: 'Tanggal Absensi',
                    value: _formatFullIndoDate(attDate, includeWeekday: false),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: attDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (d != null) setModalState(() => attDate = d);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ModalPickerTile(
                          icon: Icons.login_rounded,
                          label: 'Jam Masuk',
                          value: _fmtTod(inTime),
                          onTap: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: inTime,
                            );
                            if (t != null) setModalState(() => inTime = t);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ModalPickerTile(
                          icon: Icons.logout_rounded,
                          label: 'Jam Pulang',
                          value: _fmtTod(outTime),
                          onTap: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: outTime,
                            );
                            if (t != null) setModalState(() => outTime = t);
                          },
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
                      hintText:
                          'Contoh: Lupa clock-out karena meeting eksternal...',
                    ),
                    validator: (v) => v == null || v.trim().length < 5
                        ? 'Minimal 5 karakter'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  GradientActionButton(
                    label: 'Kirim Koreksi Absensi',
                    icon: Icons.send_rounded,
                    loading: submitting,
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      setModalState(() {
                        submitting = true;
                        modalError = null;
                      });
                      try {
                        await widget.api.createCorrection(
                          attendanceDate: DateFormat(
                            'yyyy-MM-dd',
                          ).format(attDate),
                          requestedClockIn: _fmtTod(inTime),
                          requestedClockOut: _fmtTod(outTime),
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
                  ),
                ],
              ),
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

  Future<void> _runCancelAction(
    Future<void> Function() action,
    String successMessage,
  ) async {
    try {
      await action();
      if (!mounted) return;
      setState(() {
        _isError = false;
        _feedback = successMessage;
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

  Future<void> _cancelOvertime(int id) => _runCancelAction(
    () => widget.api.cancelOvertime(id),
    'Pengajuan lembur dibatalkan.',
  );

  Future<void> _cancelCorrection(int id) => _runCancelAction(
    () => widget.api.cancelCorrection(id),
    'Pengajuan koreksi absensi dibatalkan.',
  );

  static bool _isSameLocalDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _isRecordForDay(AttendanceRecord rec, DateTime targetDay) {
    if (rec.clockIn != null && rec.clockIn!.isNotEmpty) {
      final clockInDt = DateTime.tryParse(rec.clockIn!)?.toLocal();
      if (clockInDt != null && _isSameLocalDay(clockInDt, targetDay)) {
        return true;
      }
    }
    final key = DateFormat('yyyy-MM-dd').format(targetDay);
    if (rec.attendanceDate.startsWith(key)) {
      return true;
    }
    final attDt = DateTime.tryParse(rec.attendanceDate)?.toLocal();
    return attDt != null && _isSameLocalDay(attDt, targetDay);
  }

  static AttendanceRecord? _findTodayRecord(
    List<AttendanceRecord> records,
    DateTime targetDay,
  ) {
    for (final rec in records) {
      if (_isRecordForDay(rec, targetDay)) {
        return rec;
      }
    }
    return null;
  }

  AttendanceRecord? _todayRecord() => _findTodayRecord(_records, _now);

  static String _formatTime(String? raw, {bool withWibSuffix = false}) {
    if (raw == null || raw.isEmpty) return '--:--';
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      final hhmm = DateFormat('HH:mm').format(parsed.toLocal());
      return withWibSuffix ? '$hhmm WIB' : hhmm;
    }
    final match = RegExp(r'^(\d{2}:\d{2})').firstMatch(raw.trim());
    if (match != null) {
      final hhmm = match.group(1)!;
      return withWibSuffix ? '$hhmm WIB' : hhmm;
    }
    return '--:--';
  }

  static String _hhmm(String raw) =>
      raw.length >= 5 ? raw.substring(0, 5) : raw;

  static String _formatFullIndoDate(DateTime dt, {bool includeWeekday = true}) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mmm = _monthsId[dt.month] ?? DateFormat('MMM').format(dt);
    final datePart = '$dd $mmm ${dt.year}';
    if (!includeWeekday) return datePart;
    final dayName = _weekdaysId[dt.weekday] ?? DateFormat('EEEE').format(dt);
    return '$dayName, $datePart';
  }

  static String _formatShortIndoDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw.split('T').first;
    return _formatFullIndoDate(parsed.toLocal(), includeWeekday: false);
  }

  ShiftInfo get _activeShift => widget.defaultShift ?? ShiftInfo.standard;

  double _shiftProgress() {
    final shift = _activeShift;
    final start = DateTime(
      _now.year,
      _now.month,
      _now.day,
      shift.startHour,
      shift.startMinute,
    );
    var end = DateTime(
      _now.year,
      _now.month,
      _now.day,
      shift.endHour,
      shift.endMinute,
    );
    if (!end.isAfter(start)) {
      end = end.add(const Duration(days: 1));
    }
    final total = end.difference(start).inMinutes;
    if (total <= 0) return 0.0;
    final elapsed = _now.difference(start).inMinutes;
    return (elapsed / total).clamp(0.0, 1.0);
  }

  double _overtimeHoursThisMonth() {
    var totalMinutes = 0;
    for (final ot in _overtimes) {
      if (ot.status == 'cancelled' || ot.status == 'rejected') continue;
      final parsed = DateTime.tryParse(ot.overtimeDate);
      if (parsed == null ||
          (parsed.year == _now.year && parsed.month == _now.month)) {
        totalMinutes += ot.durationMinutes;
      }
    }
    return totalMinutes / 60.0;
  }

  int _pendingOvertimeCount() {
    var count = 0;
    for (final ot in _overtimes) {
      if (ot.status == 'pending_manager' || ot.status == 'pending_hr') {
        count++;
      }
    }
    return count;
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
    final todayClockIn = _formatTime(today?.clockIn, withWibSuffix: true);
    final todayClockOut = _formatTime(today?.clockOut, withWibSuffix: true);
    final hasClockedIn = today?.clockIn != null && today!.clockIn!.isNotEmpty;
    final hasClockedOut =
        today?.clockOut != null && today!.clockOut!.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_subTab == 0 && _pinnedAnnouncement != null)
            _AnnouncementBanner(announcement: _pinnedAnnouncement!),

          if (_feedback != null)
            FeedbackBanner(
              message: _feedback!,
              isError: _isError,
              onDismiss: () => setState(() => _feedback = null),
            ),

          if (_subTab == 0) ...[
            _AttendanceHeroCard(
              dateLabel: _formatFullIndoDate(_now),
              timeLabel: DateFormat('HH:mm:ss').format(_now),
              employeeName: widget.employeeName,
              todayClockIn: todayClockIn,
              todayClockOut: todayClockOut,
              hasClockedIn: hasClockedIn,
              hasClockedOut: hasClockedOut,
              shiftProgress: _shiftProgress(),
              shiftWindowLabel: _activeShift.windowLabel,
              selfieFileName: _selfieFile?.name,
              selfiePreviewBytes: _selfiePreviewBytes,
              acting: _acting,
              onPickSelfie: _pickSelfie,
              onClearSelfie: () => setState(() {
                _selfieFile = null;
                _selfiePreviewBytes = null;
              }),
              onClockIn: _clockIn,
              onClockOut: _clockOut,
            ),
            const SizedBox(height: 14),
            _GeofenceRadarCard(
              office: office,
              hasLocation: myLoc != null,
              previewDistance: previewDistance,
              insideRadius: insideRadius,
              locating: _locating,
              onCheckGps: _detectGps,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _QuickServiceTile(
                    icon: Icons.more_time_rounded,
                    iconBg: AppColors.amberSoft,
                    iconColor: AppColors.amber,
                    title: 'Ajukan Lembur',
                    subtitle: 'Klaim jam ekstra',
                    onTap: _openOvertimeModal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickServiceTile(
                    icon: Icons.edit_calendar_rounded,
                    iconBg: AppColors.skySoft,
                    iconColor: const Color(0xFF0284C7),
                    title: 'Koreksi Absen',
                    subtitle: 'Perbaiki jam log',
                    onTap: _openCorrectionModal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ] else if (_subTab == 1) ...[
            _SummaryHeroCard(
              headerIcon: Icons.history_rounded,
              title: 'Lembur & Koreksi Absensi',
              subtitle: 'Pantau status approval Manager & HR Admin',
              leftLabel: 'Total Bulan Ini',
              leftValue: '${_overtimeHoursThisMonth().toStringAsFixed(1)} Jam',
              leftDotColor: const Color(0xFF34D399),
              rightLabel: 'Menunggu',
              rightValue: '${_pendingOvertimeCount()} Pengajuan',
              rightDotColor: const Color(0xFFFBBF24),
              ctaIcon: Icons.more_time_rounded,
              ctaLabel: 'Ajukan Lembur Baru',
              onCtaPressed: _openOvertimeModal,
            ),
            const SizedBox(height: 16),
          ] else ...[
            _SummaryHeroCard(
              headerIcon: Icons.edit_calendar_rounded,
              title: 'Koreksi Absensi',
              subtitle: 'Sesuaikan log jam masuk & pulang bersama HR Admin',
              leftLabel: 'Disetujui',
              leftValue:
                  '${_corrections.where((c) => c.status == 'approved').length} Pengajuan',
              leftDotColor: const Color(0xFF34D399),
              rightLabel: 'Menunggu',
              rightValue:
                  '${_corrections.where((c) => c.status == 'pending_manager' || c.status == 'pending_hr').length} Pengajuan',
              rightDotColor: const Color(0xFFFBBF24),
              ctaIcon: Icons.edit_calendar_rounded,
              ctaLabel: 'Ajukan Koreksi Baru',
              onCtaPressed: _openCorrectionModal,
            ),
            const SizedBox(height: 16),
          ],

          _SegmentedTabBar(
            selectedIndex: _subTab,
            recordsCount: _records.length,
            overtimesCount: _overtimes.length,
            correctionsCount: _corrections.length,
            onSelect: (index) => setState(() => _subTab = index),
          ),
          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_subTab == 0)
            ..._buildHistoryList()
          else if (_subTab == 1)
            ..._buildOvertimeList()
          else
            ..._buildCorrectionList(),
        ],
      ),
    );
  }

  List<Widget> _buildHistoryList() {
    if (_records.isEmpty) {
      return const [_EmptyTabStateCard(message: 'Belum ada catatan absensi.')];
    }
    return _records.map((att) => _AttendanceTimelineTile(record: att)).toList();
  }

  List<Widget> _buildOvertimeList() {
    if (_overtimes.isEmpty) {
      return const [
        _EmptyTabStateCard(
          message:
              'Belum ada pengajuan lembur. Tekan Ajukan Lembur Baru untuk membuat pengajuan.',
        ),
      ];
    }
    return _overtimes
        .map(
          (ot) => _OvertimeRequestCard(
            overtime: ot,
            formattedDate: _formatShortIndoDate(ot.overtimeDate),
            timeRange:
                '${_hhmm(ot.startTime)} – ${_hhmm(ot.endTime)} (${ot.durationMinutes} mnt)',
            onCancel: () => _cancelOvertime(ot.id),
          ),
        )
        .toList();
  }

  List<Widget> _buildCorrectionList() {
    if (_corrections.isEmpty) {
      return const [
        _EmptyTabStateCard(message: 'Belum ada pengajuan koreksi absensi.'),
      ];
    }
    return _corrections
        .map(
          (ac) => _CorrectionRequestCard(
            correction: ac,
            formattedDate: _formatShortIndoDate(ac.attendanceDate),
            timeRange:
                '${_formatTime(ac.requestedClockIn)} → ${_formatTime(ac.requestedClockOut)}',
            onCancel: () => _cancelCorrection(ac.id),
          ),
        )
        .toList();
  }
}

/// Shared deep-indigo gradient surface used across all Attendance tab hero cards.
class _HeroGradientContainer extends StatelessWidget {
  const _HeroGradientContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF16143A), Color(0xFF26236B), Color(0xFF4338CA)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x301E1B4B),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _AnnouncementBanner extends StatelessWidget {
  const _AnnouncementBanner({required this.announcement});

  final AnnouncementItem announcement;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF8FAFC), Color(0xFFF3F6FF)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCE3FF)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Icon(
              Icons.campaign_rounded,
              color: AppColors.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  announcement.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: AppColors.heroIndigo,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  announcement.content,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceHeroCard extends StatelessWidget {
  const _AttendanceHeroCard({
    required this.dateLabel,
    required this.timeLabel,
    required this.employeeName,
    required this.todayClockIn,
    required this.todayClockOut,
    required this.hasClockedIn,
    required this.hasClockedOut,
    required this.shiftProgress,
    this.shiftWindowLabel = '08:00 - 17:00',
    required this.selfieFileName,
    this.selfiePreviewBytes,
    required this.acting,
    required this.onPickSelfie,
    required this.onClearSelfie,
    required this.onClockIn,
    required this.onClockOut,
  });

  final String dateLabel;
  final String timeLabel;
  final String employeeName;
  final String todayClockIn;
  final String todayClockOut;
  final bool hasClockedIn;
  final bool hasClockedOut;
  final double shiftProgress;
  final String shiftWindowLabel;
  final String? selfieFileName;
  final Uint8List? selfiePreviewBytes;
  final bool acting;
  final VoidCallback onPickSelfie;
  final VoidCallback onClearSelfie;
  final VoidCallback onClockIn;
  final VoidCallback onClockOut;

  @override
  Widget build(BuildContext context) {
    final String statusLabel;
    final Color statusDotColor;
    final Color statusBg;
    final Color statusBorder;

    if (hasClockedOut) {
      statusLabel = 'Selesai Kerja';
      statusDotColor = const Color(0xFF7DD3FC);
      statusBg = const Color(0xFF0EA5E9).withValues(alpha: 0.22);
      statusBorder = const Color(0xFF7DD3FC).withValues(alpha: 0.40);
    } else if (hasClockedIn) {
      statusLabel = 'Sedang Bekerja';
      statusDotColor = const Color(0xFF34D399);
      statusBg = const Color(0xFF10B981).withValues(alpha: 0.20);
      statusBorder = const Color(0xFF6EE7B7).withValues(alpha: 0.42);
    } else {
      statusLabel = 'Belum Absen';
      statusDotColor = const Color(0xFFCBD5E1);
      statusBg = Colors.white.withValues(alpha: 0.14);
      statusBorder = Colors.white.withValues(alpha: 0.24);
    }

    return _HeroGradientContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dateLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.90),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusDotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      statusLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Waktu Saat Ini',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      timeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'WIB',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.76),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: _ClockStatBox(
                  label: 'Jam Masuk',
                  value: todayClockIn,
                  dotColor: const Color(0xFF34D399),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ClockStatBox(
                  label: 'Jam Pulang',
                  value: todayClockOut,
                  dotColor: const Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Progres Jam Kerja ($shiftWindowLabel)',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(shiftProgress * 100).round()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 7,
                  value: shiftProgress,
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  color: const Color(0xFF22D3EE),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Material(
            color: Colors.white.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onPickSelfie,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Row(
                  children: [
                    if (selfiePreviewBytes != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          selfiePreviewBytes!,
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.camera_alt_outlined,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.camera_alt_outlined,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        selfieFileName != null
                            ? 'Selfie siap: $selfieFileName'
                            : 'Ambil Selfie Check-In (Opsional)',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (selfieFileName != null) ...[
                      const Icon(
                        Icons.check_circle_outline_rounded,
                        color: Color(0xFF34D399),
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onClearSelfie,
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white.withValues(alpha: 0.78),
                          size: 17,
                        ),
                      ),
                    ] else
                      Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white.withValues(alpha: 0.78),
                        size: 18,
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: acting ? null : onClockIn,
                  icon: acting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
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
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: acting ? null : onClockOut,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Clock Out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.34),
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
    );
  }
}

/// Shared Hero summary card used by the Lembur and Koreksi tabs.
class _SummaryHeroCard extends StatelessWidget {
  const _SummaryHeroCard({
    required this.headerIcon,
    required this.title,
    required this.subtitle,
    required this.leftLabel,
    required this.leftValue,
    required this.leftDotColor,
    required this.rightLabel,
    required this.rightValue,
    required this.rightDotColor,
    required this.ctaIcon,
    required this.ctaLabel,
    required this.onCtaPressed,
  });

  final IconData headerIcon;
  final String title;
  final String subtitle;
  final String leftLabel;
  final String leftValue;
  final Color leftDotColor;
  final String rightLabel;
  final String rightValue;
  final Color rightDotColor;
  final IconData ctaIcon;
  final String ctaLabel;
  final VoidCallback onCtaPressed;

  @override
  Widget build(BuildContext context) {
    return _HeroGradientContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Icon(headerIcon, color: Colors.white, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ClockStatBox(
                  label: leftLabel,
                  value: leftValue,
                  dotColor: leftDotColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ClockStatBox(
                  label: rightLabel,
                  value: rightValue,
                  dotColor: rightDotColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: onCtaPressed,
            icon: Icon(ctaIcon, size: 18),
            label: Text(ctaLabel),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primaryDark,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GeofenceRadarCard extends StatelessWidget {
  const _GeofenceRadarCard({
    required this.office,
    required this.hasLocation,
    required this.previewDistance,
    required this.insideRadius,
    required this.locating,
    required this.onCheckGps,
  });

  final OfficeLocation? office;
  final bool hasLocation;
  final int? previewDistance;
  final bool? insideRadius;
  final bool locating;
  final VoidCallback onCheckGps;

  @override
  Widget build(BuildContext context) {
    final radiusMeters = office?.radiusMeters ?? 200;
    final hasMeasurement =
        hasLocation && previewDistance != null && office != null;
    final ratio = hasMeasurement && radiusMeters > 0
        ? (previewDistance! / radiusMeters).clamp(0.0, 1.0)
        : 0.0;

    return ModernCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      office != null
                          ? 'Batas radius absensi: $radiusMeters m'
                          : 'Geofence aktif',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: locating ? null : onCheckGps,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (locating)
                          const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          const Icon(
                            Icons.my_location_rounded,
                            size: 15,
                            color: AppColors.primary,
                          ),
                        const SizedBox(width: 5),
                        Text(
                          locating ? 'GPS...' : 'Cek GPS',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasMeasurement)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: insideRadius == true
                    ? AppColors.emeraldSoft
                    : AppColors.roseSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: insideRadius == true
                      ? const Color(0xFFA7F3D0)
                      : const Color(0xFFFECDD3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          insideRadius == true
                              ? 'Siap Clock-In (Dalam Radius)'
                              : 'Di Luar Radius Kantor',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: insideRadius == true
                                ? AppColors.emerald
                                : AppColors.rose,
                          ),
                        ),
                      ),
                      Text(
                        '${LocationService.formatDistance(previewDistance!)} / $radiusMeters m',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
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
                      value: ratio,
                      backgroundColor: Colors.white,
                      color: insideRadius == true
                          ? AppColors.emerald
                          : AppColors.rose,
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_searching_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tekan Cek GPS untuk verifikasi jarak terhadap radius $radiusMeters m',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentedTabBar extends StatelessWidget {
  const _SegmentedTabBar({
    required this.selectedIndex,
    required this.recordsCount,
    required this.overtimesCount,
    required this.correctionsCount,
    required this.onSelect,
  });

  final int selectedIndex;
  final int recordsCount;
  final int overtimesCount;
  final int correctionsCount;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE7ECF6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _SegmentTabPill(
            label: 'Riwayat ($recordsCount)',
            selected: selectedIndex == 0,
            onTap: () => onSelect(0),
          ),
          _SegmentTabPill(
            label: 'Lembur ($overtimesCount)',
            selected: selectedIndex == 1,
            onTap: () => onSelect(1),
          ),
          _SegmentTabPill(
            label: 'Koreksi ($correctionsCount)',
            selected: selectedIndex == 2,
            onTap: () => onSelect(2),
          ),
        ],
      ),
    );
  }
}

class _ClockStatBox extends StatelessWidget {
  const _ClockStatBox({
    required this.label,
    required this.value,
    required this.dotColor,
  });

  final String label;
  final String value;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.80),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickServiceTile extends StatelessWidget {
  const _QuickServiceTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060F172A),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentTabPill extends StatelessWidget {
  const _SegmentTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x120F172A),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? AppColors.primaryDark : AppColors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _ModalPickerTile extends StatelessWidget {
  const _ModalPickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(icon, size: 14, color: AppColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTabStateCard extends StatelessWidget {
  const _EmptyTabStateCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.inkMuted, fontSize: 12.5),
          ),
        ),
      ),
    );
  }
}

class _ApprovalNoteBox extends StatelessWidget {
  const _ApprovalNoteBox({required this.comment});

  final String comment;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          'Catatan Approval: $comment',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _OvertimeRequestCard extends StatelessWidget {
  const _OvertimeRequestCard({
    required this.overtime,
    required this.formattedDate,
    required this.timeRange,
    required this.onCancel,
  });

  final OvertimeRequest overtime;
  final String formattedDate;
  final String timeRange;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final style = AppStatusStyle.resolve(overtime.status);
    final canCancel =
        overtime.status == 'pending_manager' || overtime.status == 'pending_hr';

    return ModernCard(
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  timeRange,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: style.label,
                bgColor: style.bgColor,
                fgColor: style.fgColor,
                icon: style.icon,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Tanggal: $formattedDate',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.inkMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            overtime.reason,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.ink,
            ),
          ),
          if (overtime.decisionComment != null &&
              overtime.decisionComment!.isNotEmpty)
            _ApprovalNoteBox(comment: overtime.decisionComment!),
          if (canCancel)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: Material(
                  color: AppColors.roseSoft,
                  borderRadius: BorderRadius.circular(11),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: onCancel,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Text(
                        'Batalkan Pengajuan',
                        style: TextStyle(
                          color: AppColors.rose,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CorrectionRequestCard extends StatelessWidget {
  const _CorrectionRequestCard({
    required this.correction,
    required this.formattedDate,
    required this.timeRange,
    this.onCancel,
  });

  final AttendanceCorrection correction;
  final String formattedDate;
  final String timeRange;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final style = AppStatusStyle.resolve(correction.status);
    final canCancel =
        onCancel != null &&
        (correction.status == 'pending_manager' ||
            correction.status == 'pending_hr');
    return ModernCard(
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formattedDate,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: style.label,
                bgColor: style.bgColor,
                fgColor: style.fgColor,
                icon: style.icon,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Jam Diajukan: $timeRange',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            correction.reason,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.ink,
            ),
          ),
          if (correction.decisionComment != null &&
              correction.decisionComment!.isNotEmpty)
            _ApprovalNoteBox(comment: correction.decisionComment!),
          if (canCancel)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: Material(
                  color: AppColors.roseSoft,
                  borderRadius: BorderRadius.circular(11),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: onCancel,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Text(
                        'Batalkan Pengajuan',
                        style: TextStyle(
                          color: AppColors.rose,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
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
    final parsedDate =
        (record.clockIn != null && record.clockIn!.isNotEmpty
            ? DateTime.tryParse(record.clockIn!)?.toLocal()
            : null) ??
        DateTime.tryParse(record.attendanceDate)?.toLocal();
    final dayNum = parsedDate != null
        ? parsedDate.day.toString().padLeft(2, '0')
        : '--';
    final monthStr = parsedDate != null
        ? (_AttendanceTabState._monthsId[parsedDate.month] ?? '-').toUpperCase()
        : '-';

    final status = AppStatusStyle.resolve(record.status);
    final clockIn = _AttendanceTabState._formatTime(record.clockIn);
    final clockOut = _AttendanceTabState._formatTime(record.clockOut);
    final metaParts = <String>[
      'Durasi ${(record.workMinutes / 60).toStringAsFixed(1)} jam',
      if (record.clockInDistanceMeters != null)
        'GPS ${LocationService.formatDistance(record.clockInDistanceMeters!)}',
      if (record.clockInPhotoUrl != null && record.clockInPhotoUrl!.isNotEmpty)
        'Selfie ✓',
      if (record.overtimeMinutes > 0) '+${record.overtimeMinutes}m OT',
    ];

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
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$clockIn → $clockOut',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: status.label,
                      bgColor: status.bgColor,
                      fgColor: status.fgColor,
                      icon: status.icon,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  metaParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
