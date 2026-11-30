import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

class PayslipTab extends StatefulWidget {
  const PayslipTab({super.key, required this.api});

  final HrisApiClient api;

  @override
  State<PayslipTab> createState() => _PayslipTabState();
}

class _PayslipTabState extends State<PayslipTab> {
  bool _loading = true;
  bool _hideNominal = false;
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

  void _openDetail(PayrollSlip slip) {
    final style = AppStatusStyle.resolve(slip.status);
    final earnings = slip.items
        .where((i) => i.componentType != 'deduction')
        .toList();
    final deductions = slip.items
        .where((i) => i.componentType == 'deduction')
        .toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                            style: const TextStyle(
                              fontSize: 17.5,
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
                    StatusPill(
                      label: style.label,
                      bgColor: style.bgColor,
                      fgColor: style.fgColor,
                      icon: style.icon,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Earnings Breakdown Box
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PENDAPATAN',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.emerald,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (earnings.isEmpty) ...[
                        _SlipItemRow(
                          name: 'Gaji Pokok',
                          amountText: _idr(slip.baseSalary),
                          amountColor: AppColors.ink,
                        ),
                        if (slip.totalAllowances > 0)
                          _SlipItemRow(
                            name: 'Total Tunjangan',
                            amountText: '+${_idr(slip.totalAllowances)}',
                            amountColor: AppColors.emerald,
                          ),
                        if (slip.overtimePay > 0)
                          _SlipItemRow(
                            name: 'Upah Lembur',
                            amountText: '+${_idr(slip.overtimePay)}',
                            amountColor: AppColors.emerald,
                          ),
                      ] else
                        ...earnings.map(
                          (item) => _SlipItemRow(
                            name: item.componentName,
                            amountText: '+${_idr(item.amount)}',
                            amountColor: AppColors.emerald,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Deductions Breakdown Box
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.roseSoft.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFFECDD3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'POTONGAN & PAJAK',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.rose,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (deductions.isEmpty) ...[
                        _SlipItemRow(
                          name: 'BPJS Kesehatan & TK',
                          amountText: '-${_idr(slip.bpjsDeduction)}',
                          amountColor: AppColors.rose,
                        ),
                        _SlipItemRow(
                          name: 'PPh 21',
                          amountText: '-${_idr(slip.taxPPh21)}',
                          amountColor: AppColors.rose,
                        ),
                      ] else
                        ...deductions.map(
                          (item) => _SlipItemRow(
                            name: item.componentName,
                            amountText: '-${_idr(item.amount)}',
                            amountColor: AppColors.rose,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Final Take Home Pay Highlight Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.heroNavy, AppColors.heroIndigo],
                    ),
                    borderRadius: BorderRadius.circular(18),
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latest = _slips.isNotEmpty ? _slips.first : null;
    final latestStyle = latest != null
        ? AppStatusStyle.resolve(latest.status)
        : null;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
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
              ),
              icon: Icon(
                _hideNominal
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (_error != null)
            FeedbackBanner(
              message: _error!,
              isError: true,
              onDismiss: () => setState(() => _error = null),
            )
          else if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_slips.isEmpty)
            const ModernCard(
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
          else ...[
            if (latest != null && latestStyle != null) ...[
              // Featured Latest Payslip Card
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(26),
                child: InkWell(
                  borderRadius: BorderRadius.circular(26),
                  onTap: () => _openDetail(latest),
                  child: Container(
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Periode Terbaru · ${latest.periodName}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.84),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusPill(
                              label: latestStyle.label,
                              bgColor: Colors.white.withValues(alpha: 0.18),
                              fgColor: Colors.white,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Take Home Pay',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _displayMoney(latest.netSalary),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _HeroSlipStat(
                                label: 'Pendapatan Kotor',
                                value: _displayMoney(latest.grossSalary),
                                valueColor: const Color(0xFF6EE7B7),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _HeroSlipStat(
                                label: 'Total Potongan',
                                value: _hideNominal
                                    ? 'Rp ••••••••'
                                    : '-${_idr(latest.totalDeductions)}',
                                valueColor: const Color(0xFFFDA4AF),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              'Lihat Rincian Komponen',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
            ],

            SectionHeader(
              title: 'Riwayat Periode',
              trailing: StatusPill(
                label: '${_slips.length} periode',
                bgColor: Colors.white,
                fgColor: AppColors.inkMuted,
              ),
            ),
            const SizedBox(height: 12),

            ..._slips.map((slip) {
              final style = AppStatusStyle.resolve(slip.status);
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => _openDetail(slip),
                  child: ModernCard(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 10),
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
                                Icons.payments_outlined,
                                size: 20,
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
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _displayMoney(slip.netSalary),
                                    style: const TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StatusPill(
                              label: style.label,
                              bgColor: style.bgColor,
                              fgColor: style.fgColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'Pokok: ${_displayMoney(slip.baseSalary)}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.inkMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _hideNominal
                                    ? 'Potongan: Rp •••••'
                                    : 'Potongan: -${_idr(slip.totalDeductions)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.rose,
                                  fontWeight: FontWeight.w700,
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
            }),
          ],
        ],
      ),
    );
  }
}

class _HeroSlipStat extends StatelessWidget {
  const _HeroSlipStat({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: Colors.white.withValues(alpha: 0.76),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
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
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ),
          Text(
            amountText,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: amountColor,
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
                fontSize: emphasize ? 19 : 13,
                fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
