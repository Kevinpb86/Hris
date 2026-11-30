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
  int _subTab = 0; // 0: Riwayat, 1: Lembur, 2: Koreksi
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
                    value: DateFormat('dd MMM yyyy').format(otDate),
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
                    value: DateFormat('dd MMM yyyy').format(attDate),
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

  String _hhmm(String raw) => raw.length >= 5 ? raw.substring(0, 5) : raw;

  double _shiftProgress() {
    final start = DateTime(_now.year, _now.month, _now.day, 8, 0);
    final end = DateTime(_now.year, _now.month, _now.day, 17, 0);
    final total = end.difference(start).inMinutes;
    final elapsed = _now.difference(start).inMinutes;
    return (elapsed / total).clamp(0.0, 1.0);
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
    final hasClockedIn = today?.clockIn != null && today!.clockIn!.isNotEmpty;
    final hasClockedOut =
        today?.clockOut != null && today!.clockOut!.isNotEmpty;

    String shiftStatusText = 'Shift 08:00 - 17:00';
    if (hasClockedOut) {
      shiftStatusText = 'Selesai Kerja';
    } else if (hasClockedIn) {
      shiftStatusText = 'Sedang Bekerja';
    }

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
                gradient: const LinearGradient(
                  colors: [Color(0xFFEEF2FF), Color(0xFFF5F7FF)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFD6DCFF)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE0E7FF)),
                    ),
                    child: const Icon(
                      Icons.campaign_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pinnedAnnouncement!.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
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
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          if (_feedback != null)
            FeedbackBanner(
              message: _feedback!,
              isError: _isError,
              onDismiss: () => setState(() => _feedback = null),
            ),

          // Live Digital Clock & Bento Check-In Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.heroNavy,
                  AppColors.heroIndigo,
                  AppColors.primary,
                ],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x2E1E1B4B),
                  blurRadius: 22,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      DateFormat('EEEE, dd MMM yyyy').format(_now),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: hasClockedIn
                            ? const Color(0xFF10B981).withValues(alpha: 0.25)
                            : Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: hasClockedIn
                              ? const Color(0xFF6EE7B7).withValues(alpha: 0.45)
                              : Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: hasClockedIn
                                  ? const Color(0xFF34D399)
                                  : Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            shiftStatusText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  DateFormat('HH:mm:ss').format(_now),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Siap absen hari ini, ${widget.employeeName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),

                // Today's Check-in & Check-out Bento Strip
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
                const SizedBox(height: 12),

                // Shift Progress Bar
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Progres Jam Kerja (08:00 - 17:00)',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(_shiftProgress() * 100).round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 5,
                        value: _shiftProgress(),
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        color: const Color(0xFF38BDF8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Selfie Selector Pill
                Material(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickSelfie,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(9),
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
                            GestureDetector(
                              onTap: () => setState(() => _selfieFile = null),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            )
                          else
                            Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white.withValues(alpha: 0.75),
                              size: 18,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Clock In / Clock Out CTA Row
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
                            fontWeight: FontWeight.w800,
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
                            color: Colors.white.withValues(alpha: 0.48),
                          ),
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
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
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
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
                    Material(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _locating ? null : _detectGps,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_locating)
                                const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.my_location_rounded,
                                  size: 15,
                                  color: AppColors.primary,
                                ),
                              const SizedBox(width: 5),
                              Text(
                                _locating ? 'GPS...' : 'Cek GPS',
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
                if (myLoc != null &&
                    previewDistance != null &&
                    office != null) ...[
                  const SizedBox(height: 12),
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
                              '${LocationService.formatDistance(previewDistance)} / ${office.radiusMeters} m',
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

          // Quick Action Bento Tiles (Overtime & Attendance Correction)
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

          const SizedBox(height: 18),

          // Modern Pill Switcher
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFE7ECF6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _SegmentTabPill(
                  label: 'Riwayat (${_records.length})',
                  selected: _subTab == 0,
                  onTap: () => setState(() => _subTab = 0),
                ),
                _SegmentTabPill(
                  label: 'Lembur (${_overtimes.length})',
                  selected: _subTab == 1,
                  onTap: () => setState(() => _subTab = 1),
                ),
                _SegmentTabPill(
                  label: 'Koreksi (${_corrections.length})',
                  selected: _subTab == 2,
                  onTap: () => setState(() => _subTab = 2),
                ),
              ],
            ),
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
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Belum ada catatan absensi.',
                      style: TextStyle(color: AppColors.inkMuted),
                    ),
                  ),
                ),
              )
            else
              ..._records.map((att) => _AttendanceTimelineTile(record: att)),
          ] else if (_subTab == 1) ...[
            if (_overtimes.isEmpty)
              const ModernCard(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Belum ada pengajuan lembur.',
                      style: TextStyle(color: AppColors.inkMuted),
                    ),
                  ),
                ),
              )
            else
              ..._overtimes.map((ot) {
                final style = AppStatusStyle.resolve(ot.status);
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
                              '${_hhmm(ot.startTime)} – ${_hhmm(ot.endTime)} (${ot.durationMinutes} mnt)',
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
                        'Tanggal: ${ot.overtimeDate.split('T').first}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ot.reason,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: AppColors.ink,
                        ),
                      ),
                      if (ot.decisionComment != null &&
                          ot.decisionComment!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Catatan: ${ot.decisionComment}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      if (ot.status == 'pending_manager' ||
                          ot.status == 'pending_hr')
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => _cancelOvertime(ot.id),
                            icon: const Icon(
                              Icons.cancel_outlined,
                              size: 16,
                              color: AppColors.rose,
                            ),
                            label: const Text(
                              'Batalkan',
                              style: TextStyle(
                                color: AppColors.rose,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
          ] else ...[
            if (_corrections.isEmpty)
              const ModernCard(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Belum ada pengajuan koreksi absensi.',
                      style: TextStyle(color: AppColors.inkMuted),
                    ),
                  ),
                ),
              )
            else
              ..._corrections.map((ac) {
                final style = AppStatusStyle.resolve(ac.status);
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
                              'Tanggal ${ac.attendanceDate.split('T').first}',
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
                        'Jam: ${_formatTime(ac.requestedClockIn)} → ${_formatTime(ac.requestedClockOut)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ac.reason,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: AppColors.ink,
                        ),
                      ),
                      if (ac.decisionComment != null &&
                          ac.decisionComment!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Catatan: ${ac.decisionComment}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
          ],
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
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
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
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
                        fontSize: 10.5,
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

    final status = AppStatusStyle.resolve(record.status);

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
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${fmtTime(record.clockIn)} → ${fmtTime(record.clockOut)}',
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
