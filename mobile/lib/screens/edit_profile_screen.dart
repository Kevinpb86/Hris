import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/employee_badge_utils.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

enum EditProfileSection { personal, payroll, password }

class EditProfileResult {
  const EditProfileResult({
    this.employee,
    this.passwordChanged = false,
  });

  final EmployeeProfile? employee;
  final bool passwordChanged;
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.api,
    required this.user,
    this.employee,
    this.initialSection = EditProfileSection.personal,
    this.onPickAndUploadAvatar,
  });

  final HrisApiClient api;
  final UserProfile user;
  final EmployeeProfile? employee;
  final EditProfileSection initialSection;
  final Future<String?> Function()? onPickAndUploadAvatar;

  static Route<EditProfileResult> route({
    required HrisApiClient api,
    required UserProfile user,
    EmployeeProfile? employee,
    EditProfileSection initialSection = EditProfileSection.personal,
    Future<String?> Function()? onPickAndUploadAvatar,
  }) {
    return PageRouteBuilder<EditProfileResult>(
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, animation, secondaryAnimation) => EditProfileScreen(
        api: api,
        user: user,
        employee: employee,
        initialSection: initialSection,
        onPickAndUploadAvatar: onPickAndUploadAvatar,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(curved),
            child: RepaintBoundary(child: child),
          ),
        );
      },
    );
  }

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const List<String> _bankPresets = [
    'BCA',
    'Mandiri',
    'BNI',
    'BRI',
    'CIMB Niaga',
    'BSI',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _bankAccCtrl;
  late final TextEditingController _npwpCtrl;
  late final TextEditingController _bpjsKesCtrl;
  late final TextEditingController _bpjsTkCtrl;
  late final TextEditingController _oldPassCtrl;
  late final TextEditingController _newPassCtrl;
  late final TextEditingController _confirmPassCtrl;

  late final String _initName;
  late final String _initEmail;
  late final String _initPhone;
  late final String _initBankName;
  late final String _initBankAcc;
  late final String _initNpwp;
  late final String _initBpjsKes;
  late final String _initBpjsTk;
  late final String? _initAvatar;

  late EditProfileSection _section;
  String? _pendingAvatarUrl;
  bool _uploadingPhoto = false;
  bool _submitting = false;
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    final emp = widget.employee;

    _initName = (emp?.fullName ?? '').trim();
    _initEmail = (emp?.email ?? widget.user.email).trim();
    _initPhone = (emp?.phone ?? '').trim();
    _initBankName = (emp?.bankName ?? '').trim();
    _initBankAcc = (emp?.bankAccountNumber ?? '').trim();
    _initNpwp = (emp?.npwp ?? '').trim();
    _initBpjsKes = (emp?.bpjsKesehatanNo ?? '').trim();
    _initBpjsTk = (emp?.bpjsKetenagakerjaanNo ?? '').trim();
    _initAvatar = emp?.avatarUrl;
    _pendingAvatarUrl = emp?.avatarUrl;

    _nameCtrl = TextEditingController(text: _initName);
    _emailCtrl = TextEditingController(text: _initEmail);
    _phoneCtrl = TextEditingController(text: _initPhone);
    _bankNameCtrl = TextEditingController(text: _initBankName);
    _bankAccCtrl = TextEditingController(text: _initBankAcc);
    _npwpCtrl = TextEditingController(text: _initNpwp);
    _bpjsKesCtrl = TextEditingController(text: _initBpjsKes);
    _bpjsTkCtrl = TextEditingController(text: _initBpjsTk);
    _oldPassCtrl = TextEditingController();
    _newPassCtrl = TextEditingController();
    _confirmPassCtrl = TextEditingController();

    for (final ctrl in [
      _nameCtrl,
      _emailCtrl,
      _phoneCtrl,
      _bankNameCtrl,
      _bankAccCtrl,
      _npwpCtrl,
      _bpjsKesCtrl,
      _bpjsTkCtrl,
      _oldPassCtrl,
      _newPassCtrl,
      _confirmPassCtrl,
    ]) {
      ctrl.addListener(_onFieldChanged);
    }
  }

  void _onFieldChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _nameCtrl,
      _emailCtrl,
      _phoneCtrl,
      _bankNameCtrl,
      _bankAccCtrl,
      _npwpCtrl,
      _bpjsKesCtrl,
      _bpjsTkCtrl,
      _oldPassCtrl,
      _newPassCtrl,
      _confirmPassCtrl,
    ]) {
      ctrl.removeListener(_onFieldChanged);
      ctrl.dispose();
    }
    super.dispose();
  }

  bool get _profileChanged =>
      _nameCtrl.text.trim() != _initName ||
      _emailCtrl.text.trim() != _initEmail ||
      _phoneCtrl.text.trim() != _initPhone ||
      (_pendingAvatarUrl ?? '') != (_initAvatar ?? '') ||
      _bankNameCtrl.text.trim() != _initBankName ||
      _bankAccCtrl.text.trim() != _initBankAcc ||
      _npwpCtrl.text.trim() != _initNpwp ||
      _bpjsKesCtrl.text.trim() != _initBpjsKes ||
      _bpjsTkCtrl.text.trim() != _initBpjsTk;

  bool get _wantsPasswordChange =>
      _oldPassCtrl.text.isNotEmpty ||
      _newPassCtrl.text.isNotEmpty ||
      _confirmPassCtrl.text.isNotEmpty;

  int get _dirtyCount {
    var count = 0;
    if (_nameCtrl.text.trim() != _initName) count++;
    if (_emailCtrl.text.trim() != _initEmail) count++;
    if (_phoneCtrl.text.trim() != _initPhone) count++;
    if ((_pendingAvatarUrl ?? '') != (_initAvatar ?? '')) count++;
    if (_bankNameCtrl.text.trim() != _initBankName) count++;
    if (_bankAccCtrl.text.trim() != _initBankAcc) count++;
    if (_npwpCtrl.text.trim() != _initNpwp) count++;
    if (_bpjsKesCtrl.text.trim() != _initBpjsKes) count++;
    if (_bpjsTkCtrl.text.trim() != _initBpjsTk) count++;
    if (_newPassCtrl.text.isNotEmpty) count++;
    return count;
  }

  Future<String?> _defaultPickAndUploadAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 960,
      imageQuality: 85,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return widget.api.uploadBytes(bytes, picked.name);
  }

  Future<void> _pickPhoto() async {
    setState(() {
      _uploadingPhoto = true;
      _error = null;
    });
    try {
      final picker = widget.onPickAndUploadAvatar ?? _defaultPickAndUploadAvatar;
      final uploaded = await picker();
      if (!mounted) return;
      if (uploaded != null) {
        setState(() => _pendingAvatarUrl = uploaded);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = err.toString());
    } finally {
      if (mounted) {
        setState(() => _uploadingPhoto = false);
      }
    }
  }

  ({int score, String label, Color color}) _passwordStrength(String pw) {
    if (pw.isEmpty) {
      return (
        score: 0,
        label: 'Belum diisi',
        color: AppColors.inkSubtle,
      );
    }
    var score = 0;
    if (pw.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(pw) && RegExp(r'[a-z]').hasMatch(pw)) score++;
    if (RegExp(r'\d').hasMatch(pw)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(pw)) score++;
    if (score <= 1) {
      return (score: 1, label: 'Lemah', color: AppColors.rose);
    }
    if (score == 2) {
      return (score: 2, label: 'Cukup', color: AppColors.amber);
    }
    if (score == 3) {
      return (score: 3, label: 'Kuat', color: AppColors.accentBlue);
    }
    return (score: 4, label: 'Sangat Kuat', color: AppColors.emerald);
  }

  Future<void> _submit() async {
    final fullName = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();

    if (fullName.length < 2) {
      setState(() {
        _section = EditProfileSection.personal;
        _error = 'Nama lengkap minimal 2 karakter.';
      });
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _section = EditProfileSection.personal;
        _error = 'Format email tidak valid.';
      });
      return;
    }
    if (phone.isNotEmpty && phone.length < 6) {
      setState(() {
        _section = EditProfileSection.personal;
        _error = 'Nomor HP minimal 6 karakter.';
      });
      return;
    }

    final wantsPassword = _wantsPasswordChange;
    if (wantsPassword) {
      if (_oldPassCtrl.text.isEmpty) {
        setState(() {
          _section = EditProfileSection.password;
          _error = 'Masukkan password saat ini untuk mengganti password.';
        });
        return;
      }
      if (_newPassCtrl.text.length < 8) {
        setState(() {
          _section = EditProfileSection.password;
          _error = 'Password baru minimal 8 karakter.';
        });
        return;
      }
      if (_confirmPassCtrl.text.isNotEmpty &&
          _confirmPassCtrl.text != _newPassCtrl.text) {
        setState(() {
          _section = EditProfileSection.password;
          _error = 'Konfirmasi password baru tidak cocok.';
        });
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      EmployeeProfile? savedEmployee;
      if (_profileChanged || !wantsPassword) {
        savedEmployee = await widget.api.updateProfile(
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
      }

      if (wantsPassword) {
        await widget.api.changePassword(
          _oldPassCtrl.text,
          _newPassCtrl.text,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(
        EditProfileResult(
          employee: savedEmployee,
          passwordChanged: wantsPassword,
        ),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final emp = widget.employee;
    final previewUrl = widget.api.resolveMediaUrl(_pendingAvatarUrl);
    final previewName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (emp?.fullName ?? widget.user.email);
    final statusInfo = resolveEmploymentStatus(emp?.employmentStatus);
    final dirtyCount = _dirtyCount;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EditProfileTopBar(
                  dirtyCount: dirtyCount,
                  onBack: _submitting ? null : () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: ListView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        child: _error != null
                            ? FeedbackBanner(
                                message: _error!,
                                isError: true,
                                onDismiss: () => setState(() => _error = null),
                              )
                            : const SizedBox.shrink(),
                      ),

                      _EditPhotoHeroCard(
                        initials: employeeInitials(previewName),
                        avatarUrl: previewUrl,
                        hasCustomPhoto: _pendingAvatarUrl != null &&
                            _pendingAvatarUrl!.isNotEmpty,
                        uploadingPhoto: _uploadingPhoto,
                        fullName: previewName,
                        employeeCode: emp?.employeeCode ?? '-',
                        subtitle:
                            emp?.positionTitle ?? widget.user.role,
                        statusBadge: statusInfo.badge,
                        isActive: statusInfo.isActive,
                        onPickPhoto: _uploadingPhoto ? null : _pickPhoto,
                        onRemovePhoto: _uploadingPhoto
                            ? null
                            : () => setState(() => _pendingAvatarUrl = ''),
                      ),

                      const SizedBox(height: 14),

                      _EditSectionTabBar(
                        selected: _section,
                        onSelect: (next) => setState(() => _section = next),
                      ),

                      const SizedBox(height: 14),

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
                          child: _buildSectionBody(emp),
                        ),
                      ),
                    ],
                  ),
                ),

                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x0A0F172A),
                        blurRadius: 14,
                        offset: Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      FilledButton(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFF1F5F9),
                          foregroundColor: const Color(0xFF334155),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: GradientActionButton(
                          label: 'Simpan Profil',
                          icon: Icons.check_rounded,
                          loading: _submitting,
                          height: 48,
                          onPressed: _submit,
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

  Widget _buildSectionBody(EmployeeProfile? emp) {
    switch (_section) {
      case EditProfileSection.personal:
        final hasPhone = _phoneCtrl.text.trim().isNotEmpty;
        return Column(
          key: const ValueKey('edit-section-personal'),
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
                              'Identitas & Kontak Akun',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tersinkron otomatis ke slip gaji & kartu ID',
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
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email Login & Perusahaan',
                      prefixIcon: const Icon(Icons.alternate_email_rounded),
                      suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Akses Login',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.info_outline_rounded,
                          size: 14,
                          color: AppColors.amber,
                        ),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Mengubah email akan memperbarui kredensial login Anda pada sesi berikutnya.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.inkMuted,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Nomor HP / WhatsApp',
                      hintText: '0812xxxxxxxx',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            StatusPill(
                              label: hasPhone ? 'Terverifikasi' : 'Belum Diisi',
                              bgColor: hasPhone
                                  ? AppColors.emeraldSoft
                                  : AppColors.amberSoft,
                              fgColor: hasPhone
                                  ? AppColors.emerald
                                  : AppColors.amber,
                            ),
                          ],
                        ),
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Data Kepegawaian (Dikelola HR)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: 'Read-only',
                        bgColor: AppColors.surfaceMuted,
                        fgColor: AppColors.inkMuted,
                        icon: Icons.lock_outline_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ReadOnlyInfoBox(
                          label: 'NIK Karyawan',
                          value: emp?.employeeCode ?? '-',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ReadOnlyInfoBox(
                          label: 'Divisi / Jabatan',
                          value:
                              '${emp?.departmentName ?? '-'} · ${emp?.positionTitle ?? '-'}',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );

      case EditProfileSection.payroll:
        final currentBank = _bankNameCtrl.text.trim().toLowerCase();
        return Column(
          key: const ValueKey('edit-section-payroll'),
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
                              'Rekening Payroll & Pajak',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Digunakan untuk pencairan Take Home Pay',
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
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.emeraldSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_balance_outlined,
                          size: 18,
                          color: AppColors.emerald,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Bank Penerima Gaji',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _bankPresets.map((bank) {
                      final active = currentBank == bank.toLowerCase();
                      return GestureDetector(
                        onTap: () => _bankNameCtrl.text = bank,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primarySoft
                                : AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color:
                                  active ? AppColors.primary : AppColors.border,
                            ),
                          ),
                          child: Text(
                            bank,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? AppColors.primaryDark
                                  : AppColors.inkMuted,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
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
                        flex: 3,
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
                  const SizedBox(height: 12),
                  TextField(
                    controller: _npwpCtrl,
                    decoration: const InputDecoration(
                      labelText: 'NPWP',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _bpjsKesCtrl,
                          decoration: const InputDecoration(
                            labelText: 'No. BPJS Kesehatan',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _bpjsTkCtrl,
                          decoration: const InputDecoration(
                            labelText: 'No. BPJS TK',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );

      case EditProfileSection.password:
        final pw = _newPassCtrl.text;
        final strength = _passwordStrength(pw);
        final confirmText = _confirmPassCtrl.text;
        final confirmMatches = confirmText.isNotEmpty && confirmText == pw;
        final confirmMismatch = confirmText.isNotEmpty && confirmText != pw;

        return Column(
          key: const ValueKey('edit-section-password'),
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
                              'Ganti Password Akun',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Kosongkan jika tidak ingin mengubah password',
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
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.amberSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: AppColors.amber,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _oldPassCtrl,
                    obscureText: _obscureOld,
                    decoration: InputDecoration(
                      labelText: 'Password Saat Ini',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscureOld = !_obscureOld),
                        icon: Icon(
                          _obscureOld
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newPassCtrl,
                    obscureText: _obscureNew,
                    decoration: InputDecoration(
                      labelText: 'Password Baru (min. 8 karakter)',
                      prefixIcon: const Icon(Icons.key_outlined),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscureNew = !_obscureNew),
                        icon: Icon(
                          _obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Kekuatan Password',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            strength.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: strength.color,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var i = 1; i <= 4; i++) ...[
                        if (i > 1) const SizedBox(width: 6),
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 6,
                            decoration: BoxDecoration(
                              color: strength.score >= i
                                  ? strength.color
                                  : AppColors.border,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    pw.length >= 8
                        ? '✓ Minimal 8 karakter kombinasi huruf besar, angka & simbol'
                        : 'Minimal 8 karakter kombinasi huruf besar, angka & simbol',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight:
                          pw.length >= 8 ? FontWeight.w600 : FontWeight.w500,
                      color:
                          pw.length >= 8 ? AppColors.emerald : AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmPassCtrl,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      labelText: 'Konfirmasi Password Baru',
                      prefixIcon: const Icon(Icons.verified_user_outlined),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  if (confirmMatches || confirmMismatch) ...[
                    const SizedBox(height: 6),
                    Text(
                      confirmMatches
                          ? '✓ Konfirmasi password cocok'
                          : 'Konfirmasi password belum cocok',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color:
                            confirmMatches ? AppColors.emerald : AppColors.rose,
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

class _EditProfileTopBar extends StatelessWidget {
  const _EditProfileTopBar({
    required this.dirtyCount,
    this.onBack,
  });

  final int dirtyCount;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Material(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onBack,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  Icons.chevron_left_rounded,
                  color: AppColors.ink,
                ),
              ),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  'Perbarui identitas, payroll & keamanan',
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: dirtyCount > 0
                  ? AppColors.primarySoft
                  : AppColors.emeraldSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: dirtyCount > 0
                    ? const Color(0xFFC7D2FE)
                    : const Color(0xFFA7F3D0),
              ),
            ),
            child: Text(
              dirtyCount > 0 ? '$dirtyCount diubah' : 'Tersimpan',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: dirtyCount > 0
                    ? AppColors.primaryDark
                    : AppColors.emerald,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditPhotoHeroCard extends StatelessWidget {
  const _EditPhotoHeroCard({
    required this.initials,
    this.avatarUrl,
    required this.hasCustomPhoto,
    required this.uploadingPhoto,
    required this.fullName,
    required this.employeeCode,
    required this.subtitle,
    required this.statusBadge,
    required this.isActive,
    this.onPickPhoto,
    this.onRemovePhoto,
  });

  final String initials;
  final String? avatarUrl;
  final bool hasCustomPhoto;
  final bool uploadingPhoto;
  final String fullName;
  final String employeeCode;
  final String subtitle;
  final String statusBadge;
  final bool isActive;
  final VoidCallback? onPickPhoto;
  final VoidCallback? onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment(-0.85, -1.0),
            end: Alignment(0.95, 1.0),
            colors: kEmployeeHeroGradientColors,
          ),
          borderRadius: BorderRadius.circular(22),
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
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    EmployeeAvatarTile(
                      size: 68,
                      radius: 20,
                      initials: initials,
                      avatarUrl: avatarUrl,
                      fontSize: 20,
                      loading: uploadingPhoto,
                    ),
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onPickPhoto,
                          child: const SizedBox(
                            width: 26,
                            height: 26,
                            child: Icon(
                              Icons.photo_camera_outlined,
                              size: 14,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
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
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$employeeCode · $subtitle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFC7D2FE),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ElevatedButton.icon(
                            onPressed: onPickPhoto,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primaryDark,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              size: 14,
                            ),
                            label: Text(
                              uploadingPhoto ? 'Mengunggah...' : 'Pilih Foto',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (hasCustomPhoto)
                            OutlinedButton.icon(
                              onPressed: onRemovePhoto,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFFECDD3),
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.14),
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.24),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 14,
                              ),
                              label: const Text(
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
            const SizedBox(height: 12),
            Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.15),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Format JPG, PNG, WebP · Maks. 5 MB',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '● $statusBadge',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFFFDA4AF),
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

class _EditSectionTabBar extends StatelessWidget {
  const _EditSectionTabBar({
    required this.selected,
    required this.onSelect,
  });

  final EditProfileSection selected;
  final ValueChanged<EditProfileSection> onSelect;

  Alignment get _indicatorAlignment {
    switch (selected) {
      case EditProfileSection.personal:
        return Alignment.centerLeft;
      case EditProfileSection.payroll:
        return Alignment.center;
      case EditProfileSection.password:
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
              _EditSegmentPill(
                label: 'Data Diri',
                selected: selected == EditProfileSection.personal,
                onTap: () => onSelect(EditProfileSection.personal),
              ),
              _EditSegmentPill(
                label: 'Payroll & Pajak',
                selected: selected == EditProfileSection.payroll,
                onTap: () => onSelect(EditProfileSection.payroll),
              ),
              _EditSegmentPill(
                label: 'Password',
                selected: selected == EditProfileSection.password,
                onTap: () => onSelect(EditProfileSection.password),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditSegmentPill extends StatelessWidget {
  const _EditSegmentPill({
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
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.heroIndigo : AppColors.inkMuted,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyInfoBox extends StatelessWidget {
  const _ReadOnlyInfoBox({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.inkMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
