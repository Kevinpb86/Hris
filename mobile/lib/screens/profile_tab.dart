import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/digital_id_card_screen.dart';
import 'package:hris_mobile/screens/employee_badge_utils.dart';
import 'package:hris_mobile/screens/holiday_calendar_sheet.dart';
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
  late final TextEditingController _phoneCtrl;
  List<AnnouncementItem> _announcements = [];
  List<HolidayItem> _holidays = [];
  List<UserSessionInfo> _sessions = [];
  NotificationFeed _notificationFeed =
      const NotificationFeed(items: [], unreadCount: 0);
  _ProfileSubTab _subTab = _ProfileSubTab.biodata;
  bool _hideSensitive = true;
  String? _feedback;
  bool _isError = false;
  bool _savingPhone = false;
  bool _uploadingAvatar = false;
  bool _managingSessions = false;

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

  Future<void> _loadInfo() async {
    try {
      final results = await Future.wait([
        widget.api.getAnnouncements().catchError((_) => <AnnouncementItem>[]),
        widget.api.getHolidays().catchError((_) => <HolidayItem>[]),
        widget.api.getSessions().catchError((_) => <UserSessionInfo>[]),
        widget.api.getNotifications().catchError(
              (_) => const NotificationFeed(items: [], unreadCount: 0),
            ),
      ]);
      if (!mounted) return;
      setState(() {
        _announcements = results[0] as List<AnnouncementItem>;
        _holidays = results[1] as List<HolidayItem>;
        _sessions = results[2] as List<UserSessionInfo>;
        _notificationFeed = results[3] as NotificationFeed;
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
      final updated = await widget.api.updateProfile(phone: trimmed);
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

  Future<String?> _pickAndUploadAvatarFile() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 960,
      imageQuality: 85,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return widget.api.uploadBytes(bytes, picked.name);
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      setState(() {
        _uploadingAvatar = true;
        _feedback = null;
        _isError = false;
      });
      final url = await _pickAndUploadAvatarFile();
      if (url == null) return;
      final updated = await widget.api.updateProfile(avatarUrl: url);
      if (!mounted) return;
      widget.onEmployeeUpdated(updated);
      setState(() => _feedback = 'Foto profil berhasil diperbarui.');
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _revokeSession(int sessionId) async {
    setState(() {
      _managingSessions = true;
      _feedback = null;
      _isError = false;
    });
    try {
      await widget.api.revokeSession(sessionId);
      final latest =
          await widget.api.getSessions().catchError((_) => <UserSessionInfo>[]);
      if (!mounted) return;
      setState(() {
        _sessions = latest;
        _feedback = 'Sesi perangkat berhasil dicabut.';
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) setState(() => _managingSessions = false);
    }
  }

  Future<void> _logoutAllOtherSessions() async {
    setState(() {
      _managingSessions = true;
      _feedback = null;
      _isError = false;
    });
    try {
      await widget.api.logoutAllOther();
      final latest =
          await widget.api.getSessions().catchError((_) => <UserSessionInfo>[]);
      if (!mounted) return;
      setState(() {
        _sessions = latest;
        _feedback = 'Seluruh perangkat lain berhasil dikeluarkan.';
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) setState(() => _managingSessions = false);
    }
  }

  Future<void> _markNotificationRead(int notificationId) async {
    try {
      await widget.api.markNotificationRead(notificationId);
      final feed = await widget.api.getNotifications().catchError(
            (_) => _notificationFeed,
          );
      if (!mounted) return;
      setState(() => _notificationFeed = feed);
    } catch (_) {}
  }

  Future<void> _markAllNotificationsRead() async {
    try {
      await widget.api.markAllNotificationsRead();
      final feed = await widget.api.getNotifications().catchError(
            (_) => const NotificationFeed(items: [], unreadCount: 0),
          );
      if (!mounted) return;
      setState(() => _notificationFeed = feed);
    } catch (_) {}
  }

  Future<void> _copyValue(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    setState(() {
      _isError = false;
      _feedback = '$label disalin ke clipboard.';
    });
  }

  String _formatTenure(String? joinRaw) {
    final joined = parseEmployeeDate(joinRaw);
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

  Future<void> _openDigitalIdScreen() async {
    await Navigator.of(context).push(
      DigitalIdCardScreen.route(
        api: widget.api,
        user: widget.user,
        employee: widget.employee,
      ),
    );
  }

  Future<void> _openEditProfileModal() async {
    final updatedProfile = await showModalBottomSheet<EmployeeProfile>(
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
      builder: (sheetCtx) => _EditProfileSheet(
        api: widget.api,
        user: widget.user,
        employee: widget.employee,
        onPickAndUploadAvatar: _pickAndUploadAvatarFile,
      ),
    );

    if (updatedProfile != null && mounted) {
      widget.onEmployeeUpdated(updatedProfile);
      _phoneCtrl.text = updatedProfile.phone ?? '';
      setState(() {
        _isError = false;
        _feedback = 'Profil karyawan berhasil diperbarui.';
      });
    }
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
    final statusInfo = resolveEmploymentStatus(emp?.employmentStatus);
    final joinFormatted = formatIndoDate(emp?.joinDate);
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
            initials: employeeInitials(fullName),
            avatarUrl: widget.api.resolveMediaUrl(emp?.avatarUrl),
            uploadingAvatar: _uploadingAvatar,
            onTapAvatar: _uploadingAvatar ? null : _pickAndUploadAvatar,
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
            onOpenDigitalId: _openDigitalIdScreen,
          ),

          const SizedBox(height: 16),

          // Segmented Sub-Tab Selector
          _ProfileTabBar(
            selected: _subTab,
            unreadInfoCount: _notificationFeed.unreadCount,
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              radius: 18,
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.manage_accounts_outlined,
                      size: 19,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Profil Mandiri',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Foto, nama, email, HP, bank & NPWP',
                          maxLines: 1,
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
                  FilledButton.icon(
                    onPressed: _openEditProfileModal,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text(
                      'Edit Profil',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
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
                      onTap: _openEditProfileModal,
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
                                color: AppColors.emeraldSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.manage_accounts_outlined,
                                size: 20,
                                color: AppColors.emerald,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ubah Email, Foto & Biodata',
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
                                    'Perbarui email login, foto profil & info pribadi',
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'SESI LOGIN AKTIF (${_sessions.isEmpty ? 1 : _sessions.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.inkMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      if (_sessions.any((s) => !s.isCurrent))
                        TextButton(
                          onPressed: _managingSessions
                              ? null
                              : _logoutAllOtherSessions,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.rose,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Keluar Perangkat Lain',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_sessions.isEmpty)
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
                    )
                  else
                    for (var i = 0; i < _sessions.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _sessions[i].isCurrent
                                ? const Color(0xFFA7F3D0)
                                : AppColors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _sessions[i].isCurrent
                                    ? AppColors.emerald
                                    : AppColors.inkSubtle,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _sessions[i].deviceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  Text(
                                    'IP ${_sessions[i].ipAddress}',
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
                            if (_sessions[i].isCurrent)
                              const Text(
                                'Saat Ini',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.emerald,
                                ),
                              )
                            else
                              IconButton(
                                tooltip: 'Cabut sesi perangkat',
                                onPressed: _managingSessions
                                    ? null
                                    : () => _revokeSession(_sessions[i].id),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                icon: const Icon(
                                  Icons.logout_rounded,
                                  size: 18,
                                  color: AppColors.rose,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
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
                    'Notifikasi HRIS',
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
                if (_notificationFeed.unreadCount > 0)
                  TextButton(
                    onPressed: _markAllNotificationsRead,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Tandai Dibaca (${_notificationFeed.unreadCount})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  )
                else
                  Text(
                    '${_notificationFeed.items.length} notif',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkMuted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (_notificationFeed.items.isEmpty)
              const ModernCard(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Belum ada notifikasi terbaru untuk Anda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkMuted,
                  ),
                ),
              )
            else
              ..._notificationFeed.items.take(8).map(
                (n) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: n.isRead ? Colors.white : const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: n.isRead
                          ? null
                          : () => _markNotificationRead(n.id),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: n.isRead
                                ? AppColors.border
                                : const Color(0xFFC7D2FE),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(top: 5),
                              decoration: BoxDecoration(
                                color: n.isRead
                                    ? AppColors.border
                                    : AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    n.title,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    n.body,
                                    style: const TextStyle(
                                      fontSize: 12,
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
                  ),
                ),
              ),
            const SizedBox(height: 14),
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
                                  formatIndoDate(a.publishedAt),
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
                  Row(
                    children: [
                      const Expanded(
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
                      const SizedBox(width: 8),
                      OpenCalendarLinkButton(
                        onTap: () => showHolidayCalendarSheet(
                          context,
                          _holidays,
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
                        date: parseEmployeeDate(_holidays[i].holidayDate),
                        fallbackDate: _holidays[i].holidayDate,
                        monthsId: kIndoShortMonths,
                        name: _holidays[i].name,
                        isNational: _holidays[i].isNational,
                        onTap: () => showHolidayCalendarSheet(
                          context,
                          _holidays,
                          initialDate: parseEmployeeDate(
                            _holidays[i].holidayDate,
                          ),
                        ),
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
    this.avatarUrl,
    this.uploadingAvatar = false,
    this.onTapAvatar,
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
  final String? avatarUrl;
  final bool uploadingAvatar;
  final VoidCallback? onTapAvatar;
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
            colors: kEmployeeHeroGradientColors,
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
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: onTapAvatar,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      EmployeeAvatarTile(
                        size: 56,
                        radius: 18,
                        initials: initials,
                        avatarUrl: avatarUrl,
                        fontSize: 19,
                        loading: uploadingAvatar,
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 20,
                          height: 20,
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
                          child: const Icon(
                            Icons.photo_camera_rounded,
                            size: 10,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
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
  const _ProfileTabBar({
    required this.selected,
    required this.onSelect,
    this.unreadInfoCount = 0,
  });

  final _ProfileSubTab selected;
  final ValueChanged<_ProfileSubTab> onSelect;
  final int unreadInfoCount;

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
                showDot: unreadInfoCount > 0,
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
    this.showDot = false,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool showDot;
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color:
                          selected ? AppColors.heroIndigo : AppColors.inkMuted,
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (showDot) ...[
                  const SizedBox(width: 4),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.rose,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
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
    this.onTap,
  });

  final DateTime? date;
  final String fallbackDate;
  final Map<int, String> monthsId;
  final String name;
  final bool isNational;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dayStr = date != null
        ? date!.day.toString().padLeft(2, '0')
        : fallbackDate.split('-').last;
    final monStr = date != null ? (monthsId[date!.month] ?? '') : '';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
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
        ),
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.api,
    required this.user,
    this.employee,
    required this.onPickAndUploadAvatar,
  });

  final HrisApiClient api;
  final UserProfile user;
  final EmployeeProfile? employee;
  final Future<String?> Function() onPickAndUploadAvatar;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _bankAccCtrl;
  late final TextEditingController _npwpCtrl;
  late final TextEditingController _bpjsKesCtrl;
  late final TextEditingController _bpjsTkCtrl;

  String? _pendingAvatarUrl;
  bool _uploadingPhoto = false;
  bool _submitting = false;
  String? _modalError;

  @override
  void initState() {
    super.initState();
    final emp = widget.employee;
    _nameCtrl = TextEditingController(text: emp?.fullName ?? '');
    _emailCtrl = TextEditingController(text: emp?.email ?? widget.user.email);
    _phoneCtrl = TextEditingController(text: emp?.phone ?? '');
    _bankNameCtrl = TextEditingController(text: emp?.bankName ?? '');
    _bankAccCtrl = TextEditingController(text: emp?.bankAccountNumber ?? '');
    _npwpCtrl = TextEditingController(text: emp?.npwp ?? '');
    _bpjsKesCtrl = TextEditingController(text: emp?.bpjsKesehatanNo ?? '');
    _bpjsTkCtrl = TextEditingController(
      text: emp?.bpjsKetenagakerjaanNo ?? '',
    );
    _pendingAvatarUrl = emp?.avatarUrl;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccCtrl.dispose();
    _npwpCtrl.dispose();
    _bpjsKesCtrl.dispose();
    _bpjsTkCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    setState(() {
      _uploadingPhoto = true;
      _modalError = null;
    });
    try {
      final uploaded = await widget.onPickAndUploadAvatar();
      if (!mounted) return;
      if (uploaded != null) {
        setState(() => _pendingAvatarUrl = uploaded);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() => _modalError = err.toString());
    } finally {
      if (mounted) {
        setState(() => _uploadingPhoto = false);
      }
    }
  }

  Future<void> _submit() async {
    final fullName = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (fullName.length < 2) {
      setState(() => _modalError = 'Nama lengkap minimal 2 karakter.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _modalError = 'Format email tidak valid.');
      return;
    }
    if (phone.isNotEmpty && phone.length < 6) {
      setState(() => _modalError = 'Nomor HP minimal 6 karakter.');
      return;
    }

    setState(() {
      _submitting = true;
      _modalError = null;
    });
    try {
      final saved = await widget.api.updateProfile(
        fullName: fullName,
        email: email,
        phone: phone,
        avatarUrl: _pendingAvatarUrl,
        bankName: _bankNameCtrl.text.trim(),
        bankAccountNumber: _bankAccCtrl.text.trim(),
        npwp: _npwpCtrl.text.trim(),
        bpjsKesehatanNo: _bpjsKesCtrl.text.trim(),
        bpjsKetenagakerjaanNo: _bpjsTkCtrl.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _modalError = err.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewUrl = widget.api.resolveMediaUrl(_pendingAvatarUrl);
    final previewName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (widget.employee?.fullName ?? widget.user.email);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 22,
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
                      Icons.manage_accounts_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Profil Karyawan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Ubah foto, nama, email login, HP & rekening',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
              if (_modalError != null)
                FeedbackBanner(
                  message: _modalError!,
                  isError: true,
                  onDismiss: () => setState(() => _modalError = null),
                ),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    EmployeeAvatarTile(
                      size: 52,
                      radius: 15,
                      initials: employeeInitials(previewName),
                      avatarUrl: previewUrl,
                      fontSize: 17,
                      loading: _uploadingPhoto,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Foto Profil',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _uploadingPhoto ? null : _pickPhoto,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 14,
                                ),
                                label: Text(
                                  _uploadingPhoto
                                      ? 'Mengunggah...'
                                      : 'Pilih Foto',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              ),
                              if (_pendingAvatarUrl != null &&
                                  _pendingAvatarUrl!.isNotEmpty)
                                TextButton(
                                  onPressed: _uploadingPhoto
                                      ? null
                                      : () => setState(
                                          () => _pendingAvatarUrl = '',
                                        ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.rose,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Hapus',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Login & Perusahaan',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor HP / WhatsApp',
                  hintText: '0812xxxxxxxx',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bankNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Bank',
                        hintText: 'BCA / Mandiri',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _bankAccCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'No. Rekening',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _npwpCtrl,
                decoration: const InputDecoration(
                  labelText: 'NPWP',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bpjsKesCtrl,
                decoration: const InputDecoration(
                  labelText: 'No. BPJS Kesehatan',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bpjsTkCtrl,
                decoration: const InputDecoration(
                  labelText: 'No. BPJS Ketenagakerjaan',
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientActionButton(
                      label: 'Simpan Profil',
                      icon: Icons.check_rounded,
                      loading: _submitting,
                      height: 46,
                      onPressed: _submit,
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
