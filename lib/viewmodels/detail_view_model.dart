import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../data/auth_repository.dart';
import '../data/job_repository.dart';
import '../data/lowongan_dilihat_repository.dart';
import '../domain/use_cases/check_deadline_reminders_use_case.dart';
import '../models/job.dart';
import '../services/location_service.dart';
import '../services/route_service.dart';

class DetailViewModel extends ChangeNotifier {
  DetailViewModel({
    required Job initialJob,
    JobRepository? jobRepository,
    LowonganDilihatRepository? viewedRepository,
    AuthRepository? authRepository,
    CheckDeadlineRemindersUseCase? checkDeadlineUseCase,
    LocationService? locationService,
    RouteService? routeService,
  })  : _job = initialJob,
        _jobRepo = jobRepository ?? JobRepository(),
        _viewedRepo = viewedRepository ?? LowonganDilihatRepository(),
        _authRepo = authRepository ?? AuthRepository(),
        _checkDeadlineUseCase =
            checkDeadlineUseCase ?? CheckDeadlineRemindersUseCase(),
        _locationService = locationService ?? LocationService(),
        _routeService = routeService ?? RouteService();

  final JobRepository _jobRepo;
  final LowonganDilihatRepository _viewedRepo;
  final AuthRepository _authRepo;
  final CheckDeadlineRemindersUseCase _checkDeadlineUseCase;
  final LocationService _locationService;
  final RouteService _routeService;

  Job _job;
  LocationResult? _locationResult;
  RouteResult? _routeResult;
  bool _isLoadingLocation = false;
  bool _isLoadingRoute = false;
  bool _disposed = false;

  Job get job => _job;
  LocationResult? get locationResult => _locationResult;
  RouteResult? get routeResult => _routeResult;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get isLoadingRoute => _isLoadingRoute;

  void recordViewedAndCheckDeadline() {
    final userId = _authRepo.currentUserId;
    _viewedRepo.catatDilihat(userId: userId, jobId: _job.id);
    _checkDeadlineUseCase.execute(userId: userId, semuaLowongan: [_job]);
  }

  Future<void> loadFullDetail() async {
    if (!_authRepo.isApiAuthenticated) return;
    try {
      final detailed = await _jobRepo.fetchJobDetail(_job.id);
      if (detailed != null) {
        _job = detailed;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> loadLocationAndRoute({
    required LatLng workplaceCoords,
    required bool isRemote,
  }) async {
    _isLoadingLocation = true;
    _routeResult = null;
    notifyListeners();

    final result = await _locationService.getCurrentPosition();
    _locationResult = result;
    _isLoadingLocation = false;
    notifyListeners();

    if (result.isSuccess && !isRemote) {
      await loadRoute(origin: result.position!, destination: workplaceCoords);
    }
  }

  Future<void> loadRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    _isLoadingRoute = true;
    notifyListeners();

    final route = await _routeService.fetchRoute(
      origin: origin,
      destination: destination,
    );
    _routeResult = route;
    _isLoadingRoute = false;
    notifyListeners();
  }

  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  Future<void> openAppSettings() => _locationService.openAppSettings();

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
