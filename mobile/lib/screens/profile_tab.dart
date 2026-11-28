import 'package:flutter/material.dart';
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
      setState(() => _feedback = 'Password berhasil diperbarui.');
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

  @override
  Widget build(BuildContext context) {
    final emp = widget.employee;

    return RefreshIndicator(
      onRefresh: _loadInfo,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          if (_feedback != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isError ? AppColors.roseSoft : AppColors.emeraldSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                _feedback!,
                style: TextStyle(
                  fontSize: 13,
                  color: _isError ? AppColors.rose : AppColors.emerald,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

          ModernCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Biodata & Kepegawaian',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 12),
                _InfoRow('Kode Karyawan', emp?.employeeCode ?? '-'),
                _InfoRow('Email', emp?.email ?? widget.user.email),
                _InfoRow('Departemen', emp?.departmentName ?? '-'),
                _InfoRow('Jabatan', emp?.positionTitle ?? '-'),
                _InfoRow('Atasan Langsung', emp?.managerName ?? '-'),
                _InfoRow('Status', emp?.employmentStatus ?? '-'),
                _InfoRow(
                  'Rekening Payroll',
                  emp?.bankName != null
                      ? '${emp!.bankName} · ${emp.bankAccountNumber ?? ''}'
                      : '-',
                ),
                _InfoRow('NPWP', emp?.npwp ?? '-'),
                _InfoRow('BPJS Kesehatan', emp?.bpjsKesehatanNo ?? '-'),
                _InfoRow('BPJS TK', emp?.bpjsKetenagakerjaanNo ?? '-'),
              ],
            ),
          ),

          const SizedBox(height: 14),

          ModernCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Perbarui Nomor HP',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nomor Telepon',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _saving ? null : _savePhone,
                  child: const Text('Simpan Nomor HP'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          ModernCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ganti Password Akun',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _oldPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password Saat Ini',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _newPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password Baru (min. 8 karakter)',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _changePassword,
                  child: const Text('Ubah Password'),
                ),
              ],
            ),
          ),

          if (_announcements.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'Pengumuman Perusahaan',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 10),
            ..._announcements.map(
              (a) => ModernCard(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      a.content,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (_holidays.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Kalender Hari Libur',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 10),
            ModernCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: _holidays
                    .map(
                      (h) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                h.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Text(
                              h.holidayDate.split('T').first,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
