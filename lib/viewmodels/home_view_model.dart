import 'package:flutter/foundation.dart';

import '../data/job_repository.dart';
import '../data/preferensi_repository.dart';
import '../models/job.dart';
import '../models/preferensi.dart';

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

  /// Ambil preferensi pengguna untuk menghitung kecocokan lowongan.
  Future<void> loadPreferensi() async {
    try {
      _preferensi = await PreferensiRepository().getPreferensi();
    } catch (_) {
      _preferensi = null;
    }
    if (!_disposed) notifyListeners();
  }

  /// Lowongan yang cocok dengan preferensi pengguna, beserta skornya (0-100).
  /// Jenis pekerjaan menyumbang 50 poin, bidang minat 50 poin.
  /// Lowongan dengan skor 0 tidak ditampilkan. Maksimal tiga lowongan.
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

  /// Dua teks dianggap sama jika salah satu memuat yang lain (tanpa huruf besar/kecil).
  /// Contoh: 'Part-time (Paruh Waktu)' cocok dengan 'Paruh Waktu'.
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
