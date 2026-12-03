import 'package:flutter/material.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

/// Welcome & company profile landing screen (Konsep E — Glass Spotlight).
/// Showcases the full-bleed `company_profile.jpg` backdrop with an unobstructed
/// viewport, a bottom translucent glass panel for employee login, and a modal
/// bottom sheet containing full company & portal service details.
class CompanyProfileScreen extends StatefulWidget {
  const CompanyProfileScreen({
    super.key,
    required this.onEmployeeLoginPressed,
    this.api,
  });

  final VoidCallback onEmployeeLoginPressed;
  final HrisApiClient? api;

  @override
  State<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends State<CompanyProfileScreen> {
  PublicCompanyProfile? _profile;

  @override
  void initState() {
    super.initState();
    _loadPublicProfile();
  }

  Future<void> _loadPublicProfile() async {
    final api = widget.api;
    if (api == null) return;
    try {
      final fetched = await api.getPublicCompanyProfile();
      if (!mounted) return;
      setState(() => _profile = fetched);
    } catch (_) {
      // Fall back seamlessly to bundled defaults when offline or unconfigured.
    }
  }

  String get _companyName =>
      _profile?.companyName ?? 'PT Nusantara Digital Teknologi';

  String get _tagline =>
      _profile?.tagline ?? 'Portal Resmi Karyawan';

  String get _address => (_profile?.address.isNotEmpty ?? false)
      ? _profile!.address
      : 'Jl. Jend. Sudirman Kav. 52-53, Jakarta Selatan';

  String get _description => (_profile?.description.isNotEmpty ?? false)
      ? _profile!.description
      : 'PT Nusantara Digital Teknologi adalah perusahaan solusi teknologi enterprise yang menghadirkan ekosistem kerja modern, transparan, dan terintegrasi bagi seluruh karyawan melalui Employee Self-Service.';

  int get _radiusMeters => _profile?.geofenceRadiusMeters ?? 200;

  int get _deptCount => _profile?.departmentCount ?? 5;

  String get _shiftShortLabel {
    final shift = _profile?.defaultShift;
    if (shift == null) return '08–17';
    final s = shift.startTime.split(':').first;
    final e = shift.endTime.split(':').first;
    return '$s–$e';
  }

  List<_MetricItem> get _metrics => [
        _MetricItem(value: '$_deptCount Divisi', label: 'Unit Kerja'),
        _MetricItem(value: '$_radiusMeters m', label: 'Radius GPS'),
        _MetricItem(value: _shiftShortLabel, label: 'Jam Kerja'),
      ];

  static const _services = [
    _ServiceItem(
      icon: Icons.radar_rounded,
      color: AppColors.primary,
      softColor: AppColors.primarySoft,
      title: 'Absensi GPS & Selfie',
      subtitle: 'Check-in & out real-time dengan validasi radius kantor.',
    ),
    _ServiceItem(
      icon: Icons.flight_takeoff_rounded,
      color: Color(0xFF0284C7),
      softColor: Color(0xFFE0F2FE),
      title: 'Cuti, Izin & Lembur',
      subtitle: 'Pengajuan digital lengkap dengan tracking approval.',
    ),
    _ServiceItem(
      icon: Icons.receipt_long_rounded,
      color: AppColors.emerald,
      softColor: AppColors.emeraldSoft,
      title: 'Slip Gaji & PPh 21',
      subtitle: 'Lihat rincian tunjangan, BPJS, dan potongan tiap bulan.',
    ),
    _ServiceItem(
      icon: Icons.groups_rounded,
      color: AppColors.amber,
      softColor: AppColors.amberSoft,
      title: 'Info & Direktori Tim',
      subtitle: 'Pantau pengumuman resmi HR dan kontak rekan divisi.',
    ),
  ];

  Future<void> _openCompanyDetailsSheet(BuildContext context) async {
    final openLogin = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tentang Perusahaan',
                                style: TextStyle(
                                  fontSize: 17.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _address,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => Navigator.of(ctx).pop(false),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              child: Text(
                                'Tutup',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _description,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (var i = 0; i < _metrics.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(child: _MetricTile(item: _metrics[i])),
                        ],
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Layanan Portal Karyawan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < _services.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 16, color: AppColors.border),
                      _ServiceRow(item: _services[i]),
                    ],
                    const SizedBox(height: 18),
                    GradientActionButton(
                      label: 'Lanjut Login Karyawan',
                      icon: Icons.login_rounded,
                      onPressed: () => Navigator.of(ctx).pop(true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (openLogin == true) {
      widget.onEmployeeLoginPressed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060B1E),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(child: _WelcomeOfficeBackdrop()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final minHeight = constraints.maxHeight;
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minHeight),
                    child: IntrinsicHeight(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Top Minimal Identity Header
                                Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(13),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x33000000),
                                            blurRadius: 10,
                                            offset: Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.asset(
                                          'assets/images/company_logo.jpg',
                                          fit: BoxFit.cover,
                                          cacheWidth: 192,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _companyName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              _profile != null
                                                  ? _tagline
                                                  : 'Portal Resmi Karyawan',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: const Color(0xFFBAE6FD)
                                                    .withValues(alpha: 0.90),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    const SizedBox(width: 8),
                                    Material(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        onTap: () =>
                                            _openCompanyDetailsSheet(context),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 7,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: Colors.white.withValues(
                                                alpha: 0.25,
                                              ),
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.info_outline_rounded,
                                                color: Colors.white,
                                                size: 15,
                                              ),
                                              SizedBox(width: 5),
                                              Text(
                                                'Profil',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const Spacer(),
                                const SizedBox(height: 44),

                                // Lower-Third Editorial Spotlight
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF4F46E5,
                                      ).withValues(alpha: 0.34),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: const Color(
                                          0xFFA5B4FC,
                                        ).withValues(alpha: 0.42),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircleAvatar(
                                          radius: 3.5,
                                          backgroundColor: Color(0xFF34D399),
                                        ),
                                        SizedBox(width: 7),
                                        Text(
                                          'HRIS Employee Portal',
                                          style: TextStyle(
                                            color: Color(0xFFE0E7FF),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Semua urusan kerja, dalam satu genggaman.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 29,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Absensi GPS ${_radiusMeters}m, pengajuan cuti & lembur, hingga slip gaji bulanan untuk seluruh tim $_companyName.',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.80),
                                    fontSize: 12.5,
                                    height: 1.5,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(height: 18),

                                // Floating Translucent Glass Action Card
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0F172A,
                                    ).withValues(alpha: 0.64),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x45020617),
                                        blurRadius: 24,
                                        offset: Offset(0, 12),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.location_on_outlined,
                                            size: 15,
                                            color: Color(0xFF7DD3FC),
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              'Sudirman Kav. 52-53 · Jakarta',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Colors.white.withValues(
                                                  alpha: 0.84,
                                                ),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Text(
                                            'ESS 24/7',
                                            style: TextStyle(
                                              color: Color(0xFF6EE7B7),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      ElevatedButton(
                                        onPressed:
                                            widget.onEmployeeLoginPressed,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor: AppColors.ink,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 15,
                                            horizontal: 16,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                'Login Karyawan',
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
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 18,
                                              color: AppColors.ink,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () =>
                                            _openCompanyDetailsSheet(context),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          child: Text(
                                            'Lihat Detail Perusahaan & Layanan →',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.82,
                                              ),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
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
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen office background using `company_profile.jpg` with a cinematic
/// dark vignette matching LoginScreen for visual continuity and fast rendering.
class _WelcomeOfficeBackdrop extends StatelessWidget {
  const _WelcomeOfficeBackdrop();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/company_profile.jpg',
            fit: BoxFit.cover,
            cacheWidth: 1200,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.42, 1.0],
                colors: [
                  Color(0x99060B1E),
                  Color(0x520F172A),
                  Color(0xEB060B1E),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricItem {
  const _MetricItem({required this.value, required this.label});

  final String value;
  final String label;
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.item});

  final _MetricItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            item.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceItem {
  const _ServiceItem({
    required this.icon,
    required this.color,
    required this.softColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final Color softColor;
  final String title;
  final String subtitle;
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.item});

  final _ServiceItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: item.softColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(item.icon, size: 19, color: item.color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.subtitle,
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
    );
  }
}
