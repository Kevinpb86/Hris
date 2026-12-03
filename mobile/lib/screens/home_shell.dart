import 'package:flutter/material.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/attendance_tab.dart';
import 'package:hris_mobile/screens/leave_tab.dart';
import 'package:hris_mobile/screens/payslip_tab.dart';
import 'package:hris_mobile/screens/profile_tab.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.api,
    required this.user,
    this.employee,
    this.defaultShift,
    required this.onEmployeeUpdated,
    required this.onLogout,
  });

  final HrisApiClient api;
  final UserProfile user;
  final EmployeeProfile? employee;
  final ShiftInfo? defaultShift;
  final void Function(EmployeeProfile updated) onEmployeeUpdated;
  final VoidCallback onLogout;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  int _tabIndex = 0;
  int _prevTabIndex = 0;
  int _slideDir = 1;
  late final AnimationController _tabController;
  late final Animation<double> _tabProgress;

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _tabProgress = CurvedAnimation(
      parent: _tabController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _selectTab(int nextIndex) {
    if (nextIndex == _tabIndex) return;
    setState(() {
      _prevTabIndex = _tabIndex;
      _slideDir = nextIndex > _tabIndex ? 1 : -1;
      _tabIndex = nextIndex;
    });
    _tabController.forward(from: 0);
  }

  static const _tabs = [
    _NavItem(
      icon: Icons.access_time_outlined,
      activeIcon: Icons.access_time_filled,
      label: 'Absensi',
    ),
    _NavItem(
      icon: Icons.flight_takeoff_outlined,
      activeIcon: Icons.flight_takeoff_rounded,
      label: 'Cuti',
    ),
    _NavItem(
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      label: 'Slip Gaji',
    ),
    _NavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'HR';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Future<void> _confirmLogout() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Keluar Akun?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Anda perlu masuk kembali untuk melakukan absensi dan pengajuan cuti.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (yes == true) {
      widget.onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName = widget.employee?.fullName ?? widget.user.email;
    final subtitle = widget.employee != null
        ? '${widget.employee!.departmentName} · ${widget.employee!.positionTitle}'
        : widget.user.role;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(76),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.border)),
            boxShadow: [
              BoxShadow(
                color: Color(0x060F172A),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppColors.primary,
                                  AppColors.accentBlue,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x284F46E5),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Builder(
                              builder: (context) {
                                final avatarUrl = widget.api.resolveMediaUrl(
                                  widget.employee?.avatarUrl,
                                );
                                if (avatarUrl != null) {
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Image.network(
                                      avatarUrl,
                                      width: 42,
                                      height: 42,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) =>
                                          Text(
                                        _initials(displayName),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                  );
                                }
                                return Text(
                                  _initials(displayName),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                );
                              },
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 13,
                              height: 13,
                              decoration: BoxDecoration(
                                color: AppColors.emerald,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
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
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: AppColors.roseSoft,
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: _confirmLogout,
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.logout_rounded,
                              size: 18,
                              color: AppColors.rose,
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
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _SmoothTabStack(
            activeIndex: _tabIndex,
            previousIndex: _prevTabIndex,
            slideDirection: _slideDir,
            progress: _tabProgress,
            children: [
              AttendanceTab(
                api: widget.api,
                employeeName: displayName,
                employeeId: widget.employee?.id,
                defaultShift: widget.defaultShift,
              ),
              LeaveTab(api: widget.api),
              PayslipTab(
                api: widget.api,
                employee: widget.employee,
              ),
              ProfileTab(
                api: widget.api,
                user: widget.user,
                employee: widget.employee,
                onEmployeeUpdated: widget.onEmployeeUpdated,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < _tabs.length; i++)
                      Expanded(
                        child: _BottomNavTile(
                          item: _tabs[i],
                          selected: _tabIndex == i,
                          onTap: () => _selectTab(i),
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
  }
}

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class _BottomNavTile extends StatelessWidget {
  const _BottomNavTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? AppColors.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: Icon(
                  selected ? item.activeIcon : item.icon,
                  size: 21,
                  color: selected ? AppColors.primary : AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.primaryDark : AppColors.inkMuted,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmoothTabStack extends StatelessWidget {
  const _SmoothTabStack({
    required this.activeIndex,
    required this.previousIndex,
    required this.slideDirection,
    required this.progress,
    required this.children,
  });

  final int activeIndex;
  final int previousIndex;
  final int slideDirection;
  final Animation<double> progress;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final t = progress.value;
        final isTransitioning = t < 1.0 && previousIndex != activeIndex;

        return Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < children.length; i++)
              _buildTabChild(
                index: i,
                isActive: i == activeIndex,
                isExiting: isTransitioning && i == previousIndex,
                t: t,
              ),
          ],
        );
      },
    );
  }

  Widget _buildTabChild({
    required int index,
    required bool isActive,
    required bool isExiting,
    required double t,
  }) {
    final visible = isActive || isExiting;
    final double opacity;
    final double dx;

    if (isActive) {
      opacity = t;
      dx = (1.0 - t) * 14.0 * slideDirection;
    } else if (isExiting) {
      opacity = 1.0 - t;
      dx = -t * 14.0 * slideDirection;
    } else {
      opacity = 0.0;
      dx = 0.0;
    }

    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: isActive,
        child: IgnorePointer(
          ignoring: !isActive,
          child: RepaintBoundary(
            child: Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(dx, 0),
                child: children[index],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
