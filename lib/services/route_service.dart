import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouteResult {
  final List<LatLng> points;
  final double straightLineMeters;
  final double? routeDistanceMeters;
  final double? durationSeconds;
  final bool isRoadRoute;
  final String? errorMessage;

  const RouteResult({
    required this.points,
    required this.straightLineMeters,
    this.routeDistanceMeters,
    this.durationSeconds,
    required this.isRoadRoute,
    this.errorMessage,
  });
}

class RouteService {
  static final RouteService _instance = RouteService._internal();
  factory RouteService() => _instance;
  RouteService._internal();

  static const Duration _timeout = Duration(seconds: 15);

  http.Client _client = http.Client();
  Future<RouteResult> Function(LatLng origin, LatLng destination)? _testProvider;

  void setClient(http.Client client) {
    _client = client;
  }

  void setTestProvider(
    Future<RouteResult> Function(LatLng origin, LatLng destination)? provider,
  ) {
    _testProvider = provider;
  }

  static double calculateStraightLineMeters(LatLng origin, LatLng destination) {
    return const Distance().as(LengthUnit.Meter, origin, destination);
  }

  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000.0).toStringAsFixed(1)} km';
  }

  static String formatDuration(double seconds) {
    final totalMinutes = (seconds / 60).round();
    if (totalMinutes < 1) return '1 mnt';
    if (totalMinutes < 60) return '$totalMinutes mnt';
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    return mins == 0 ? '$hours jam' : '$hours jam $mins mnt';
  }

  Future<RouteResult> fetchRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    if (_testProvider != null) {
      return _testProvider!(origin, destination);
    }

    final straightMeters = calculateStraightLineMeters(origin, destination);
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/'
      '${origin.longitude},${origin.latitude};'
      '${destination.longitude},${destination.latitude}'
      '?overview=full&geometries=geojson',
    );

    String? errorMessage;
    try {
      final response = await _client.get(url).timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final routes = decoded['routes'];
        if (routes is List && routes.isNotEmpty) {
          final firstRoute = routes.first as Map<String, dynamic>;
          final geometry = firstRoute['geometry'] as Map<String, dynamic>?;
          final coords = geometry?['coordinates'] as List?;

          if (coords != null && coords.isNotEmpty) {
            final points = coords
                .whereType<List>()
                .where((pair) => pair.length >= 2)
                .map(
                  (pair) => LatLng(
                    (pair[1] as num).toDouble(),
                    (pair[0] as num).toDouble(),
                  ),
                )
                .toList();

            if (points.length >= 2) {

              if (calculateStraightLineMeters(origin, points.first) > 1.0) {
                points.insert(0, origin);
              }
              if (calculateStraightLineMeters(points.last, destination) > 1.0) {
                points.add(destination);
              }
              final routeDist =
                  (firstRoute['distance'] as num?)?.toDouble();
              final routeDur =
                  (firstRoute['duration'] as num?)?.toDouble();
              return RouteResult(
                points: points,
                straightLineMeters: straightMeters,
                routeDistanceMeters: routeDist,
                durationSeconds: routeDur,
                isRoadRoute: true,
              );
            }
          }
        }
      }
    } on TimeoutException {
      errorMessage = 'Server rute terlalu lama merespons. Menampilkan jarak garis lurus.';
    } on SocketException {
      errorMessage = 'Tidak ada koneksi internet. Menampilkan jarak garis lurus.';
    } on http.ClientException {
      errorMessage = 'Gagal terhubung ke layanan rute. Menampilkan jarak garis lurus.';
    } catch (_) {
      errorMessage = 'Gagal memuat rute. Menampilkan jarak garis lurus.';
    }

    return RouteResult(
      points: [origin, destination],
      straightLineMeters: straightMeters,
      isRoadRoute: false,
      errorMessage: errorMessage,
    );
  }
}
