import 'package:flutter/material.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/company_profile_screen.dart';
import 'package:hris_mobile/screens/home_shell.dart';
import 'package:hris_mobile/screens/login_screen.dart';
import 'package:hris_mobile/services/hris_api.dart';
import 'package:hris_mobile/theme/app_theme.dart';

void main() {
  runApp(const HrisMobileApp());
}

class HrisMobileApp extends StatefulWidget {
  const HrisMobileApp({super.key});

  @override
  State<HrisMobileApp> createState() => _HrisMobileAppState();
}

class _HrisMobileAppState extends State<HrisMobileApp> {
  HrisApiClient? _api;
  UserProfile? _user;
  EmployeeProfile? _employee;
  ShiftInfo? _defaultShift;
  bool _bootstrapping = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await loadSavedThemeMode();
    final baseUrl = await ApiConfig.loadBaseUrl();
    final token = await ApiConfig.loadToken();
    final client = HrisApiClient(baseUrl: baseUrl, token: token);

    UserProfile? user;
    EmployeeProfile? emp;
    ShiftInfo? shift;
    if (token != null && token.isNotEmpty) {
      try {
        final me = await client.getMe();
        user = me.user;
        emp = me.employee;
        shift = me.defaultShift;
      } catch (_) {
        await ApiConfig.clearToken();
        client.token = null;
      }
    }

    if (!mounted) return;
    setState(() {
      _api = client;
      _user = user;
      _employee = emp;
      _defaultShift = shift;
      _bootstrapping = false;
    });
  }

  Future<void> _logout() async {
    final api = _api;
    if (api != null && api.token != null && api.token!.isNotEmpty) {
      await api.logout().catchError((_) {});
    }
    await ApiConfig.clearToken();
    api?.token = null;
    if (!mounted) return;
    setState(() {
      _user = null;
      _employee = null;
      _defaultShift = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeModeNotifier,
      builder: (context, mode, _) => MaterialApp(
        title: 'HRIS Mobile',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: _bootstrapping || _api == null
          ? const Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 14),
                    Text(
                      'Memuat HRIS Mobile...',
                      style: TextStyle(
                        color: AppColors.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : _user == null
          ? _UnauthenticatedFlow(
              api: _api!,
              onAuthenticated: (session) {
                setState(() {
                  _user = session.user;
                  _employee = session.employee;
                  _defaultShift = session.defaultShift;
                });
              },
            )
          : HomeShell(
              api: _api!,
              user: _user!,
              employee: _employee,
              defaultShift: _defaultShift,
              onEmployeeUpdated: (updated) {
                setState(() {
                  _employee = updated;
                  if (_user != null && updated.email.isNotEmpty) {
                    _user = _user!.copyWith(email: updated.email);
                  }
                });
              },
              onLogout: _logout,
            ),
      ),
    );
  }
}

class _UnauthenticatedFlow extends StatelessWidget {
  const _UnauthenticatedFlow({
    required this.api,
    required this.onAuthenticated,
  });

  final HrisApiClient api;
  final void Function(AuthSession session) onAuthenticated;

  Route<void> _buildLoginRoute() {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      barrierColor: const Color(0x7A060E24),
      pageBuilder: (routeContext, animation, secondaryAnimation) => LoginScreen(
        api: api,
        onBack: () => Navigator.of(routeContext).pop(),
        onAuthenticated: onAuthenticated,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1.0),
            end: Offset.zero,
          ).animate(curved),
          child: RepaintBoundary(child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Navigator(
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        pageBuilder: (ctx, animation, secondaryAnimation) =>
            CompanyProfileScreen(
              api: api,
              onEmployeeLoginPressed: () {
                Navigator.of(ctx).push(_buildLoginRoute());
              },
            ),
        transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
          final secondaryCurved = CurvedAnimation(
            parent: secondaryAnimation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(0, -0.05),
            ).animate(secondaryCurved),
            child: RepaintBoundary(child: child),
          );
        },
      ),
    );
  }
}
