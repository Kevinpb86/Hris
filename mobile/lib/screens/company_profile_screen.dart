import 'package:flutter/material.dart';
import 'package:hris_mobile/theme/app_theme.dart';

class CompanyProfileScreen extends StatelessWidget {
  const CompanyProfileScreen({super.key, required this.onEmployeeLoginPressed});

  final VoidCallback onEmployeeLoginPressed;

  static const _metrics = [
    _MetricItem(value: '5 Divisi', label: 'Unit Kerja'),
    _MetricItem(value: '200m GPS', label: 'Geofence Kantor'),
    _MetricItem(value: 'ESS 24/7', label: 'Akses Mandiri'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Company Hero Showcase Card
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x260F172A),
                                blurRadius: 26,
                                offset: Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Stack(
                              children: [
                                SizedBox(
                                  height: 248,
                                  width: double.infinity,
                                  child: Image.asset(
                                    'assets/images/company_profile.jpg',
                                    fit: BoxFit.cover,
                                    cacheWidth: 1200,
                                  ),
                                ),
                                const Positioned.fill(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0x470F172A),
                                          Color(0x911E1B4B),
                                          Color(0xF00B1224),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        SizedBox(
                                          width: double.infinity,
                                          child: Wrap(
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: [
                                              _GlassPill(
                                                icon: Icons.apartment_rounded,
                                                label: 'HRIS Mobile',
                                                bgColor: Colors.white
                                                    .withValues(alpha: 0.18),
                                                borderColor: Colors.white
                                                    .withValues(alpha: 0.3),
                                              ),
                                              _GlassPill(
                                                icon: Icons.verified_rounded,
                                                label: 'Profil Resmi',
                                                bgColor: const Color(
                                                  0xFF10B981,
                                                ).withValues(alpha: 0.26),
                                                borderColor: const Color(
                                                  0xFF6EE7B7,
                                                ).withValues(alpha: 0.45),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Container(
                                              width: 56,
                                              height: 56,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.9),
                                                  width: 2,
                                                ),
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                child: Image.asset(
                                                  'assets/images/company_logo.jpg',
                                                  fit: BoxFit.cover,
                                                  cacheWidth: 192,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 13),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'PT Nusantara Digital Teknologi',
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 17.5,
                                                      height: 1.2,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 5),
                                                  Row(
                                                    children: [
                                                      const Icon(
                                                        Icons
                                                            .location_on_outlined,
                                                        size: 13.5,
                                                        color: Color(
                                                          0xFF7DD3FC,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Expanded(
                                                        child: Text(
                                                          'Jl. Jend. Sudirman Kav. 52-53, Jakarta Selatan',
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha: 0.88,
                                                                ),
                                                            fontSize: 11.5,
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
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Quick Company Metrics Strip
                        Row(
                          children: [
                            for (var i = 0; i < _metrics.length; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              Expanded(child: _MetricCard(item: _metrics[i])),
                            ],
                          ],
                        ),

                        const SizedBox(height: 14),

                        // About Company Card
                        ModernCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.business_center_rounded,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      'Tentang Perusahaan',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'PT Nusantara Digital Teknologi adalah perusahaan solusi teknologi enterprise yang menghadirkan ekosistem kerja modern, transparan, dan terintegrasi bagi seluruh karyawan melalui portal Employee Self-Service.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.55,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Employee Portal Capabilities Card
                        ModernCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Layanan Portal Karyawan',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'Fitur utama yang dapat diakses setelah login akun karyawan.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 14),
                              for (var i = 0; i < _services.length; i++) ...[
                                if (i > 0)
                                  const Divider(
                                    height: 18,
                                    color: AppColors.border,
                                  ),
                                _ServiceRow(item: _services[i]),
                              ],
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

          // Sticky Bottom Action Bar -> Navigate to Employee Login
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x0E0F172A),
                  blurRadius: 18,
                  offset: Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Sudah terdaftar sebagai karyawan aktif?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.primary, Color(0xFF2563EB)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x384F46E5),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(15),
                              onTap: onEmployeeLoginPressed,
                              child: const SizedBox(
                                height: 50,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.login_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Login Karyawan',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.1,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      color: Colors.white,
                                      size: 18,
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
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.borderColor,
  });

  final IconData icon;
  final String label;
  final Color bgColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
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

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.item});

  final _MetricItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
