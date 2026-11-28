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
    required this.onEmployeeUpdated,
    required this.onLogout,
  });

  final HrisApiClient api;
  final UserProfile user;
  final EmployeeProfile? employee;
  final void Function(EmployeeProfile updated) onEmployeeUpdated;
  final VoidCallback onLogout;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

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
        title: const Text('Keluar Akun?'),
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
        preferredSize: const Size.fromHeight(70),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.border)),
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
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, AppColors.accentBlue],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _initials(displayName),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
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
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Keluar',
                        onPressed: _confirmLogout,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.roseSoft,
                          foregroundColor: AppColors.rose,
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 19),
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
          child: IndexedStack(
            index: _tabIndex,
            children: [
              AttendanceTab(
                api: widget.api,
                employeeName: displayName,
              ),
              LeaveTab(api: widget.api),
              PayslipTab(api: widget.api),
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
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.primarySoft,
              elevation: 0,
              height: 68,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.access_time_outlined),
                  selectedIcon: Icon(
                    Icons.access_time_filled,
                    color: AppColors.primary,
                  ),
                  label: 'Absensi',
                ),
                NavigationDestination(
                  icon: Icon(Icons.flight_takeoff_outlined),
                  selectedIcon: Icon(
                    Icons.flight_takeoff_rounded,
                    color: AppColors.primary,
                  ),
                  label: 'Cuti',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(
                    Icons.receipt_long_rounded,
                    color: AppColors.primary,
                  ),
                  label: 'Slip Gaji',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(
                    Icons.person_rounded,
                    color: AppColors.primary,
                  ),
                  label: 'Profil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
