import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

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
  final _oldPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  List<AnnouncementItem> _announcements = [];
  List<HolidayItem> _holidays = [];
  String? _feedback;
  bool _isError = false;
  bool _saving = false;
  bool _showPasswordEditor = false;
  bool _obscureOld = true;
  bool _obscureNew = true;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.employee?.phone ?? '');
    _loadInfo();
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _oldPassCtrl.dispose();
    _newPassCtrl.dispose();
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
    setState(() {
      _saving = true;
      _feedback = null;
      _isError = false;
    });
    try {
      final updated = await widget.api.updateProfile(_phoneCtrl.text.trim());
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
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    if (_newPassCtrl.text.length < 8) {
      setState(() {
        _isError = true;
        _feedback = 'Password baru minimal 8 karakter.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _feedback = null;
      _isError = false;
    });
    try {
      await widget.api.changePassword(_oldPassCtrl.text, _newPassCtrl.text);
      if (!mounted) return;
      _oldPassCtrl.clear();
      _newPassCtrl.clear();
      setState(() {
        _showPasswordEditor = false;
        _feedback = 'Password berhasil diperbarui.';
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = err.toString();
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw.split('T').first;
    return DateFormat('dd MMM yyyy').format(parsed.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final emp = widget.employee;
    final fullName = emp?.fullName ?? widget.user.email;
    final statusStyle = AppStatusStyle.resolve(
      emp?.employmentStatus ?? 'active',
    );

    return RefreshIndicator(
      onRefresh: _loadInfo,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (_feedback != null)
            FeedbackBanner(
              message: _feedback!,
              isError: _isError,
              onDismiss: () => setState(() => _feedback = null),
            ),

          // Executive Employee ID Hero Card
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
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
                        _initials(fullName),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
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
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            emp != null
                                ? '${emp.positionTitle} · ${emp.departmentName}'
                                : widget.user.role,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.82),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _HeroProfilePill(
                      icon: Icons.badge_outlined,
                      label: emp?.employeeCode ?? '-',
                    ),
                    _HeroProfilePill(
                      icon: Icons.verified_rounded,
                      label: statusStyle.label,
                      tint: const Color(0xFF10B981).withValues(alpha: 0.25),
                    ),
                    if (emp?.managerName != null &&
                        emp!.managerName!.isNotEmpty)
                      _HeroProfilePill(
                        icon: Icons.supervisor_account_outlined,
                        label: 'Atasan: ${emp.managerName}',
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          const SectionHeader(
            title: 'Biodata & Kepegawaian',
            subtitle: 'Data administrasi, BPJS & rekening payroll terdaftar',
          ),
          const SizedBox(height: 10),

          ModernCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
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
                  icon: Icons.account_balance_outlined,
                  label: 'Rekening Payroll',
                  value: emp?.bankName != null
                      ? '${emp!.bankName} · ${emp.bankAccountNumber ?? ''}'
                      : '-',
                ),
                _ProfileInfoRow(
                  icon: Icons.credit_card_outlined,
                  label: 'NPWP',
                  value: emp?.npwp ?? '-',
                ),
                _ProfileInfoRow(
                  icon: Icons.local_hospital_outlined,
                  label: 'BPJS Kesehatan',
                  value: emp?.bpjsKesehatanNo ?? '-',
                ),
                _ProfileInfoRow(
                  icon: Icons.health_and_safety_outlined,
                  label: 'BPJS TK',
                  value: emp?.bpjsKetenagakerjaanNo ?? '-',
                  showDivider: false,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          const SectionHeader(
            title: 'Kontak & Keamanan',
            subtitle: 'Kelola nomor telepon aktif dan kata sandi akun',
          ),
          const SizedBox(height: 10),

          ModernCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Nomor HP / WhatsApp',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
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
                  loading: _saving,
                  height: 46,
                  onPressed: _savePhone,
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          ModernCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(
                    () => _showPasswordEditor = !_showPasswordEditor,
                  ),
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
                          Icons.shield_outlined,
                          size: 19,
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
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              'Minimal 8 karakter untuk menjaga keamanan akun',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        _showPasswordEditor
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppColors.inkMuted,
                      ),
                    ],
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _showPasswordEditor
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 14),
                            TextField(
                              controller: _oldPassCtrl,
                              obscureText: _obscureOld,
                              decoration: InputDecoration(
                                labelText: 'Password Saat Ini',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _obscureOld = !_obscureOld,
                                  ),
                                  icon: Icon(
                                    _obscureOld
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 19,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _newPassCtrl,
                              obscureText: _obscureNew,
                              decoration: InputDecoration(
                                labelText: 'Password Baru (min. 8 karakter)',
                                prefixIcon: const Icon(Icons.key_outlined),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _obscureNew = !_obscureNew,
                                  ),
                                  icon: Icon(
                                    _obscureNew
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 19,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            GradientActionButton(
                              label: 'Ubah Password',
                              icon: Icons.lock_reset_rounded,
                              loading: _saving,
                              height: 46,
                              onPressed: _changePassword,
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),

          if (_announcements.isNotEmpty) ...[
            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Pengumuman Perusahaan',
              subtitle: 'Informasi resmi terbaru dari tim HR',
            ),
            const SizedBox(height: 10),
            ..._announcements.map(
              (a) => ModernCard(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: a.isPinned
                            ? AppColors.primarySoft
                            : AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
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
          ],

          if (_holidays.isNotEmpty) ...[
            const SizedBox(height: 16),
            const SectionHeader(
              title: 'Kalender Hari Libur',
              subtitle: 'Daftar tanggal merah nasional',
            ),
            const SizedBox(height: 10),
            ModernCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  for (var i = 0; i < _holidays.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 16, color: AppColors.border),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _holidays[i].name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          label: _formatDate(_holidays[i].holidayDate),
                          bgColor: AppColors.primarySoft,
                          fgColor: AppColors.primaryDark,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroProfilePill extends StatelessWidget {
  const _HeroProfilePill({required this.icon, required this.label, this.tint});

  final IconData icon;
  final String label;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint ?? Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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
  });

  final IconData icon;
  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 112,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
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
