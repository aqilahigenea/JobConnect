import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationStatus {
  success,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

class LocationResult {
  final LatLng? position;
  final LocationStatus status;
  final String? message;

  const LocationResult({
    this.position,
    required this.status,
    this.message,
  });

  bool get isSuccess => status == LocationStatus.success && position != null;
}

/// Service untuk mengambil posisi GPS pengguna saat ini secara aman.
class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  Future<LocationResult> Function()? _testProvider;

  /// Override provider lokasi untuk keperluan unit/widget testing.
  void setTestProvider(Future<LocationResult> Function()? provider) {
    _testProvider = provider;
  }

  Future<LocationResult> getCurrentPosition() async {
    if (_testProvider != null) {
      return _testProvider!();
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          status: LocationStatus.serviceDisabled,
          message:
              'Layanan lokasi (GPS) nonaktif. Aktifkan GPS untuk melihat posisi Anda.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationResult(
            status: LocationStatus.permissionDenied,
            message:
                'Izin lokasi ditolak. Izinkan akses lokasi untuk menampilkan peta & rute.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          status: LocationStatus.permissionDeniedForever,
          message:
              'Izin lokasi ditolak permanen. Buka Pengaturan Aplikasi untuk mengizinkannya.',
        );
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) {
        return const LocationResult(
          status: LocationStatus.error,
          message: 'Gagal mendapatkan koordinat GPS saat ini.',
        );
      }

      return LocationResult(
        position: LatLng(pos.latitude, pos.longitude),
        status: LocationStatus.success,
      );
    } catch (_) {
      return const LocationResult(
        status: LocationStatus.error,
        message: 'Tidak dapat mengakses GPS perangkat saat ini.',
      );
    }
  }

  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
