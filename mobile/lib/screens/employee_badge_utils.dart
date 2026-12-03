import 'package:flutter/material.dart';
import 'package:hris_mobile/theme/app_theme.dart';

const Map<int, String> kIndoShortMonths = <int, String>{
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

const List<Color> kEmployeeHeroGradientColors = <Color>[
  Color(0xFF16143A),
  Color(0xFF26236B),
  Color(0xFF4338CA),
];

String employeeInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return 'HR';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

DateTime? parseEmployeeDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return null;
  return raw.contains('T') ? parsed.toLocal() : parsed;
}

String formatIndoDate(String? raw) {
  final dt = parseEmployeeDate(raw);
  if (dt == null) return (raw != null && raw.trim().isNotEmpty) ? raw : '-';
  final mon = kIndoShortMonths[dt.month] ?? dt.month.toString();
  return '${dt.day.toString().padLeft(2, '0')} $mon ${dt.year}';
}

({String badge, String detail, bool isActive, String accessPassBadge, String accessZone})
resolveEmploymentStatus(String? raw) {
  switch ((raw ?? 'active').toLowerCase()) {
    case 'permanent':
      return (
        badge: 'Aktif',
        detail: 'Aktif · Karyawan Tetap',
        isActive: true,
        accessPassBadge: 'AKTIF · TETAP',
        accessZone: 'ALL FLOORS · HQ SUDIRMAN',
      );
    case 'contract':
      return (
        badge: 'Aktif',
        detail: 'Aktif · Karyawan Kontrak',
        isActive: true,
        accessPassBadge: 'AKTIF · KONTRAK',
        accessZone: 'KANTOR PUSAT · ZONA KERJA',
      );
    case 'probation':
      return (
        badge: 'Probation',
        detail: 'Aktif · Masa Percobaan',
        isActive: true,
        accessPassBadge: 'AKTIF · PROBATION',
        accessZone: 'KANTOR PUSAT · AKSES UMUM',
      );
    case 'resigned':
      return (
        badge: 'Nonaktif',
        detail: 'Nonaktif · Resigned',
        isActive: false,
        accessPassBadge: 'NON-AKTIF',
        accessZone: 'AKSES DITANGGUHKAN',
      );
    default:
      return (
        badge: 'Aktif',
        detail: 'Aktif · Karyawan Terdaftar',
        isActive: true,
        accessPassBadge: 'AKTIF',
        accessZone: 'KANTOR PUSAT · AKSES UMUM',
      );
  }
}

class EmployeeAvatarTile extends StatelessWidget {
  const EmployeeAvatarTile({
    super.key,
    required this.size,
    required this.radius,
    required this.initials,
    this.avatarUrl,
    required this.fontSize,
    this.loading = false,
    this.borderWidth = 2,
  });

  final double size;
  final double radius;
  final String initials;
  final String? avatarUrl;
  final double fontSize;
  final bool loading;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF818CF8), AppColors.sky],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.45),
          width: borderWidth,
        ),
      ),
      alignment: Alignment.center,
      child: loading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : avatarUrl != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(
                (radius - borderWidth).clamp(0, radius),
              ),
              child: Image.network(
                avatarUrl!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Text(
                  initials,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            )
          : Text(
              initials,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}
