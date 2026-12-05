import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class OfflineAttendanceItem {
  const OfflineAttendanceItem({
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.queuedAtIso,
  });

  final String type; // 'clock_in' | 'clock_out'
  final double latitude;
  final double longitude;
  final String queuedAtIso;

  Map<String, dynamic> toJson() => {
    'type': type,
    'latitude': latitude,
    'longitude': longitude,
    'queued_at': queuedAtIso,
  };

  factory OfflineAttendanceItem.fromJson(Map<String, dynamic> json) {
    return OfflineAttendanceItem(
      type: json['type']?.toString() ?? 'clock_in',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      queuedAtIso: json['queued_at']?.toString() ?? '',
    );
  }
}

class OfflineAttendanceQueue {
  static const _queueKey = 'hris_offline_attendance_queue';

  static Future<List<OfflineAttendanceItem>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queueKey);
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => OfflineAttendanceItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> enqueue(OfflineAttendanceItem item) async {
    final items = await loadAll();
    items.add(item);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _queueKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> saveAll(List<OfflineAttendanceItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    if (items.isEmpty) {
      await prefs.remove(_queueKey);
    } else {
      await prefs.setString(
        _queueKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    }
  }
}
