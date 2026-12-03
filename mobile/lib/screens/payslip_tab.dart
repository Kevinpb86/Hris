import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/services/pdf_saver.dart';
import 'package:hris_mobile/theme/app_theme.dart';

enum _PayslipStatusFilter { all, paid, approved }

class PayslipTab extends StatefulWidget {
  const PayslipTab({
    super.key,
    required this.api,
    this.employee,
    this.pdfSaver,
  });

  final HrisApiClient api;
  final EmployeeProfile? employee;
  final Future<String> Function(Uint8List bytes, String filename)? pdfSaver;

  @override
  State<PayslipTab> createState() => _PayslipTabState();
}

class _PayslipTabState extends State<PayslipTab> {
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

  static const _heroGradientColors = <Color>[
    Color(0xFF16143A),
    Color(0xFF26236B),
    Color(0xFF4338CA),
  ];

  bool _loading = true;
  bool _hideNominal = false;
  _PayslipStatusFilter _filter = _PayslipStatusFilter.all;
  List<PayrollSlip> _slips = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.api.getMyPayslips();
      if (!mounted) return;
      setState(() => _slips = list);
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = err.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _idr(double val) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(val);
  }

  String _displayMoney(double val) => _hideNominal ? 'Rp ••••••••' : _idr(val);

  String _bankAccountLabel() {
    final bank = widget.employee?.bankName?.trim() ?? '';
    final acc = widget.employee?.bankAccountNumber?.trim() ?? '';
    if (bank.isNotEmpty && acc.isNotEmpty) {
      final tail = acc.length > 4 ? acc.substring(acc.length - 4) : acc;
      return '$bank · ••••$tail';
    }
    if (bank.isNotEmpty) return bank;
    if (acc.isNotEmpty) {
      final tail = acc.length > 4 ? acc.substring(acc.length - 4) : acc;
      return 'Rekening · ••••$tail';
    }
    return 'Rekening Payroll Terdaftar';
  }

  String _formatPayDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '-';
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw.trim();
    final dt = raw.contains('T') ? parsed.toLocal() : parsed;
    final mon = _monthsId[dt.month] ?? dt.month.toString();
    return '${dt.day} $mon ${dt.year}';
  }

  _PayslipStatusStyle _statusStyle(String rawStatus) {
    switch (rawStatus.toLowerCase()) {
      case 'paid':
        return const _PayslipStatusStyle(
          label: 'Dibayarkan',
          bgColor: AppColors.emeraldSoft,
          fgColor: Color(0xFF047857),
          borderColor: Color(0xFFA7F3D0),
          heroBgColor: Color(0x4010B981),
          heroBorderColor: Color(0x666EE7B7),
          heroFgColor: Color(0xFFD1FAE5),
          heroDotColor: Color(0xFF34D399),
        );
      case 'approved':
        return const _PayslipStatusStyle(
          label: 'Disetujui',
          bgColor: AppColors.primarySoft,
          fgColor: Color(0xFF4338CA),
          borderColor: Color(0xFFC7D2FE),
          heroBgColor: Color(0x406366F1),
          heroBorderColor: Color(0x66C7D2FE),
          heroFgColor: Color(0xFFE0E7FF),
          heroDotColor: Color(0xFFA5B4FC),
        );
      default:
        return _PayslipStatusStyle(
          label: rawStatus,
          bgColor: AppColors.surfaceMuted,
          fgColor: AppColors.inkMuted,
          borderColor: AppColors.border,
          heroBgColor: Colors.white.withValues(alpha: 0.16),
          heroBorderColor: Colors.white.withValues(alpha: 0.28),
          heroFgColor: Colors.white,
          heroDotColor: const Color(0xFFCBD5E1),
        );
    }
  }

  List<PayrollSlip> get _filteredSlips {
    switch (_filter) {
      case _PayslipStatusFilter.all:
        return _slips;
      case _PayslipStatusFilter.paid:
        return _slips.where((s) => s.status.toLowerCase() == 'paid').toList();
      case _PayslipStatusFilter.approved:
        return _slips
            .where((s) => s.status.toLowerCase() == 'approved')
            .toList();
    }
  }

  void _openDetail(PayrollSlip slip) {
    final style = _statusStyle(slip.status);
    final bankLabel = _bankAccountLabel();
    final payDateLabel = _formatPayDate(slip.payDate);
    final earnings = slip.items
        .where((i) => i.componentType != 'deduction')
        .toList();
    final deductions = slip.items
        .where((i) => i.componentType == 'deduction')
        .toList();
    var downloadingPdf = false;
    String? pdfMessage;
    var pdfIsError = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 300),
        reverseDuration: Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => SafeArea(
          top: false,
          child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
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

                // Sheet Header
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slip.periodName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const Text(
                            'Rincian Slip Gaji Karyawan',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _PayslipStatusPill(style: style),
                  ],
                ),
                const SizedBox(height: 14),

                // Payout Account & Date Meta Strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.account_balance_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          bankLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 165),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Tgl Bayar: $payDateLabel',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Earnings Breakdown Card
                _BreakdownSectionCard(
                  title: 'PENDAPATAN',
                  totalText: _idr(slip.grossSalary),
                  bgColor: AppColors.emeraldSoft.withValues(alpha: 0.7),
                  borderColor: const Color(0xFFA7F3D0),
                  dividerColor: const Color(0x99A7F3D0),
                  headerColor: const Color(0xFF047857),
                  rows: earnings.isEmpty
                      ? [
                          _SlipItemRow(
                            name: 'Gaji Pokok',
                            amountText: '+${_idr(slip.baseSalary)}',
                            amountColor: const Color(0xFF047857),
                          ),
                          if (slip.totalAllowances > 0)
                            _SlipItemRow(
                              name: 'Total Tunjangan',
                              amountText: '+${_idr(slip.totalAllowances)}',
                              amountColor: const Color(0xFF047857),
                            ),
                          if (slip.overtimePay > 0)
                            _SlipItemRow(
                              name: 'Upah Lembur',
                              amountText: '+${_idr(slip.overtimePay)}',
                              amountColor: const Color(0xFF047857),
                            ),
                        ]
                      : earnings
                            .map(
                              (item) => _SlipItemRow(
                                name: item.componentName,
                                amountText: '+${_idr(item.amount)}',
                                amountColor: const Color(0xFF047857),
                              ),
                            )
                            .toList(),
                ),

                const SizedBox(height: 12),

                // Deductions & Tax Breakdown Card
                _BreakdownSectionCard(
                  title: 'POTONGAN & PAJAK',
                  totalText: '-${_idr(slip.totalDeductions)}',
                  bgColor: AppColors.roseSoft.withValues(alpha: 0.75),
                  borderColor: const Color(0xFFFECDD3),
                  dividerColor: const Color(0x99FECDD3),
                  headerColor: const Color(0xFFBE123C),
                  rows: deductions.isEmpty
                      ? [
                          _SlipItemRow(
                            name: 'BPJS Kesehatan & Ketenagakerjaan',
                            amountText: '-${_idr(slip.bpjsDeduction)}',
                            amountColor: AppColors.rose,
                          ),
                          _SlipItemRow(
                            name: 'Pajak Penghasilan (PPh 21)',
                            amountText: '-${_idr(slip.taxPPh21)}',
                            amountColor: AppColors.rose,
                          ),
                        ]
                      : deductions
                            .map(
                              (item) => _SlipItemRow(
                                name: item.componentName,
                                amountText: '-${_idr(item.amount)}',
                                amountColor: AppColors.rose,
                              ),
                            )
                            .toList(),
                ),

                const SizedBox(height: 14),

                // Earnings Composition Bar
                const Text(
                  'Komposisi Pendapatan (Pokok + Tunjangan + Lembur)',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                _EarningsCompositionBar(
                  baseSalary: slip.baseSalary,
                  allowances: slip.totalAllowances,
                  overtimePay: slip.overtimePay,
                ),

                const SizedBox(height: 16),

                // Final Take Home Pay Highlight Banner
                RepaintBoundary(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment(-0.8, -1.0),
                        end: Alignment(0.9, 1.0),
                        colors: _heroGradientColors,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x241E1B4B),
                          blurRadius: 14,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _SummaryDarkRow(
                          label: 'Pendapatan Kotor',
                          value: _idr(slip.grossSalary),
                          valueColor: Colors.white,
                        ),
                        const SizedBox(height: 6),
                        _SummaryDarkRow(
                          label: 'Total Potongan',
                          value: '-${_idr(slip.totalDeductions)}',
                          valueColor: const Color(0xFFFDA4AF),
                        ),
                        const Divider(color: Color(0x33FFFFFF), height: 20),
                        _SummaryDarkRow(
                          label: 'Take Home Pay',
                          value: _idr(slip.netSalary),
                          valueColor: const Color(0xFF6EE7B7),
                          emphasize: true,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                if (pdfMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: pdfIsError
                          ? AppColors.roseSoft
                          : AppColors.emeraldSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: pdfIsError
                            ? const Color(0xFFFECDD3)
                            : const Color(0xFFA7F3D0),
                      ),
                    ),
                    child: Text(
                      pdfMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: pdfIsError ? AppColors.rose : AppColors.emerald,
                      ),
                    ),
                  ),
                ],

                GradientActionButton(
                  label: downloadingPdf
                      ? 'Menyiapkan PDF...'
                      : 'Unduh PDF Slip Gaji',
                  icon: Icons.picture_as_pdf_rounded,
                  loading: downloadingPdf,
                  onPressed: downloadingPdf
                      ? null
                      : () async {
                          setModalState(() {
                            downloadingPdf = true;
                            pdfMessage = null;
                            pdfIsError = false;
                          });
                          try {
                            final bytes =
                                await widget.api.getPayslipPdfBytes(slip.id);
                            final safePeriod = slip.periodName
                                .toLowerCase()
                                .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
                            final saver = widget.pdfSaver ?? savePdfBytes;
                            final savedMsg = await saver(
                              bytes,
                              'slip-gaji-$safePeriod.pdf',
                            );
                            if (!modalCtx.mounted) return;
                            setModalState(() {
                              pdfIsError = false;
                              pdfMessage = 'Slip gaji PDF siap: $savedMsg';
                            });
                          } catch (err) {
                            if (!modalCtx.mounted) return;
                            setModalState(() {
                              pdfIsError = true;
                              pdfMessage = err.toString();
                            });
                          } finally {
                            if (modalCtx.mounted) {
                              setModalState(() => downloadingPdf = false);
                            }
                          }
                        },
                ),

                const SizedBox(height: 8),

                // Close Button
                FilledButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF1F5F9),
                    foregroundColor: const Color(0xFF334155),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Tutup Rincian'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latest = _slips.isNotEmpty ? _slips.first : null;
    final latestStyle = latest != null ? _statusStyle(latest.status) : null;
    final filteredSlips = _filteredSlips;
    final paidCount = _slips
        .where((s) => s.status.toLowerCase() == 'paid')
        .length;
    final approvedCount = _slips
        .where((s) => s.status.toLowerCase() == 'approved')
        .length;
    final bankLabel = _bankAccountLabel();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SectionHeader(
            title: 'Slip Gaji Pribadi',
            subtitle:
                'Ketuk kartu periode untuk rincian BPJS, tunjangan & pajak',
            trailing: IconButton(
              tooltip: _hideNominal
                  ? 'Tampilkan Nominal'
                  : 'Sembunyikan Nominal',
              onPressed: () => setState(() => _hideNominal = !_hideNominal),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                fixedSize: const Size(40, 40),
              ),
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.82, end: 1.0).animate(anim),
                    child: child,
                  ),
                ),
                child: Icon(
                  _hideNominal
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  key: ValueKey(_hideNominal),
                  size: 19,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.02),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: _error != null
                ? KeyedSubtree(
                    key: const ValueKey('payslip-error'),
                    child: FeedbackBanner(
                      message: _error!,
                      isError: true,
                      onDismiss: () => setState(() => _error = null),
                    ),
                  )
                : _loading
                ? const _PayslipLoadingSkeleton(
                    key: ValueKey('payslip-loading'),
                  )
                : _slips.isEmpty
                ? const ModernCard(
                    key: ValueKey('payslip-empty'),
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 36,
                              color: AppColors.inkSubtle,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Belum ada slip gaji yang disetujui.',
                              style: TextStyle(
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : Column(
                    key: const ValueKey('payslip-content'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (latest != null && latestStyle != null) ...[
                        _LatestPayslipHeroCard(
                          slip: latest,
                          statusStyle: latestStyle,
                          bankLabel: bankLabel,
                          hideNominal: _hideNominal,
                          formatIdr: _idr,
                          displayMoney: _displayMoney,
                          onTap: () => _openDetail(latest),
                        ),
                        const SizedBox(height: 20),
                      ],
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Riwayat Periode',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 160),
                              child: Text(
                                '${filteredSlips.length} periode',
                                key: ValueKey(filteredSlips.length),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Status Filter Segmented Bar
                      _PayslipFilterBar(
                        selected: _filter,
                        allCount: _slips.length,
                        paidCount: paidCount,
                        approvedCount: approvedCount,
                        onSelect: (next) => setState(() => _filter = next),
                      ),
                      const SizedBox(height: 12),

                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.025),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: filteredSlips.isEmpty
                              ? ModernCard(
                                  key: ValueKey('empty-$_filter'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 22,
                                  ),
                                  child: Column(
                                    children: [
                                      const Text(
                                        'Tidak ada slip gaji dengan status ini.',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: () => setState(
                                          () => _filter =
                                              _PayslipStatusFilter.all,
                                        ),
                                        child: const Text(
                                          'Tampilkan Semua Periode',
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Column(
                                  key: ValueKey(
                                    'list-${_filter.name}-${filteredSlips.length}',
                                  ),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (final slip in filteredSlips)
                                      _PayslipHistoryCard(
                                        slip: slip,
                                        style: _statusStyle(slip.status),
                                        netText: _displayMoney(slip.netSalary),
                                        baseText:
                                            'Pokok: ${_displayMoney(slip.baseSalary)}',
                                        deductionText: _hideNominal
                                            ? 'Potongan: Rp •••••'
                                            : 'Potongan: -${_idr(slip.totalDeductions)}',
                                        onTap: () => _openDetail(slip),
                                      ),
                                  ],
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

class _PayslipStatusStyle {
  const _PayslipStatusStyle({
    required this.label,
    required this.bgColor,
    required this.fgColor,
    required this.borderColor,
    required this.heroBgColor,
    required this.heroBorderColor,
    required this.heroFgColor,
    required this.heroDotColor,
  });

  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color borderColor;
  final Color heroBgColor;
  final Color heroBorderColor;
  final Color heroFgColor;
  final Color heroDotColor;
}

class _PayslipStatusPill extends StatelessWidget {
  const _PayslipStatusPill({required this.style});

  final _PayslipStatusStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: style.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 13,
            color: style.fgColor,
          ),
          const SizedBox(width: 4),
          Text(
            style.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: style.fgColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestPayslipHeroCard extends StatelessWidget {
  const _LatestPayslipHeroCard({
    required this.slip,
    required this.statusStyle,
    required this.bankLabel,
    required this.hideNominal,
    required this.formatIdr,
    required this.displayMoney,
    required this.onTap,
  });

  final PayrollSlip slip;
  final _PayslipStatusStyle statusStyle;
  final String bankLabel;
  final bool hideNominal;
  final String Function(double) formatIdr;
  final String Function(double) displayMoney;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = slip.grossSalary > 0
        ? slip.grossSalary
        : (slip.netSalary + slip.totalDeductions);
    final netRatio = total > 0 ? (slip.netSalary / total).clamp(0.0, 1.0) : 1.0;
    final netSharePct = (netRatio * 100).round();
    final netFlex = (netRatio * 1000).round().clamp(0, 1000);
    final dedFlex = (1000 - netFlex).clamp(0, 1000);

    return RepaintBoundary(
      child: _TactilePressable(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment(-0.8, -1.0),
              end: Alignment(0.9, 1.0),
              colors: _PayslipTabState._heroGradientColors,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x301E1B4B),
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
                  Expanded(
                    child: Text(
                      'Periode Terbaru · ${slip.periodName}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusStyle.heroBgColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: statusStyle.heroBorderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: statusStyle.heroDotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusStyle.label,
                          style: TextStyle(
                            color: statusStyle.heroFgColor,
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
                'Take Home Pay (Gaji Bersih)',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.white.withValues(alpha: 0.76),
                ),
              ),
              const SizedBox(height: 3),
              _AnimatedMoneyText(
                text: displayMoney(slip.netSalary),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.6,
                  height: 1.12,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 14),

              // Gross vs Deduction Proportion Bar
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Rasio Bersih vs Potongan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.white.withValues(alpha: 0.80),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$netSharePct% Bersih',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6EE7B7),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 480),
                curve: Curves.easeOutCubic,
                builder: (context, progress, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 8,
                    color: Colors.white.withValues(alpha: 0.15),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress,
                      child: Row(
                        children: [
                          if (netFlex > 0)
                            Expanded(
                              flex: netFlex,
                              child: Container(color: const Color(0xFF34D399)),
                            ),
                          if (dedFlex > 0)
                            Expanded(
                              flex: dedFlex,
                              child: Container(color: const Color(0xFFFB7185)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 2-Column Bento Breakdown
              Row(
                children: [
                  Expanded(
                    child: _HeroSlipStat(
                      icon: Icons.trending_up_rounded,
                      label: 'Pendapatan Kotor',
                      value: displayMoney(slip.grossSalary),
                      valueColor: const Color(0xFF6EE7B7),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _HeroSlipStat(
                      icon: Icons.trending_down_rounded,
                      label: 'Total Potongan',
                      value: hideNominal
                          ? 'Rp ••••••••'
                          : '-${formatIdr(slip.totalDeductions)}',
                      valueColor: const Color(0xFFFDA4AF),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Footer with Bank & Detail CTA
              Container(
                padding: const EdgeInsets.only(top: 11),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_rounded,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.76),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        bankLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 205),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Lihat Rincian Komponen',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                          ],
                        ),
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

class _HeroSlipStat extends StatelessWidget {
  const _HeroSlipStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
              Icon(icon, size: 13, color: valueColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.80),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _AnimatedMoneyText(
            text: value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _PayslipFilterBar extends StatelessWidget {
  const _PayslipFilterBar({
    required this.selected,
    required this.allCount,
    required this.paidCount,
    required this.approvedCount,
    required this.onSelect,
  });

  final _PayslipStatusFilter selected;
  final int allCount;
  final int paidCount;
  final int approvedCount;
  final ValueChanged<_PayslipStatusFilter> onSelect;

  Alignment get _indicatorAlignment {
    switch (selected) {
      case _PayslipStatusFilter.all:
        return Alignment.centerLeft;
      case _PayslipStatusFilter.paid:
        return Alignment.center;
      case _PayslipStatusFilter.approved:
        return Alignment.centerRight;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE7ECF6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: _indicatorAlignment,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x140F172A),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              _FilterPill(
                label: 'Semua ($allCount)',
                selected: selected == _PayslipStatusFilter.all,
                onTap: () => onSelect(_PayslipStatusFilter.all),
              ),
              _FilterPill(
                label: 'Dibayarkan ($paidCount)',
                selected: selected == _PayslipStatusFilter.paid,
                onTap: () => onSelect(_PayslipStatusFilter.paid),
              ),
              _FilterPill(
                label: 'Disetujui ($approvedCount)',
                selected: selected == _PayslipStatusFilter.approved,
                onTap: () => onSelect(_PayslipStatusFilter.approved),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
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
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppColors.heroIndigo : AppColors.inkMuted,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EarningsCompositionBar extends StatelessWidget {
  const _EarningsCompositionBar({
    required this.baseSalary,
    required this.allowances,
    required this.overtimePay,
  });

  final double baseSalary;
  final double allowances;
  final double overtimePay;

  @override
  Widget build(BuildContext context) {
    final base = baseSalary > 0 ? baseSalary : 0.0;
    final allow = allowances > 0 ? allowances : 0.0;
    final ot = overtimePay > 0 ? overtimePay : 0.0;
    final total = base + allow + ot;

    if (total <= 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Container(height: 8, color: const Color(0xFFF1F5F9)),
      );
    }

    final segments = <(int flex, Color color)>[
      if (base > 0)
        ((base / total * 1000).round().clamp(1, 1000), const Color(0xFF4F46E5)),
      if (allow > 0)
        (
          (allow / total * 1000).round().clamp(1, 1000),
          const Color(0xFF38BDF8),
        ),
      if (ot > 0)
        ((ot / total * 1000).round().clamp(1, 1000), const Color(0xFF34D399)),
    ];

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) => ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 8,
          color: const Color(0xFFF1F5F9),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: progress,
            child: Row(
              children: [
                for (var i = 0; i < segments.length; i++) ...[
                  Expanded(
                    flex: segments[i].$1,
                    child: Container(color: segments[i].$2),
                  ),
                  if (i < segments.length - 1) const SizedBox(width: 2),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PayslipHistoryCard extends StatelessWidget {
  const _PayslipHistoryCard({
    required this.slip,
    required this.style,
    required this.netText,
    required this.baseText,
    required this.deductionText,
    required this.onTap,
  });

  final PayrollSlip slip;
  final _PayslipStatusStyle style;
  final String netText;
  final String baseText;
  final String deductionText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RepaintBoundary(
        child: _TactilePressable(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ],
            ),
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
                        Icons.account_balance_wallet_outlined,
                        size: 19,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slip.periodName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          _AnimatedMoneyText(
                            text: netText,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _PayslipStatusPill(style: style),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: _AnimatedMoneyText(
                          text: baseText,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: _AnimatedMoneyText(
                          text: deductionText,
                          alignment: Alignment.centerRight,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.rose,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TactilePressable extends StatefulWidget {
  const _TactilePressable({
    required this.borderRadius,
    required this.onTap,
    required this.child,
  });

  final BorderRadius borderRadius;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_TactilePressable> createState() => _TactilePressableState();
}

class _TactilePressableState extends State<_TactilePressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.982 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        borderRadius: widget.borderRadius,
        child: InkWell(
          borderRadius: widget.borderRadius,
          onTap: widget.onTap,
          onHighlightChanged: (v) {
            if (_pressed != v) setState(() => _pressed = v);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

class _AnimatedMoneyText extends StatelessWidget {
  const _AnimatedMoneyText({
    required this.text,
    required this.style,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.12),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: Text(
        text,
        key: ValueKey(text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

class _PayslipLoadingSkeleton extends StatefulWidget {
  const _PayslipLoadingSkeleton({super.key});

  @override
  State<_PayslipLoadingSkeleton> createState() =>
      _PayslipLoadingSkeletonState();
}

class _PayslipLoadingSkeletonState extends State<_PayslipLoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final alpha = 0.45 + (_pulseController.value * 0.45);
        final cardColor = Color.lerp(
          const Color(0xFFE2E8F0),
          const Color(0xFFF1F5F9),
          _pulseController.value,
        )!;
        return Opacity(
          opacity: alpha,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 224,
                decoration: BoxDecoration(
                  color: const Color(0xFFD8DFEE),
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                height: 42,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < 2; i++) ...[
                Container(
                  height: 102,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  height: 13,
                                  width: 130,
                                  decoration: BoxDecoration(
                                    color: cardColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  height: 14,
                                  width: 100,
                                  decoration: BoxDecoration(
                                    color: cardColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        height: 26,
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _BreakdownSectionCard extends StatelessWidget {
  const _BreakdownSectionCard({
    required this.title,
    required this.totalText,
    required this.bgColor,
    required this.borderColor,
    required this.dividerColor,
    required this.headerColor,
    required this.rows,
  });

  final String title;
  final String totalText;
  final Color bgColor;
  final Color borderColor;
  final Color dividerColor;
  final Color headerColor;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: headerColor,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                totalText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: headerColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1)
              Divider(height: 1, thickness: 1, color: dividerColor),
          ],
        ],
      ),
    );
  }
}

class _SlipItemRow extends StatelessWidget {
  const _SlipItemRow({
    required this.name,
    required this.amountText,
    required this.amountColor,
  });

  final String name;
  final String amountText;
  final Color amountColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amountText,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: amountColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryDarkRow extends StatelessWidget {
  const _SummaryDarkRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: emphasize ? 14 : 12,
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w500,
              color: emphasize
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                fontSize: emphasize ? 18.5 : 12.5,
                fontWeight: emphasize ? FontWeight.w800 : FontWeight.w700,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
