import 'package:flutter/material.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/models/hris_models.dart';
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
  bool _bootstrapping = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final baseUrl = await ApiConfig.loadBaseUrl();
    final token = await ApiConfig.loadToken();
    final client = HrisApiClient(baseUrl: baseUrl, token: token);

    UserProfile? user;
    EmployeeProfile? emp;
    if (token != null && token.isNotEmpty) {
      try {
        final me = await client.getMe();
        user = me.user;
        emp = me.employee;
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
      _bootstrapping = false;
    });
  }

  Future<void> _logout() async {
    await ApiConfig.clearToken();
    _api?.token = null;
    if (!mounted) return;
    setState(() {
      _user = null;
      _employee = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HRIS Mobile',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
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
              ? LoginScreen(
                  api: _api!,
                  onAuthenticated: (session) {
                    setState(() {
                      _user = session.user;
                      _employee = session.employee;
                    });
                  },
                )
              : HomeShell(
                  api: _api!,
                  user: _user!,
                  employee: _employee,
                  onEmployeeUpdated: (updated) {
                    setState(() => _employee = updated);
                  },
                  onLogout: _logout,
                ),
    );
  }
}
