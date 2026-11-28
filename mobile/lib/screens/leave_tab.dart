import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:hris_mobile/models/hris_models.dart';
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
        widget.api.getLeaveBalances(),
        widget.api.getLeaveRequests(),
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
    if (_types.isEmpty) return;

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
                            fgColor: AppColors.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (modalError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.roseSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            modalError!,
                            style: const TextStyle(
                              color: Color(0xFFBE123C),
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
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
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => pickDate(true),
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
                                    const Text(
                                      'Tanggal Mulai',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_rounded,
                                          size: 14,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          DateFormat('dd MMM yyyy')
                                              .format(startDate),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => pickDate(false),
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
                                    const Text(
                                      'Tanggal Selesai',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.event_rounded,
                                          size: 14,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          DateFormat('dd MMM yyyy')
                                              .format(endDate),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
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
                                  String? attUrl;
                                  if (pickedAttachment != null) {
                                    final bytes =
                                        await pickedAttachment!.readAsBytes();
                                    attUrl = await widget.api.uploadBytes(
                                      bytes,
                                      pickedAttachment!.name,
                                    );
                                  }
                                  await widget.api.createLeaveRequest(
                                    leaveTypeId: selectedTypeId,
                                    startDate: DateFormat('yyyy-MM-dd')
                                        .format(startDate),
                                    endDate: DateFormat('yyyy-MM-dd')
                                        .format(endDate),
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
                        child: submitting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Kirim Pengajuan Cuti'),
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
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _loadAll,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 92),
            children: [
              if (_feedback != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _isError
                        ? AppColors.roseSoft
                        : AppColors.emeraldSoft,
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

              const Text(
                'Kuota Cuti Saya',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),

              SizedBox(
                height: 132,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _balances.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final b = _balances[idx];
                    final accents = [
                      AppColors.primary,
                      AppColors.emerald,
                      AppColors.amber,
                    ];
                    final accent = accents[idx % accents.length];
                    final ratio = b.allocatedDays > 0
                        ? (b.remainingDays / b.allocatedDays).clamp(0.0, 1.0)
                        : 0.0;

                    return Container(
                      width: 176,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0A0F172A),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            b.leaveTypeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.inkMuted,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                b.remainingDays.toStringAsFixed(0),
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '/ ${b.allocatedDays.toStringAsFixed(0)} hari',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.inkSubtle,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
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
                  },
                ),
              ),

              if (_holidays.isNotEmpty) ...[
                const SizedBox(height: 18),
                ModernCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Hari Libur Nasional Terdaftar',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _holidays
                            .take(4)
                            .map(
                              (h) => StatusPill(
                                label: '${_formatDate(h.holidayDate)} · ${h.name}',
                                bgColor: AppColors.roseSoft,
                                fgColor: AppColors.rose,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 22),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Riwayat Pengajuan Cuti',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    '${_requests.length} pengajuan',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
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
                    onCancel: (lr.status == 'pending_manager' ||
                            lr.status == 'pending_hr')
                        ? () => _cancelRequest(lr.id)
                        : null,
                  ),
                ),
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: _openCreateModal,
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 3,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Ajukan Cuti',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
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
    String label = request.status;
    Color bg = AppColors.surfaceMuted;
    Color fg = AppColors.inkMuted;
    IconData icon = Icons.hourglass_top_rounded;

    switch (request.status) {
      case 'pending_manager':
        label = 'Menunggu Manager';
        bg = AppColors.amberSoft;
        fg = AppColors.amber;
        icon = Icons.schedule_rounded;
        break;
      case 'pending_hr':
        label = 'Menunggu HR';
        bg = AppColors.primarySoft;
        fg = AppColors.primary;
        icon = Icons.verified_user_outlined;
        break;
      case 'approved':
        label = 'Disetujui';
        bg = AppColors.emeraldSoft;
        fg = AppColors.emerald;
        icon = Icons.check_circle_outline_rounded;
        break;
      case 'rejected':
        label = 'Ditolak';
        bg = AppColors.roseSoft;
        fg = AppColors.rose;
        icon = Icons.cancel_outlined;
        break;
      case 'cancelled':
        label = 'Dibatalkan';
        bg = AppColors.surfaceMuted;
        fg = AppColors.inkMuted;
        icon = Icons.block_rounded;
        break;
    }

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
              StatusPill(
                label: label,
                bgColor: bg,
                fgColor: fg,
                icon: icon,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.date_range_rounded,
                size: 15,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                '$formattedStart – $formattedEnd',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${request.totalDays.toStringAsFixed(0)} hari',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            request.reason,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.inkMuted,
              height: 1.4,
            ),
          ),
          if (request.attachmentUrl != null && request.attachmentUrl!.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Lampiran terunggah ✓',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (request.decisionComment != null &&
              request.decisionComment!.isNotEmpty)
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
                  'Catatan Approval: ${request.decisionComment}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.ink,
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
                  style: TextStyle(color: AppColors.rose, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
