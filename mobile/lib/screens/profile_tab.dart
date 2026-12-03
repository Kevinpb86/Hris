import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

enum _ProfileSubTab { biodata, keamanan, info }

class ProfileTab extends StatefulWidget {
  const ProfileTab({
    super.key,
    required this.api,
    required this.user,
    this.employee,
    required this.onEmployeeUpdated,
  });

  final HrisApiClient api;
  final UserProfile user;
  final EmployeeProfile? employee;
  final void Function(EmployeeProfile updated) onEmployeeUpdated;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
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

  late final TextEditingController _phoneCtrl;
  List<AnnouncementItem> _announcements = [];
  List<HolidayItem> _holidays = [];
  _ProfileSubTab _subTab = _ProfileSubTab.biodata;
  bool _hideSensitive = true;
  String? _feedback;
  bool _isError = false;
  bool _savingPhone = false;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.employee?.phone ?? '');
    _loadInfo();
  }

  @override
  void didUpdateWidget(covariant ProfileTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newPhone = widget.employee?.phone ?? '';
    if (oldWidget.employee?.phone != widget.employee?.phone &&
        _phoneCtrl.text.trim() != newPhone.trim()) {
      _phoneCtrl.text = newPhone;
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'HR';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Future<void> _loadInfo() async {
    try {
      final results = await Future.wait([
        widget.api.getAnnouncements().catchError((_) => <AnnouncementItem>[]),
        widget.api.getHolidays().catchError((_) => <HolidayItem>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _announcements = results[0] as List<AnnouncementItem>;
        _holidays = results[1] as List<HolidayItem>;
      });
    } catch (_) {}
  }

  Future<void> _savePhone() async {
    final trimmed = _phoneCtrl.text.trim();
    if (trimmed.length < 8) {
      setState(() {
        _isError = true;
        _feedback = 'Nomor HP minimal 8 digit.';
      });
      return;
    }
    setState(() {
      _savingPhone = true;
      _feedback = null;
      _isError = false;
    });
    try {
      final updated = await widget.api.updateProfile(trimmed);
      if (!mounted) return;
      widget.onEmployeeUpdated(updated);
      setState(() => _feedback = 'Nomor HP berhasil diperbarui.');
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) setState(() => _savingPhone = false);
    }
  }

  Future<void> _copyValue(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    setState(() {
      _isError = false;
      _feedback = '$label disalin ke clipboard.';
    });
  }

  DateTime? _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return null;
    return raw.contains('T') ? parsed.toLocal() : parsed;
  }

  String _formatDateId(String? raw) {
    final dt = _parseDate(raw);
    if (dt == null) return (raw != null && raw.trim().isNotEmpty) ? raw : '-';
    final mon = _monthsId[dt.month] ?? dt.month.toString();
    return '${dt.day.toString().padLeft(2, '0')} $mon ${dt.year}';
  }

  String _formatTenure(String? joinRaw) {
    final joined = _parseDate(joinRaw);
    if (joined == null) return '';
    final now = DateTime.now();
    var months = (now.year - joined.year) * 12 + (now.month - joined.month);
    if (now.day < joined.day) months -= 1;
    if (months < 0) months = 0;
    final years = months ~/ 12;
    final remMonths = months % 12;
    if (years > 0 && remMonths > 0) return '$years Thn $remMonths Bln';
    if (years > 0) return '$years Thn';
    if (remMonths > 0) return '$remMonths Bln';
    return '< 1 Bln';
  }

  ({String badge, String detail, bool isActive}) _employmentStatusInfo(
    String? raw,
  ) {
    switch ((raw ?? 'active').toLowerCase()) {
      case 'permanent':
        return (
          badge: 'Aktif',
          detail: 'Aktif · Karyawan Tetap',
          isActive: true,
        );
      case 'contract':
        return (
          badge: 'Aktif',
          detail: 'Aktif · Karyawan Kontrak',
          isActive: true,
        );
      case 'probation':
        return (
          badge: 'Probation',
          detail: 'Aktif · Masa Percobaan',
          isActive: true,
        );
      case 'resigned':
        return (
          badge: 'Nonaktif',
          detail: 'Nonaktif · Resigned',
          isActive: false,
        );
      default:
        return (
          badge: 'Aktif',
          detail: 'Aktif · Karyawan Terdaftar',
          isActive: true,
        );
    }
  }

  String _maskBank(String? bankName, String? accNumber, bool masked) {
    final bank = bankName?.trim() ?? '';
    final acc = accNumber?.trim() ?? '';
    if (bank.isEmpty && acc.isEmpty) return '-';
    if (acc.isEmpty) return bank;
    final shownAcc = masked
        ? '••••${acc.length > 4 ? acc.substring(acc.length - 4) : acc}'
        : acc;
    return bank.isNotEmpty ? '$bank · $shownAcc' : shownAcc;
  }

  String _maskCode(String? raw, bool masked, {int visiblePrefix = 4}) {
    final val = raw?.trim() ?? '';
    if (val.isEmpty) return '-';
    if (!masked) return val;
    if (val.length <= visiblePrefix) return '•' * val.length;
    return '${val.substring(0, visiblePrefix)}${'•' * (val.length - visiblePrefix).clamp(4, 8)}';
  }

  String _categoryLabel(String raw) {
    switch (raw.toLowerCase()) {
      case 'policy':
        return 'Kebijakan';
      case 'payroll':
        return 'Payroll';
      case 'holiday':
        return 'Hari Libur';
      default:
        return 'Umum';
    }
  }

  Future<void> _openDigitalIdSheet() async {
    final emp = widget.employee;
    final fullName = emp?.fullName ?? widget.user.email;
    final statusInfo = _employmentStatusInfo(emp?.employmentStatus);
    final joinFormatted = _formatDateId(emp?.joinDate);

    await showModalBottomSheet<void>(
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
      builder: (sheetCtx) => SafeArea(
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
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kartu ID Digital Karyawan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'PT Nusantara Digital Teknologi',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusInfo.isActive
                            ? AppColors.emeraldSoft
                            : AppColors.roseSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: statusInfo.isActive
                              ? const Color(0xFFA7F3D0)
                              : const Color(0xFFFECDD3),
                        ),
                      ),
                      child: Text(
                        statusInfo.badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusInfo.isActive
                              ? const Color(0xFF047857)
                              : AppColors.rose,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                RepaintBoundary(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        begin: Alignment(-0.8, -1.0),
                        end: Alignment(0.9, 1.0),
                        colors: _heroGradientColors,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x281E1B4B),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF818CF8), AppColors.sky],
                                ),
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.4),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initials(fullName),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fullName,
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
                                    emp?.positionTitle ?? widget.user.role,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.80,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                              ),
                              child: const Icon(
                                Icons.qr_code_2_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.only(top: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _IdMetaCol(
                                  label: 'NIK',
                                  value: emp?.employeeCode ?? '-',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _IdMetaCol(
                                  label: 'Divisi',
                                  value: emp?.departmentName ?? '-',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _IdMetaCol(
                                  label: 'Bergabung',
                                  value: joinFormatted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),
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
                  child: const Text('Tutup Kartu ID'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openPasswordModal() async {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool submitting = false;
    String? modalError;

    final updated = await showModalBottomSheet<bool>(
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
        builder: (sheetCtx, setModalState) {
          final lenOk = newPassCtrl.text.length >= 8;
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(sheetCtx).viewInsets.bottom + 22,
              ),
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
                            Icons.lock_outline_rounded,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ganti Password Akun',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                'Pastikan password baru minimal 8 karakter',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (modalError != null)
                      FeedbackBanner(
                        message: modalError!,
                        isError: true,
                        onDismiss: () => setModalState(() => modalError = null),
                      ),
                    TextField(
                      controller: oldPassCtrl,
                      obscureText: obscureOld,
                      decoration: InputDecoration(
                        labelText: 'Password Saat Ini',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setModalState(() => obscureOld = !obscureOld),
                          icon: Icon(
                            obscureOld
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newPassCtrl,
                      obscureText: obscureNew,
                      onChanged: (_) => setModalState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Password Baru (min. 8 karakter)',
                        prefixIcon: const Icon(Icons.key_outlined),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setModalState(() => obscureNew = !obscureNew),
                          icon: Icon(
                            obscureNew
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      lenOk
                          ? '✓ Memenuhi panjang minimal 8 karakter'
                          : 'Minimal 8 karakter huruf & angka',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: lenOk ? FontWeight.w600 : FontWeight.w500,
                        color: lenOk ? AppColors.emerald : AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: submitting
                                ? null
                                : () => Navigator.of(sheetCtx).pop(false),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFF1F5F9),
                              foregroundColor: const Color(0xFF334155),
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: GradientActionButton(
                            label: 'Simpan Password',
                            icon: Icons.lock_reset_rounded,
                            loading: submitting,
                            height: 48,
                            onPressed: () async {
                              if (oldPassCtrl.text.isEmpty) {
                                setModalState(
                                  () => modalError =
                                      'Masukkan password saat ini.',
                                );
                                return;
                              }
                              if (newPassCtrl.text.length < 8) {
                                setModalState(
                                  () => modalError =
                                      'Password baru minimal 8 karakter.',
                                );
                                return;
                              }
                              setModalState(() {
                                submitting = true;
                                modalError = null;
                              });
                              try {
                                await widget.api.changePassword(
                                  oldPassCtrl.text,
                                  newPassCtrl.text,
                                );
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop(true);
                                }
                              } catch (err) {
                                setModalState(() {
                                  modalError = err.toString();
                                  submitting = false;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    oldPassCtrl.dispose();
    newPassCtrl.dispose();

    if (updated == true && mounted) {
      setState(() {
        _isError = false;
        _feedback = 'Password berhasil diperbarui.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final emp = widget.employee;
    final fullName = emp?.fullName ?? widget.user.email;
    final statusInfo = _employmentStatusInfo(emp?.employmentStatus);
    final joinFormatted = _formatDateId(emp?.joinDate);
    final tenure = _formatTenure(emp?.joinDate);

    return RefreshIndicator(
      onRefresh: _loadInfo,
      child: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: _feedback != null
                ? FeedbackBanner(
                    message: _feedback!,
                    isError: _isError,
                    onDismiss: () => setState(() => _feedback = null),
                  )
                : const SizedBox.shrink(),
          ),

          // Executive Employee ID Hero Card
          _ProfileHeroCard(
            initials: _initials(fullName),
            fullName: fullName,
            positionTitle: emp?.positionTitle ?? widget.user.role,
            departmentName: emp?.departmentName ?? '-',
            employeeCode: emp?.employeeCode ?? '-',
            tenureLabel: tenure.isNotEmpty
                ? '$tenure ($joinFormatted)'
                : statusInfo.detail,
            managerName:
                (emp?.managerName != null && emp!.managerName!.isNotEmpty)
                ? emp.managerName!
                : '-',
            managerSub: emp?.departmentName ?? widget.user.role,
            email: emp?.email ?? widget.user.email,
            statusBadge: statusInfo.badge,
            isActive: statusInfo.isActive,
            onOpenDigitalId: _openDigitalIdSheet,
          ),

          const SizedBox(height: 16),

          // Segmented Sub-Tab Selector
          _ProfileTabBar(
            selected: _subTab,
            onSelect: (next) => setState(() => _subTab = next),
          ),

          const SizedBox(height: 14),

          // Animated Sub-Tab Body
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
              child: _buildSubTabBody(
                emp: emp,
                statusDetail: statusInfo.detail,
                joinFormatted: joinFormatted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubTabBody({
    required EmployeeProfile? emp,
    required String statusDetail,
    required String joinFormatted,
  }) {
    switch (_subTab) {
      case _ProfileSubTab.biodata:
        final bankRaw = _maskBank(
          emp?.bankName,
          emp?.bankAccountNumber,
          false,
        );
        final bankShown = _maskBank(
          emp?.bankName,
          emp?.bankAccountNumber,
          _hideSensitive,
        );
        final npwpRaw = emp?.npwp?.trim() ?? '';
        final npwpShown = _maskCode(emp?.npwp, _hideSensitive, visiblePrefix: 6);
        final bpjsKesRaw = emp?.bpjsKesehatanNo?.trim() ?? '';
        final bpjsKesShown = _maskCode(emp?.bpjsKesehatanNo, _hideSensitive);
        final bpjsTkRaw = emp?.bpjsKetenagakerjaanNo?.trim() ?? '';
        final bpjsTkShown = _maskCode(emp?.bpjsKetenagakerjaanNo, _hideSensitive);
        final phoneText = (emp?.phone != null && emp!.phone!.trim().isNotEmpty)
            ? emp.phone!.trim()
            : '-';

        return Column(
          key: const ValueKey('profile-tab-biodata'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ModernCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'DATA KEPEGAWAIAN',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.inkMuted,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          statusDetail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _ProfileInfoRow(
                    icon: Icons.alternate_email_rounded,
                    label: 'Email Perusahaan',
                    value: emp?.email ?? widget.user.email,
                  ),
                  _ProfileInfoRow(
                    icon: Icons.apartment_rounded,
                    label: 'Departemen',
                    value: emp?.departmentName ?? '-',
                  ),
                  _ProfileInfoRow(
                    icon: Icons.work_outline_rounded,
                    label: 'Jabatan',
                    value: emp?.positionTitle ?? '-',
                  ),
                  _ProfileInfoRow(
                    icon: Icons.calendar_today_outlined,
                    label: 'Tanggal Bergabung',
                    value: joinFormatted,
                  ),
                  _ProfileInfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Nomor HP Aktif',
                    value: phoneText,
                    showDivider: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ModernCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'PAYROLL, PAJAK & BPJS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.inkMuted,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () =>
                              setState(() => _hideSensitive = !_hideSensitive),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _hideSensitive
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 14,
                                  color: AppColors.ink,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _hideSensitive ? 'Tampilkan' : 'Samarkan',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _ProfileInfoRow(
                    icon: Icons.account_balance_outlined,
                    label: 'Rekening Payroll',
                    value: bankShown,
                    animateValue: true,
                    onCopy: (!_hideSensitive && bankRaw != '-')
                        ? () => _copyValue('Rekening Payroll', bankRaw)
                        : null,
                  ),
                  _ProfileInfoRow(
                    icon: Icons.credit_card_outlined,
                    label: 'NPWP',
                    value: npwpShown,
                    animateValue: true,
                    onCopy: (!_hideSensitive && npwpRaw.isNotEmpty)
                        ? () => _copyValue('NPWP', npwpRaw)
                        : null,
                  ),
                  _ProfileInfoRow(
                    icon: Icons.local_hospital_outlined,
                    label: 'BPJS Kesehatan',
                    value: bpjsKesShown,
                    animateValue: true,
                    onCopy: (!_hideSensitive && bpjsKesRaw.isNotEmpty)
                        ? () => _copyValue('BPJS Kesehatan', bpjsKesRaw)
                        : null,
                  ),
                  _ProfileInfoRow(
                    icon: Icons.health_and_safety_outlined,
                    label: 'BPJS TK',
                    value: bpjsTkShown,
                    animateValue: true,
                    showDivider: false,
                    onCopy: (!_hideSensitive && bpjsTkRaw.isNotEmpty)
                        ? () => _copyValue('BPJS TK', bpjsTkRaw)
                        : null,
                  ),
                ],
              ),
            ),
          ],
        );

      case _ProfileSubTab.keamanan:
        final hasPhone =
            emp?.phone != null && emp!.phone!.trim().isNotEmpty;
        return Column(
          key: const ValueKey('profile-tab-keamanan'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ModernCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kontak Aktif (WhatsApp)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: AppColors.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Digunakan untuk notifikasi darurat & approval HR',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: hasPhone ? 'Terverifikasi' : 'Belum Diisi',
                        bgColor: hasPhone
                            ? AppColors.emeraldSoft
                            : AppColors.amberSoft,
                        fgColor: hasPhone
                            ? const Color(0xFF047857)
                            : AppColors.amber,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      hintText: '0812xxxxxxxx',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GradientActionButton(
                    label: 'Simpan Nomor HP',
                    icon: Icons.check_rounded,
                    loading: _savingPhone,
                    height: 46,
                    onPressed: _savePhone,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ModernCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'KEAMANAN AKUN',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.inkMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Material(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _openPasswordModal,
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.shield_outlined,
                                size: 20,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ganti Password Akun',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Minimal 8 karakter untuk menjaga keamanan akun',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.inkSubtle,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Sesi Login Aktif',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                'HRIS Mobile · ${widget.user.email}',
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
                        const SizedBox(width: 8),
                        const Text(
                          'Aman',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.emerald,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case _ProfileSubTab.info:
        return Column(
          key: const ValueKey('profile-tab-info'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pengumuman Perusahaan',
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
                Text(
                  '${_announcements.length} info',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_announcements.isEmpty)
              const ModernCard(
                padding: EdgeInsets.all(18),
                child: Text(
                  'Belum ada pengumuman perusahaan saat ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkMuted,
                  ),
                ),
              )
            else
              ..._announcements.map(
                (a) => ModernCard(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 10),
                  radius: 18,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: a.isPinned
                              ? AppColors.primarySoft
                              : AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          a.isPinned
                              ? Icons.campaign_rounded
                              : Icons.article_outlined,
                          size: 18,
                          color: a.isPinned
                              ? AppColors.primary
                              : AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: a.isPinned
                                        ? AppColors.primarySoft
                                        : AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    _categoryLabel(a.category),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: a.isPinned
                                          ? AppColors.primaryDark
                                          : AppColors.inkMuted,
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatDateId(a.publishedAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.inkSubtle,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              a.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              a.content,
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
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
            const SizedBox(height: 14),
            ModernCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Kalender Hari Libur',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Nasional',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_holidays.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Belum ada jadwal hari libur terdaftar.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < _holidays.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 16, color: AppColors.border),
                      _HolidayRow(
                        date: _parseDate(_holidays[i].holidayDate),
                        fallbackDate: _holidays[i].holidayDate,
                        monthsId: _monthsId,
                        name: _holidays[i].name,
                        isNational: _holidays[i].isNational,
                      ),
                    ],
                ],
              ),
            ),
          ],
        );
    }
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.initials,
    required this.fullName,
    required this.positionTitle,
    required this.departmentName,
    required this.employeeCode,
    required this.tenureLabel,
    required this.managerName,
    required this.managerSub,
    required this.email,
    required this.statusBadge,
    required this.isActive,
    required this.onOpenDigitalId,
  });

  final String initials;
  final String fullName;
  final String positionTitle;
  final String departmentName;
  final String employeeCode;
  final String tenureLabel;
  final String managerName;
  final String managerSub;
  final String email;
  final String statusBadge;
  final bool isActive;
  final VoidCallback onOpenDigitalId;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment(-0.8, -1.0),
            end: Alignment(0.9, 1.0),
            colors: _ProfileTabState._heroGradientColors,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF818CF8), AppColors.sky],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: isActive
                              ? const Color(0xFF34D399)
                              : const Color(0xFFFDA4AF),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF1E1B4B),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        positionTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        departmentName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFC7D2FE),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0x3810B981)
                        : const Color(0x38F43F5E),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isActive
                          ? const Color(0x6B6EE7B7)
                          : const Color(0x6BFDA4AF),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isActive
                              ? const Color(0xFF34D399)
                              : const Color(0xFFFB7185),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        statusBadge,
                        style: TextStyle(
                          color: isActive
                              ? const Color(0xFFD1FAE5)
                              : const Color(0xFFFFE4E6),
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
            Row(
              children: [
                Expanded(
                  child: _HeroMetaBox(
                    icon: Icons.badge_outlined,
                    label: 'ID & Masa Kerja',
                    value: employeeCode,
                    subValue: tenureLabel,
                    subColor: const Color(0xFF6EE7B7),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HeroMetaBox(
                    icon: Icons.supervisor_account_outlined,
                    label: 'Atasan Langsung',
                    value: managerName,
                    subValue: managerSub,
                    subColor: const Color(0xFFBAE6FD),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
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
                    Icons.mail_outline_rounded,
                    size: 14,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.white.withValues(alpha: 0.80),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 165),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        onTap: onOpenDigitalId,
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Kartu ID Digital',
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
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetaBox extends StatelessWidget {
  const _HeroMetaBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.subValue,
    required this.subColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subValue;
  final Color subColor;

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
              Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.78)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.78),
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
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            subValue,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: subColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileTabBar extends StatelessWidget {
  const _ProfileTabBar({required this.selected, required this.onSelect});

  final _ProfileSubTab selected;
  final ValueChanged<_ProfileSubTab> onSelect;

  Alignment get _indicatorAlignment {
    switch (selected) {
      case _ProfileSubTab.biodata:
        return Alignment.centerLeft;
      case _ProfileSubTab.keamanan:
        return Alignment.center;
      case _ProfileSubTab.info:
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
              _SegmentTab(
                label: 'Biodata',
                selected: selected == _ProfileSubTab.biodata,
                onTap: () => onSelect(_ProfileSubTab.biodata),
              ),
              _SegmentTab(
                label: 'Keamanan',
                selected: selected == _ProfileSubTab.keamanan,
                onTap: () => onSelect(_ProfileSubTab.keamanan),
              ),
              _SegmentTab(
                label: 'Info HR',
                selected: selected == _ProfileSubTab.info,
                onTap: () => onSelect(_ProfileSubTab.info),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  const _SegmentTab({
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
                fontSize: 12,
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

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.showDivider = true,
    this.animateValue = false,
    this.onCopy,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool showDivider;
  final bool animateValue;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final valueWidget = Text(
      value,
      key: animateValue ? ValueKey(value) : null,
      textAlign: TextAlign.right,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 4,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: animateValue
                          ? AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.centerRight,
                                children: [...previous, ?current],
                              ),
                              child: valueWidget,
                            )
                          : valueWidget,
                    ),
                    if (onCopy != null) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: onCopy,
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: AppColors.border),
      ],
    );
  }
}

class _HolidayRow extends StatelessWidget {
  const _HolidayRow({
    required this.date,
    required this.fallbackDate,
    required this.monthsId,
    required this.name,
    required this.isNational,
  });

  final DateTime? date;
  final String fallbackDate;
  final Map<int, String> monthsId;
  final String name;
  final bool isNational;

  @override
  Widget build(BuildContext context) {
    final dayStr = date != null
        ? date!.day.toString().padLeft(2, '0')
        : fallbackDate.split('-').last;
    final monStr = date != null ? (monthsId[date!.month] ?? '') : '';

    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                dayStr,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                  height: 1.05,
                ),
              ),
              if (monStr.isNotEmpty)
                Text(
                  monStr,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    height: 1.05,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        StatusPill(
          label: isNational ? 'Nasional' : 'Cuti Bersama',
          bgColor: AppColors.surfaceMuted,
          fgColor: AppColors.inkMuted,
        ),
      ],
    );
  }
}

class _IdMetaCol extends StatelessWidget {
  const _IdMetaCol({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.68),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
