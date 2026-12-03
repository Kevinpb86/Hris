import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/employee_badge_utils.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

/// Full-screen corporate Employee Access Pass displaying a portrait ID badge
/// with a lanyard slot, NFC/smart-chip emblem, large avatar/photo, and a smooth
/// 3D flip animation revealing a large scannable HMAC-SHA256 verification QR.
class DigitalIdCardScreen extends StatefulWidget {
  const DigitalIdCardScreen({
    super.key,
    required this.api,
    required this.user,
    this.employee,
  });

  final HrisApiClient api;
  final UserProfile user;
  final EmployeeProfile? employee;

  static Route<void> route({
    required HrisApiClient api,
    required UserProfile user,
    EmployeeProfile? employee,
  }) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, animation, secondaryAnimation) =>
          DigitalIdCardScreen(api: api, user: user, employee: employee),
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
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: RepaintBoundary(child: child),
          ),
        );
      },
    );
  }

  @override
  State<DigitalIdCardScreen> createState() => _DigitalIdCardScreenState();
}

class _DigitalIdCardScreenState extends State<DigitalIdCardScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  late final Animation<double> _flipAnim;

  DigitalIdCard? _card;
  bool _verifying = true;
  bool _isBack = false;
  bool _brightGate = false;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _flipAnim = CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _loadVerifiedCard();
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  Future<void> _loadVerifiedCard() async {
    try {
      final fetched = await widget.api.getDigitalIdCard();
      if (!mounted) return;
      setState(() {
        _card = fetched;
        _verifying = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _verifying = false);
    }
  }

  void _toggleFlip() {
    final nextBack = !_isBack;
    setState(() => _isBack = nextBack);
    if (nextBack) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final emp = widget.employee;
    final card = _card;
    final companyName = card?.companyName ?? 'PT Nusantara Digital Teknologi';
    final fullName = card?.fullName ?? emp?.fullName ?? widget.user.email;
    final position = card?.position ?? emp?.positionTitle ?? widget.user.role;
    final department = card?.department ?? emp?.departmentName ?? '-';
    final employeeCode = card?.employeeCode ?? emp?.employeeCode ?? '-';
    final joinFormatted = formatIndoDate(card?.joinDate ?? emp?.joinDate);
    final statusInfo = resolveEmploymentStatus(
      card?.employmentStatus ?? emp?.employmentStatus,
    );
    final resolvedAvatar = widget.api.resolveMediaUrl(
      card?.avatarUrl ?? emp?.avatarUrl,
    );
    final qrPayload = (card != null && card.verifyPath.isNotEmpty)
        ? (widget.api.resolveMediaUrl(card.verifyPath) ?? card.token)
        : 'HRIS:$employeeCode|${widget.user.email}';

    final bgColors = _brightGate
        ? const <Color>[Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)]
        : const <Color>[
            Color(0xFF060917),
            Color(0xFF0D122B),
            Color(0xFF131B3E),
          ];

    final verificationLabel = card != null
        ? 'Terverifikasi Digital'
        : (_verifying ? 'Memverifikasi...' : 'ID Digital Luring');

    return Scaffold(
      backgroundColor: const Color(0xFF060917),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: bgColors,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  // Full-Screen Header Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        _TopBarGlassButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          tooltip: 'Tutup Kartu ID',
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            children: [
                              const Text(
                                'Kartu Akses Karyawan',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: statusInfo.isActive
                                          ? const Color(0xFF34D399)
                                          : const Color(0xFFFDA4AF),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      verificationLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: card != null
                                            ? const Color(0xFF6EE7B7)
                                            : const Color(0xFFBAE6FD),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _TopBarGlassButton(
                          icon: Icons.cached_rounded,
                          tooltip: 'Balik Kartu',
                          onTap: _toggleFlip,
                        ),
                      ],
                    ),
                  ),

                  // Scroll-Safe Portrait Access Card Stage
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final cardMinHeight = math.max(
                          460.0,
                          math.min(constraints.maxHeight - 20, 560.0),
                        );
                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: math.max(0, constraints.maxHeight - 20),
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 356),
                                child: GestureDetector(
                                  onTap: _toggleFlip,
                                  child: AnimatedBuilder(
                                    animation: _flipAnim,
                                    builder: (context, child) {
                                      final angle = _flipAnim.value * math.pi;
                                      final showFront = angle < (math.pi / 2);
                                      final rotation = showFront
                                          ? angle
                                          : angle - math.pi;
                                      return Transform(
                                        alignment: Alignment.center,
                                        transform: Matrix4.identity()
                                          ..setEntry(3, 2, 0.0011)
                                          ..rotateY(rotation),
                                        child: RepaintBoundary(
                                          child: showFront
                                              ? _AccessCardFront(
                                                  minHeight: cardMinHeight,
                                                  companyName: companyName,
                                                  fullName: fullName,
                                                  position: position,
                                                  department: department,
                                                  employeeCode: employeeCode,
                                                  joinFormatted: joinFormatted,
                                                  statusBadge:
                                                      statusInfo.accessPassBadge,
                                                  accessZone:
                                                      statusInfo.accessZone,
                                                  isActive: statusInfo.isActive,
                                                  avatarUrl: resolvedAvatar,
                                                  initials: employeeInitials(
                                                    fullName,
                                                  ),
                                                  qrPayload: qrPayload,
                                                )
                                              : _AccessCardBack(
                                                  minHeight: cardMinHeight,
                                                  fullName: fullName,
                                                  employeeCode: employeeCode,
                                                  qrPayload: qrPayload,
                                                  verifiedByServer: card != null,
                                                  verifying: _verifying,
                                                ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Bottom Dock Controls
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: _toggleFlip,
                              child: Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.primary,
                                      AppColors.accentBlue,
                                    ],
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.cached_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        _isBack
                                            ? 'Lihat Sisi Depan'
                                            : 'Balik Kartu · QR Besar',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Material(
                          color: _brightGate
                              ? const Color(0xFFFBBF24)
                              : Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () =>
                                setState(() => _brightGate = !_brightGate),
                            child: Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _brightGate
                                      ? const Color(0xFFFDE68A)
                                      : Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.light_mode_rounded,
                                    size: 17,
                                    color: _brightGate
                                        ? const Color(0xFF0F172A)
                                        : Colors.white,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Terang',
                                    style: TextStyle(
                                      color: _brightGate
                                          ? const Color(0xFF0F172A)
                                          : Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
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
          ),
        ),
      ),
    );
  }
}

class _TopBarGlassButton extends StatelessWidget {
  const _TopBarGlassButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.10),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
            child: Icon(icon, size: 17, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _LanyardPunchSlot extends StatelessWidget {
  const _LanyardPunchSlot();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 56,
        height: 11,
        decoration: BoxDecoration(
          color: const Color(0xFF060917),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.28),
            width: 1.4,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccessCardFront extends StatelessWidget {
  const _AccessCardFront({
    required this.minHeight,
    required this.companyName,
    required this.fullName,
    required this.position,
    required this.department,
    required this.employeeCode,
    required this.joinFormatted,
    required this.statusBadge,
    required this.accessZone,
    required this.isActive,
    required this.avatarUrl,
    required this.initials,
    required this.qrPayload,
  });

  final double minHeight;
  final String companyName;
  final String fullName;
  final String position;
  final String department;
  final String employeeCode;
  final String joinFormatted;
  final String statusBadge;
  final String accessZone;
  final bool isActive;
  final String? avatarUrl;
  final String initials;
  final String qrPayload;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment(-0.8, -1.0),
          end: Alignment(0.85, 1.0),
          colors: <Color>[
            Color(0xFF16143A),
            Color(0xFF242068),
            Color(0xFF3730A3),
            Color(0xFF1E1B4B),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFC7D2FE).withValues(alpha: 0.28),
          width: 1.4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x88020617),
            blurRadius: 34,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top Slot & Brand Strip
          Column(
            children: [
              const _LanyardPunchSlot(),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/images/company_logo.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Center(
                              child: Text(
                                'NDT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          companyName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          'EMPLOYEE PASS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF7DD3FC),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.20),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.contactless_rounded,
                          size: 14,
                          color: Color(0xFF7DD3FC),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'ACCESS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Center Portrait Avatar & Employee Identity
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: EmployeeAvatarTile(
                        size: 98,
                        radius: 26,
                        initials: initials,
                        avatarUrl: avatarUrl,
                        fontSize: 28,
                        borderWidth: 2.5,
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 220),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? const Color(0xFF065F46)
                              : const Color(0xFF881337),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isActive
                                ? const Color(0xFF6EE7B7)
                                : const Color(0xFFFDA4AF),
                          ),
                        ),
                        child: Text(
                          statusBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isActive
                                ? const Color(0xFFA7F3D0)
                                : const Color(0xFFFECDD3),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  position,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFE0E7FF),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Text(
                    'Divisi $department',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFBAE6FD),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Smart Chip + NIK + Mini QR Footer
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.26),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                ),
                child: Row(
                  children: [
                    const _SmartChipEmblem(),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ID / NIK KARYAWAN',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFFC7D2FE),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            employeeCode,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Bergabung',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFFC7D2FE),
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            joinFormatted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.20),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            accessZone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF6EE7B7),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tap kartu untuk perbesar QR',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: QrImageView(
                        data: qrPayload,
                        version: QrVersions.auto,
                        size: 42,
                        backgroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: <Color>[
                      Color(0xFF4F46E5),
                      Color(0xFF06B6D4),
                      Color(0xFF34D399),
                      Color(0xFF818CF8),
                    ],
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

