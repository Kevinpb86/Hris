import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/employee_badge_utils.dart';
import 'package:hris_mobile/screens/holiday_calendar_sheet.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

class LeaveTab extends StatefulWidget {
  const LeaveTab({super.key, required this.api});

  final HrisApiClient api;

  @override
  State<LeaveTab> createState() => _LeaveTabState();
}

class _LeaveTabState extends State<LeaveTab> {
  bool _loading = true;
  List<LeaveType> _types = [];
  List<LeaveBalance> _balances = [];
  List<LeaveRequest> _requests = [];
  List<HolidayItem> _holidays = [];
  String? _feedback;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _isError = false;
    });
    try {
      final results = await Future.wait([
        widget.api.getLeaveTypes(),
        widget.api.getLeaveBalances(mine: true),
        widget.api.getLeaveRequests(mine: true),
        widget.api.getHolidays().catchError((_) => <HolidayItem>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _types = results[0] as List<LeaveType>;
        _balances = results[1] as List<LeaveBalance>;
        _requests = results[2] as List<LeaveRequest>;
        _holidays = results[3] as List<HolidayItem>;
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

  Future<void> _cancelRequest(int id) async {
    try {
      await widget.api.cancelLeaveRequest(id);
      if (!mounted) return;
      setState(() {
        _isError = false;
        _feedback = 'Pengajuan cuti berhasil dibatalkan.';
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

  Future<void> _openCreateModal() async {
    if (_types.isEmpty) {
      setState(() {
        _isError = true;
        _feedback =
            'Jenis cuti belum tersedia. Tarik ke bawah untuk memuat ulang.';
      });
      return;
    }

    int selectedTypeId = _types.first.id;
    DateTime startDate = DateTime.now();
    DateTime endDate = DateTime.now();
    XFile? pickedAttachment;
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;
    String? modalError;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> pickDate(bool isStart) async {
              final picked = await showDatePicker(
                context: ctx,
                initialDate: isStart ? startDate : endDate,
                firstDate: DateTime(2024),
                lastDate: DateTime(2030),
              );
              if (picked == null) return;
              setModalState(() {
                if (isStart) {
                  startDate = picked;
                  if (endDate.isBefore(startDate)) {
                    endDate = startDate;
                  }
                } else {
                  endDate = picked;
                }
              });
            }

            final selectedType = _types.firstWhere(
              (t) => t.id == selectedTypeId,
              orElse: () => _types.first,
            );
            final durationDays = endDate.difference(startDate).inDays + 1;

            return Padding(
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Ajukan Cuti Baru',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          StatusPill(
                            label: '$durationDays Hari',
                            bgColor: AppColors.primarySoft,
                            fgColor: AppColors.primaryDark,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pilih jenis cuti, rentang tanggal, dan lampiran jika dibutuhkan.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (modalError != null)
                        FeedbackBanner(message: modalError!, isError: true),
                      DropdownButtonFormField<int>(
                        initialValue: selectedTypeId,
                        decoration: const InputDecoration(
                          labelText: 'Jenis Cuti',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: _types
                            .map(
                              (t) => DropdownMenuItem(
                                value: t.id,
                                child: Text(
                                  t.requiresAttachment
                                      ? '${t.name} (Wajib Lampiran)'
                                      : t.name,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => selectedTypeId = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _DatePickTile(
                              label: 'Tanggal Mulai',
                              icon: Icons.calendar_today_rounded,
                              value: DateFormat(
                                'dd MMM yyyy',
                              ).format(startDate),
                              onTap: () => pickDate(true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DatePickTile(
                              label: 'Tanggal Selesai',
                              icon: Icons.event_rounded,
                              value: DateFormat('dd MMM yyyy').format(endDate),
                              onTap: () => pickDate(false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picker = ImagePicker();
                          final img = await picker.pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 75,
                          );
                          if (img != null) {
                            setModalState(() => pickedAttachment = img);
                          }
                        },
                        icon: const Icon(Icons.attach_file_rounded, size: 18),
                        label: Text(
                          pickedAttachment != null
                              ? 'Lampiran: ${pickedAttachment!.name}'
                              : selectedType.requiresAttachment
                              ? 'Unggah Surat Dokter (Wajib)'
                              : 'Unggah Lampiran (Opsional)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: reasonCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Alasan Cuti',
                          hintText:
                              'Jelaskan keperluan cuti (min. 5 karakter)...',
                        ),
                        validator: (v) => v == null || v.trim().length < 5
                            ? 'Alasan minimal 5 karakter'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      GradientActionButton(
                        label: 'Kirim Pengajuan Cuti',
                        icon: Icons.send_rounded,
                        loading: submitting,
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          setModalState(() {
                            submitting = true;
                            modalError = null;
                          });
                          try {
                            String? attUrl;
                            if (pickedAttachment != null) {
                              final bytes = await pickedAttachment!
                                  .readAsBytes();
                              attUrl = await widget.api.uploadBytes(
                                bytes,
                                pickedAttachment!.name,
                              );
                            }
                            await widget.api.createLeaveRequest(
                              leaveTypeId: selectedTypeId,
                              startDate: DateFormat(
                                'yyyy-MM-dd',
                              ).format(startDate),
                              endDate: DateFormat('yyyy-MM-dd').format(endDate),
                              reason: reasonCtrl.text.trim(),
                              attachmentUrl: attUrl,
                            );
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop(true);
                            }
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
            );
          },
        );
      },
    );

    reasonCtrl.dispose();

    if (submitted == true && mounted) {
      setState(() {
        _isError = false;
        _feedback = 'Pengajuan cuti berhasil dikirim ke alur approval.';
      });
      await _loadAll();
    }
  }

  String _formatDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat('dd MMM yyyy').format(parsed.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final totalRemaining = _balances.fold<double>(
      0,
      (sum, b) => sum + b.remainingDays,
    );
    final pendingCount = _requests
        .where((r) => r.status == 'pending_manager' || r.status == 'pending_hr')
        .length;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (_feedback != null)
            FeedbackBanner(
              message: _feedback!,
              isError: _isError,
              onDismiss: () => setState(() => _feedback = null),
            ),

          // Executive Leave Hero Card + Primary Action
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
                  color: Color(0x281E1B4B),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.flight_takeoff_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Portal Cuti Karyawan',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Kelola kuota tahunan & tracking approval',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xCCFFFFFF),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _LeaveHeroMetric(
                        label: 'Total Sisa Cuti',
                        value: '${totalRemaining.toStringAsFixed(0)} hari',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _LeaveHeroMetric(
                        label: 'Menunggu Approval',
                        value: '$pendingCount pengajuan',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _openCreateModal,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                  label: const Text('Ajukan Cuti Baru'),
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
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          const SectionHeader(
            title: 'Kuota Cuti Saya',
            subtitle: 'Saldo cuti aktif berdasarkan kategori',
          ),
          const SizedBox(height: 12),

          if (_balances.isEmpty && !_loading)
            const ModernCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Saldo cuti belum tersedia.',
                    style: TextStyle(color: AppColors.inkMuted),
                  ),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 10.0;
                final cols = _balances.length == 1
                    ? 1
                    : (_balances.length >= 3 &&
                          constraints.maxWidth >= 460 &&
                          _balances.length != 4)
                    ? 3
                    : 2;
                final standardWidth =
                    (constraints.maxWidth - (gap * (cols - 1))) / cols;

                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var idx = 0; idx < _balances.length; idx++)
                      _LeaveQuotaCard(
                        balance: _balances[idx],
                        index: idx,
                        width:
                            (cols == 2 &&
                                _balances.length.isOdd &&
                                idx == _balances.length - 1)
                            ? constraints.maxWidth
                            : standardWidth,
                      ),
                  ],
                );
              },
            ),

          if (_holidays.isNotEmpty) ...[
            const SizedBox(height: 20),
            SectionHeader(
              title: 'Hari Libur Nasional',
              subtitle: 'Jadwal libur resmi terdekat',
              trailing: OpenCalendarLinkButton(
                onTap: () => showHolidayCalendarSheet(context, _holidays),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _holidays
                  .take(6)
                  .map(
                    (h) => Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => showHolidayCalendarSheet(
                          context,
                          _holidays,
                          initialDate: parseEmployeeDate(h.holidayDate),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.roseSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _formatDate(h.holidayDate),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.rose,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  h.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],

          const SizedBox(height: 22),

          SectionHeader(
            title: 'Riwayat Pengajuan Cuti',
            trailing: StatusPill(
              label: '${_requests.length} pengajuan',
              bgColor: AppColors.surface,
              fgColor: AppColors.inkMuted,
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_requests.isEmpty)
            const ModernCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Belum ada pengajuan cuti.',
                    style: TextStyle(color: AppColors.inkMuted),
                  ),
                ),
              ),
            )
          else
            ..._requests.map(
              (lr) => _LeaveHistoryCard(
                request: lr,
                formattedStart: _formatDate(lr.startDate),
                formattedEnd: _formatDate(lr.endDate),
                onCancel:
                    (lr.status == 'pending_manager' ||
                        lr.status == 'pending_hr')
                    ? () => _cancelRequest(lr.id)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _LeaveQuotaCard extends StatelessWidget {
  const _LeaveQuotaCard({
    required this.balance,
    required this.index,
    required this.width,
  });

  final LeaveBalance balance;
  final int index;
  final double width;

  @override
  Widget build(BuildContext context) {
    const accents = [
      AppColors.primary,
      AppColors.emerald,
      AppColors.amber,
      Color(0xFF0284C7),
    ];
    const softBgs = [
      AppColors.primarySoft,
      AppColors.emeraldSoft,
      AppColors.amberSoft,
      AppColors.skySoft,
    ];
    const icons = [
      Icons.event_available_rounded,
      Icons.local_hospital_outlined,
      Icons.favorite_outline_rounded,
      Icons.event_note_rounded,
    ];
    final accent = accents[index % accents.length];
    final softBg = softBgs[index % softBgs.length];
    final iconData = icons[index % icons.length];
    final ratio = balance.allocatedDays > 0
        ? (balance.remainingDays / balance.allocatedDays).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  iconData,
                  size: 15,
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  balance.leaveTypeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                balance.remainingDays.toStringAsFixed(0),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '/ ${balance.allocatedDays.toStringAsFixed(0)} hari',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Terpakai: ${balance.usedDays.toStringAsFixed(0)} hari',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.inkSubtle,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 6,
              value: ratio,
              backgroundColor: AppColors.surfaceMuted,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaveHeroMetric extends StatelessWidget {
  const _LeaveHeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DatePickTile extends StatelessWidget {
  const _DatePickTile({
    required this.label,
    required this.icon,
    required this.value,
    required this.onTap,
  });

  final String label;
  final IconData icon;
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

class _LeaveHistoryCard extends StatelessWidget {
  const _LeaveHistoryCard({
    required this.request,
    required this.formattedStart,
    required this.formattedEnd,
    this.onCancel,
  });

  final LeaveRequest request;
  final String formattedStart;
  final String formattedEnd;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final style = AppStatusStyle.resolve(request.status);

    return ModernCard(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.leaveTypeName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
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
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.date_range_rounded,
                  size: 15,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '$formattedStart – $formattedEnd',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${request.totalDays.toStringAsFixed(0)} hari',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            request.reason,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.inkMuted,
              height: 1.45,
            ),
          ),
          if (request.attachmentUrl != null &&
              request.attachmentUrl!.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: StatusPill(
                label: 'Lampiran Terunggah',
                bgColor: AppColors.primarySoft,
                fgColor: AppColors.primary,
                icon: Icons.attach_file_rounded,
              ),
            ),
          if (request.decisionComment != null &&
              request.decisionComment!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD6DCFF)),
                ),
                child: Text(
                  'Catatan Approval: ${request.decisionComment}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          if (onCancel != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onCancel,
                icon: const Icon(
                  Icons.cancel_outlined,
                  size: 16,
                  color: AppColors.rose,
                ),
                label: const Text(
                  'Batalkan Pengajuan',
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
  }
}
