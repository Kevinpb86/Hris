import 'package:flutter/material.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/employee_badge_utils.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

enum _ApprovalFilter { all, leave, overtime, correction }

class ApprovalTab extends StatefulWidget {
  const ApprovalTab({
    super.key,
    required this.api,
    this.onPendingCountChanged,
  });

  final HrisApiClient api;
  final ValueChanged<int>? onPendingCountChanged;

  @override
  State<ApprovalTab> createState() => _ApprovalTabState();
}

class _ApprovalTabState extends State<ApprovalTab> {
  List<ApprovalItem> _items = [];
  List<ApprovalItem> _historyItems = [];
  _ApprovalFilter _filter = _ApprovalFilter.all;
  bool _showHistory = false;
  bool _loading = true;
  String? _feedback;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _isError = false;
    });
    try {
      final results = await Future.wait([
        widget.api.getApprovals(status: 'pending'),
        widget.api.getApprovals(status: 'all').catchError((_) => <ApprovalItem>[]),
      ]);
      if (!mounted) return;
      final pending = results[0];
      final history = results[1]
          .where((e) => e.status.toLowerCase() != 'pending')
          .toList();
      setState(() {
        _items = pending;
        _historyItems = history;
      });
      widget.onPendingCountChanged?.call(pending.length);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<ApprovalItem> get _filteredItems {
    final source = _showHistory ? _historyItems : _items;
    switch (_filter) {
      case _ApprovalFilter.all:
        return source;
      case _ApprovalFilter.leave:
        return source.where((e) => e.entityType == 'leave_request').toList();
      case _ApprovalFilter.overtime:
        return source.where((e) => e.entityType == 'overtime').toList();
      case _ApprovalFilter.correction:
        return source
            .where((e) => e.entityType == 'attendance_correction')
            .toList();
    }
  }

  Future<void> _openDecisionSheet(ApprovalItem item, String action) async {
    final isApprove = action == 'approve';
    final decided = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => _DecisionSheet(
        item: item,
        action: action,
        onSubmit: (comment) => widget.api.decideApproval(
          id: item.id,
          action: action,
          comment: comment,
        ),
      ),
    );

    if (decided == true && mounted) {
      setState(() {
        _items = _items.where((e) => e.id != item.id).toList();
        _isError = false;
        _feedback = isApprove
            ? 'Pengajuan ${item.requester} berhasil disetujui.'
            : 'Pengajuan ${item.requester} ditolak.';
      });
      widget.onPendingCountChanged?.call(_items.length);
    }
  }

  ({String label, Color bg, Color fg}) _categoryStyle(String entityType) {
    switch (entityType) {
      case 'leave_request':
        return (
          label: 'Cuti',
          bg: AppColors.primarySoft,
          fg: AppColors.primaryDark,
        );
      case 'overtime':
        return (
          label: 'Lembur',
          bg: AppColors.amberSoft,
          fg: AppColors.amber,
        );
      case 'attendance_correction':
        return (
          label: 'Koreksi',
          bg: AppColors.skySoft,
          fg: const Color(0xFF0284C7),
        );
      default:
        return (
          label: 'Payroll',
          bg: AppColors.emeraldSoft,
          fg: AppColors.emerald,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final leaveCount =
        _items.where((e) => e.entityType == 'leave_request').length;
    final otherCount = _items.length - leaveCount;
    final filtered = _filteredItems;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (_feedback != null)
            FeedbackBanner(
              message: _feedback!,
              isError: _isError,
              onDismiss: () => setState(() => _feedback = null),
            ),

          // Hero Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment(-0.85, -1.0),
                end: Alignment(0.95, 1.0),
                colors: kEmployeeHeroGradientColors,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x281E1B4B),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Khusus Manager & HR',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.78),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Pusat Approval Tim',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                      ),
                      child: Text(
                        '${_items.length} Menunggu',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStatBox(
                        label: 'Pengajuan Cuti',
                        value: '$leaveCount menunggu',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _HeroStatBox(
                        label: 'Lembur & Koreksi',
                        value: '$otherCount menunggu',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Mode Toggle: Menunggu vs Riwayat
          Container(
            height: 40,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFE7ECF6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _FilterButton(
                  label: 'Menunggu (${_items.length})',
                  selected: !_showHistory,
                  onTap: () => setState(() => _showHistory = false),
                ),
                _FilterButton(
                  label: 'Riwayat (${_historyItems.length})',
                  selected: _showHistory,
                  onTap: () => setState(() => _showHistory = true),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Filter Bar
          Container(
            height: 40,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFE7ECF6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _FilterButton(
                  label: 'Semua (${_items.length})',
                  selected: _filter == _ApprovalFilter.all,
                  onTap: () => setState(() => _filter = _ApprovalFilter.all),
                ),
                _FilterButton(
                  label: 'Cuti ($leaveCount)',
                  selected: _filter == _ApprovalFilter.leave,
                  onTap: () => setState(() => _filter = _ApprovalFilter.leave),
                ),
                _FilterButton(
                  label: 'Lembur',
                  selected: _filter == _ApprovalFilter.overtime,
                  onTap: () =>
                      setState(() => _filter = _ApprovalFilter.overtime),
                ),
                _FilterButton(
                  label: 'Koreksi',
                  selected: _filter == _ApprovalFilter.correction,
                  onTap: () =>
                      setState(() => _filter = _ApprovalFilter.correction),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            const ModernCard(
              padding: EdgeInsets.all(22),
              child: Text(
                'Semua pengajuan pada kategori ini sudah diproses.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkMuted,
                ),
              ),
            )
          else
            for (final item in filtered) ...[
              _ApprovalRequestCard(
                item: item,
                category: _categoryStyle(item.entityType),
                isHistory: _showHistory,
                onReject: () => _openDecisionSheet(item, 'reject'),
                onApprove: () => _openDecisionSheet(item, 'approve'),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _HeroStatBox extends StatelessWidget {
  const _HeroStatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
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
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x120F172A),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppColors.heroIndigo : AppColors.inkMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovalRequestCard extends StatelessWidget {
  const _ApprovalRequestCard({
    required this.item,
    required this.category,
    this.isHistory = false,
    required this.onReject,
    required this.onApprove,
  });

  final ApprovalItem item;
  final ({String label, Color bg, Color fg}) category;
  final bool isHistory;
  final VoidCallback onReject;
  final VoidCallback onApprove;

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                alignment: Alignment.center,
                child: Text(
                  employeeInitials(item.requester),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.requester,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      '${item.department} · ${item.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: category.label,
                bgColor: category.bg,
                fgColor: category.fg,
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
            child: Text(
              item.summaryInfo,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (isHistory) ...[
            Row(
              children: [
                StatusPill(
                  label: item.status.toLowerCase() == 'approved'
                      ? 'Disetujui'
                      : 'Ditolak',
                  bgColor: item.status.toLowerCase() == 'approved'
                      ? AppColors.emeraldSoft
                      : AppColors.roseSoft,
                  fgColor: item.status.toLowerCase() == 'approved'
                      ? AppColors.emerald
                      : AppColors.rose,
                ),
                if (item.comment != null && item.comment!.trim().isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.comment!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ] else
            Row(
              children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onReject,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.roseSoft,
                    foregroundColor: AppColors.rose,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text(
                    'Tolak',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onApprove,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text(
                    'Setujui',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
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

class _DecisionSheet extends StatefulWidget {
  const _DecisionSheet({
    required this.item,
    required this.action,
    required this.onSubmit,
  });

  final ApprovalItem item;
  final String action;
  final Future<void> Function(String comment) onSubmit;

  @override
  State<_DecisionSheet> createState() => _DecisionSheetState();
}

class _DecisionSheetState extends State<_DecisionSheet> {
  final _commentCtrl = TextEditingController();
  bool _submitting = false;
  String? _modalError;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isApprove = widget.action == 'approve';
    final item = widget.item;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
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
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isApprove
                              ? 'Setujui Pengajuan?'
                              : 'Tolak Pengajuan?',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.requester} · ${item.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPill(
                    label: isApprove ? 'Approve' : 'Reject',
                    bgColor: isApprove
                        ? AppColors.emeraldSoft
                        : AppColors.roseSoft,
                    fgColor: isApprove ? AppColors.emerald : AppColors.rose,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  item.summaryInfo,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_modalError != null)
                FeedbackBanner(
                  message: _modalError!,
                  isError: true,
                  onDismiss: () => setState(() => _modalError = null),
                ),
              TextField(
                controller: _commentCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isApprove
                      ? 'Catatan Approval (Opsional)'
                      : 'Alasan Penolakan (Wajib)',
                  hintText: isApprove
                      ? 'Contoh: Disetujui, pastikan handover selesai.'
                      : 'Contoh: Jadwal bentrok dengan rilis produksi.',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.surfaceMuted,
                        foregroundColor: AppColors.ink,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Batal',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _submitting
                          ? null
                          : () async {
                              if (!isApprove &&
                                  _commentCtrl.text.trim().isEmpty) {
                                setState(
                                  () => _modalError =
                                      'Mohon isi alasan penolakan.',
                                );
                                return;
                              }
                              setState(() {
                                _submitting = true;
                                _modalError = null;
                              });
                              try {
                                await widget.onSubmit(_commentCtrl.text.trim());
                                if (context.mounted) {
                                  Navigator.of(context).pop(true);
                                }
                              } catch (err) {
                                if (!mounted) return;
                                setState(() {
                                  _modalError = err.toString();
                                  _submitting = false;
                                });
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isApprove ? AppColors.emerald : AppColors.rose,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              isApprove
                                  ? Icons.check_rounded
                                  : Icons.close_rounded,
                              size: 18,
                            ),
                      label: Text(
                        isApprove ? 'Konfirmasi Setujui' : 'Konfirmasi Tolak',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
