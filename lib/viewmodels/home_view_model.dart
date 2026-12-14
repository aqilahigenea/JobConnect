import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../data/job_repository.dart';
import '../data/notifikasi_repository.dart';
import '../data/preferensi_repository.dart';
import '../domain/use_cases/check_deadline_reminders_use_case.dart';
import '../models/job.dart';
import '../models/notifikasi.dart';
import '../models/preferensi.dart';

enum ViewStatus { loading, success, error }

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    JobRepository? repository,
    PreferensiRepository? preferensiRepository,
    NotifikasiRepository? notifikasiRepository,
    AuthRepository? authRepository,
    CheckDeadlineRemindersUseCase? checkDeadlineUseCase,
    this.onJobsLoaded,
    this.simulateError = false,
  })  : _repository = repository ?? JobRepository(),
        _preferensiRepo = preferensiRepository ?? PreferensiRepository(),
        _notifikasiRepo = notifikasiRepository ?? NotifikasiRepository(),
        _authRepo = authRepository ?? AuthRepository(),
        _checkDeadlineUseCase =
            checkDeadlineUseCase ?? CheckDeadlineRemindersUseCase();

  final JobRepository _repository;
  final PreferensiRepository _preferensiRepo;
  final NotifikasiRepository _notifikasiRepo;
  final AuthRepository _authRepo;
  final CheckDeadlineRemindersUseCase _checkDeadlineUseCase;

  final void Function(List<Job> jobs)? onJobsLoaded;

  final bool simulateError;

  ViewStatus _status = ViewStatus.loading;
  List<Job> _jobs = [];
  String _errorMessage = '';
  String _searchQuery = '';
  String _selectedFilter = 'Semua';
  String _selectedField = 'Semua';
  Preferensi? _preferensi;
  bool _disposed = false;

  ViewStatus get status => _status;
  Preferensi? get preferensi => _preferensi;
  bool get punyaPreferensi => _preferensi != null && !_preferensi!.isEmpty;
  List<Job> get jobs => _jobs;
  String get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String get selectedFilter => _selectedFilter;
  String get selectedField => _selectedField;

  String get currentUserId => _authRepo.currentUserId;
  bool get isApiAuthenticated => _authRepo.isApiAuthenticated;
  String get displayName => _authRepo.displayName;
  String get displayInitial => _authRepo.displayInitial;
  bool get lastLoadFromCache => JobRepository.lastLoadFromCache;

  ValueListenable<List<NotifikasiItem>> get notifikasiNotifier =>
      _notifikasiRepo.notifikasiNotifier;
  Stream<NotifikasiItem> get onNotifikasiBaru =>
      _notifikasiRepo.onNotifikasiBaru;

  List<NotifikasiItem> getNotifikasi() =>
      _notifikasiRepo.getNotifikasi(_authRepo.currentUserId);

  int getUnreadCount() =>
      _notifikasiRepo.getUnreadCount(_authRepo.currentUserId);

  void tandaiDibaca(String id) => _notifikasiRepo.tandaiDibaca(id);

  void tandaiSemuaDibaca() =>
      _notifikasiRepo.tandaiSemuaDibaca(_authRepo.currentUserId);

  void simulasiPengingatBatasAkhir(Job job) {
    _checkDeadlineUseCase.simulate(
      userId: _authRepo.currentUserId,
      job: job,
    );
  }

  Future<Job?> findJobByIdOrFetch(String jobId) async {
    Job? job = _repository.findById(jobId);
    if (job == null && _authRepo.isApiAuthenticated) {
      try {
        job = await _repository.fetchJobDetail(jobId);
      } catch (_) {}
    }
    return job;
  }

  List<Job> get filteredJobs => _repository.filterJobs(
        source: _jobs,
        query: _searchQuery,
        typeFilter: _selectedFilter,
        fieldFilter: _selectedField,
      );

  List<String> get fieldOptions {
    final names = <String>{};
    for (final j in _jobs) {
      final f = j.field;
      if (f != null && f.isNotEmpty) names.add(f);
    }
    return ['Semua', ...(names.toList()..sort())];
  }

  Future<void> loadPreferensi() async {
    try {
      _preferensi = await _preferensiRepo.getPreferensi();
    } catch (_) {
      _preferensi = null;
    }
    if (!_disposed) notifyListeners();
  }

  List<MapEntry<Job, int>> get preferredJobs {
    final p = _preferensi;
    if (p == null || p.isEmpty) return const [];
    final hasil = <MapEntry<Job, int>>[];
    for (final j in _jobs) {
      var skor = 0;
      if (p.jenisPekerjaan.any((x) => _sama(x, j.type))) skor += 50;
      final bidang = j.field;
      if (bidang != null && p.bidangMinat.any((x) => _sama(x, bidang))) {
        skor += 50;
      }
      if (skor > 0) hasil.add(MapEntry(j, skor));
    }
    hasil.sort((a, b) => b.value.compareTo(a.value));
    return hasil.take(3).toList();
  }

  bool _sama(String a, String b) {
    final x = a.toLowerCase();
    final y = b.toLowerCase();
    return x.contains(y) || y.contains(x);
  }

  Future<void> loadJobs() async {
    if (_status != ViewStatus.loading) {
      _status = ViewStatus.loading;
      notifyListeners();
    }
    try {
      final result = await _repository.fetchJobs(simulateError: simulateError);
      if (_disposed) return;
      _jobs = result;
      _status = ViewStatus.success;
      notifyListeners();
      await loadPreferensi();
      if (_disposed) return;
      _checkDeadlineUseCase.execute(
        userId: _authRepo.currentUserId,
        semuaLowongan: result,
      );
      onJobsLoaded?.call(result);
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _status = ViewStatus.error;
      notifyListeners();
    }
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void setTypeFilter(String value) {
    _selectedFilter = value;
    notifyListeners();
  }

  void setFieldFilter(String value) {
    _selectedField = value;
    notifyListeners();
  }

  void clearCategoryFilters() {
    _selectedFilter = 'Semua';
    _selectedField = 'Semua';
    notifyListeners();
  }

  void resetAll() {
    _searchQuery = '';
    _selectedFilter = 'Semua';
    _selectedField = 'Semua';
    notifyListeners();
  }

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