class _AccessCardBack extends StatelessWidget {
  const _AccessCardBack({
    required this.minHeight,
    required this.fullName,
    required this.employeeCode,
    required this.qrPayload,
    required this.verifiedByServer,
    required this.verifying,
  });

  final double minHeight;
  final String fullName;
  final String employeeCode;
  final String qrPayload;
  final bool verifiedByServer;
  final bool verifying;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF0F172A),
            Color(0xFF171E3E),
            Color(0xFF1E1B4B),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFC7D2FE).withValues(alpha: 0.25),
          width: 1.4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x88020617),
            blurRadius: 34,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              const _LanyardPunchSlot(),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF020617),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'HRIS · SMART SECURITY',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'HMAC-SHA256',
                      style: TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFFC7D2FE).withValues(alpha: 0.5),
                      width: 3,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 22,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: QrImageView(
                    data: qrPayload,
                    version: QrVersions.auto,
                    size: 176,
                    backgroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: verifiedByServer
                        ? const Color(0xFF10B981).withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: verifiedByServer
                          ? const Color(0xFF6EE7B7).withValues(alpha: 0.45)
                          : Colors.white.withValues(alpha: 0.20),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        verifiedByServer
                            ? Icons.verified_rounded
                            : Icons.qr_code_scanner_rounded,
                        size: 15,
                        color: verifiedByServer
                            ? const Color(0xFF6EE7B7)
                            : const Color(0xFF7DD3FC),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          verifiedByServer
                              ? 'Siap Dipindai Gate & Resepsionis'
                              : (verifying
                                  ? 'Menyiapkan Verifikasi...'
                                  : 'QR Identitas Karyawan'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: verifiedByServer
                                ? const Color(0xFFA7F3D0)
                                : Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  verifiedByServer
                      ? 'Pindai QR di gate atau resepsionis untuk memvalidasi keaktifan $employeeCode.'
                      : 'QR memuat identitas internal $employeeCode saat mode offline.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Column(
                  children: [
                    _BackMetaRow(label: 'Pemegang', value: fullName),
                    const SizedBox(height: 5),
                    _BackMetaRow(
                      label: 'Validasi',
                      value: verifiedByServer ? '/public/verify-badge' : 'Offline',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap kartu untuk kembali ke sisi depan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BackMetaRow extends StatelessWidget {
  const _BackMetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SmartChipEmblem extends StatelessWidget {
  const _SmartChipEmblem();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 29,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFFDE68A),
            Color(0xFFF59E0B),
            Color(0xFFB45309),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFFEF3C7).withValues(alpha: 0.75),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: const Color(0xFF78350F).withValues(alpha: 0.4),
                  width: 0.8,
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        right: BorderSide(
                          color: const Color(0xFF78350F).withValues(alpha: 0.35),
                          width: 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        right: BorderSide(
                          color: const Color(0xFF78350F).withValues(alpha: 0.35),
                          width: 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
          Container(
            height: 4,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: const Color(0xFF78350F).withValues(alpha: 0.4),
                  width: 0.8,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
