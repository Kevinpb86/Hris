import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class DeviceLocation {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final int accuracyMeters;
}

class LocationService {
  static const double _earthRadiusMeters = 6371000.0;

  static int calculateDistanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const toRad = math.pi / 180.0;
    final dLat = (lat2 - lat1) * toRad;
    final dLng = (lng2 - lng1) * toRad;
    final rLat1 = lat1 * toRad;
    final rLat2 = lat2 * toRad;

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) *
            math.cos(rLat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return (_earthRadiusMeters * c).round();
  }

  static String formatDistance(int meters) {
    if (meters < 1000) {
      return '$meters m';
    }
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  static Future<DeviceLocation> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Layanan GPS HP nonaktif. Aktifkan GPS terlebih dahulu.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw Exception('Izin lokasi ditolak. Izinkan akses lokasi untuk absen.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Izin lokasi diblokir permanen. Buka Pengaturan aplikasi untuk mengizinkan lokasi.',
      );
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );

    if (!kIsWeb && pos.isMocked) {
      throw Exception(
        'Fake GPS / Mock Location terdeteksi. Matikan aplikasi lokasi palsu untuk absen.',
      );
    }

    return DeviceLocation(
      latitude: double.parse(pos.latitude.toStringAsFixed(7)),
      longitude: double.parse(pos.longitude.toStringAsFixed(7)),
      accuracyMeters: pos.accuracy.round(),
    );
  }
}
