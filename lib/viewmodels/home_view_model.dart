import 'package:flutter/foundation.dart';

import '../data/job_repository.dart';
import '../models/job.dart';

/// Status tampilan daftar lowongan.
enum ViewStatus { loading, success, error }

/// ViewModel layar Home: memegang state UI (daftar, status, pencarian, filter)
/// dan logika pemuatan data. Layar hanya menampilkan state ini dan meneruskan
/// event pengguna ke method di sini.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    JobRepository? repository,
    this.onJobsLoaded,
    this.simulateError = false,
  }) : _repository = repository ?? JobRepository();

  final JobRepository _repository;

  /// Dipanggil setelah lowongan berhasil dimuat (mis. evaluasi pengingat).
  final void Function(List<Job> jobs)? onJobsLoaded;

  /// true -> pemuatan sengaja gagal untuk menguji error state.
  final bool simulateError;

  ViewStatus _status = ViewStatus.loading;
  List<Job> _jobs = [];
  String _errorMessage = '';
  String _searchQuery = '';
  String _selectedFilter = 'Semua';
  String _selectedField = 'Semua';
  bool _disposed = false;

  ViewStatus get status => _status;
  List<Job> get jobs => _jobs;
  String get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String get selectedFilter => _selectedFilter;
  String get selectedField => _selectedField;

  /// Lowongan setelah pencarian + filter jenis + filter bidang diterapkan.
  List<Job> get filteredJobs => _repository.filterJobs(
        source: _jobs,
        query: _searchQuery,
        typeFilter: _selectedFilter,
        fieldFilter: _selectedField,
      );

  /// Daftar bidang yang tersedia, diambil dari data lowongan yang dimuat.
  List<String> get fieldOptions {
    final names = <String>{};
    for (final j in _jobs) {
      final f = j.field;
      if (f != null && f.isNotEmpty) names.add(f);
    }
    return ['Semua', ...(names.toList()..sort())];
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

  /// Kembalikan filter jenis & bidang ke "Semua" (pencarian tetap).
  void clearCategoryFilters() {
    _selectedFilter = 'Semua';
    _selectedField = 'Semua';
    notifyListeners();
  }

  /// Kosongkan pencarian dan semua filter.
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
