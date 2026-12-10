import '../models/preferensi.dart';
import '../services/api_service.dart';
import 'user_session.dart';

/// Exception khusus untuk kegagalan pengelolaan preferensi pengguna.
class PreferensiException implements Exception {
  final String message;
  const PreferensiException(this.message);

  @override
  String toString() => message;
}

/// Data layer untuk Preferensi Pengguna (Modul 3).
/// Sumber kebenaran adalah JobConnect API (tabel `preferences`,
/// `preference_types`, `preference_fields`). [_preferensi] hanya salinan
/// hasil server agar layar bisa membaca data secara sinkron.
class PreferensiRepository {
  static final PreferensiRepository _instance =
      PreferensiRepository._internal();
  factory PreferensiRepository() => _instance;
  PreferensiRepository._internal();

  final ApiService _api = ApiService();
  Preferensi? _preferensi;

  // Nilai tampilan default (tidak lagi dipakai untuk menyimpan ke server).
  static const String defaultUserId = '2411521005';
  static const String defaultNama = 'Madani Fitri Nur Hidayati';
  static const String defaultProdi = 'Sistem Informasi';

  // Label pilihan jenis pekerjaan di UI -> nama di tabel job_types.
  // Bidang minat sudah sama persis (lihat migrasi 003).
  static const Map<String, String> _jobTypeLabelToDb = {
    'Magang (Internship)': 'Magang',
    'Part-time (Paruh Waktu)': 'Part-time',
    'Freelance (Proyek Lepas)': 'Freelance',
  };

  /// FR-12 (Read): ambil preferensi tersimpan dari server.
  Future<Preferensi?> getPreferensi({bool simulateDelay = false}) async {
    if (simulateDelay) {
      await Future.delayed(const Duration(milliseconds: 300));
    }
    final token = UserSession().token;
    if (token == null || token.isEmpty) return _preferensi;

    try {
      final data = await _api.getPreferences(token);
      _preferensi = _fromApi(data['preferences']);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _preferensi = null; // belum pernah diatur
      } else {
        throw PreferensiException(e.message);
      }
    }
    return _preferensi;
  }

  /// Cek apakah sudah ada preferensi tersimpan.
  bool get hasPreferensi => _preferensi != null && !_preferensi!.isEmpty;

  /// FR-11 (Create) dan FR-13 (Update): simpan preferensi ke server.
  /// Membuat data baru jika belum ada, selain itu memperbarui data yang ada.
  Future<Preferensi> simpanPreferensi({
    required List<String> jenisPekerjaan,
    required List<String> bidangMinat,
    String userId = defaultUserId,
    String namaPengguna = defaultNama,
    String programStudi = defaultProdi,
  }) async {
    if (jenisPekerjaan.isEmpty) {
      throw const PreferensiException('Pilih minimal 1 jenis pekerjaan.');
    }
    if (bidangMinat.isEmpty) {
      throw const PreferensiException('Pilih minimal 1 bidang yang diminati.');
    }
    if (bidangMinat.length > 5) {
      throw const PreferensiException('Pilih maksimal 5 bidang minat.');
    }

    final token = _requireToken();

    // Pastikan tahu apakah preferensi sudah ada di server.
    if (_preferensi == null) {
      await getPreferensi();
    }

    try {
      final kategori = await _api.getCategories(token);
      final jobTypeIds = _idsByName(
        kategori['job_types'],
        jenisPekerjaan.map((label) => _jobTypeLabelToDb[label] ?? label),
      );
      final fieldIds = _idsByName(kategori['fields'], bidangMinat);

      final Map<String, dynamic> data = _preferensi == null
          ? await _api.createPreferences(
              token,
              jobTypeIds: jobTypeIds,
              fieldIds: fieldIds,
            )
          : await _api.updatePreferences(
              token,
              jobTypeIds: jobTypeIds,
              fieldIds: fieldIds,
            );

      final baru = _fromApi(data['preferences']);
      _preferensi = baru;
      return baru;
    } on ApiException catch (e) {
      throw PreferensiException(e.message);
    }
  }

  /// FR-13 (Update): perbarui preferensi yang sudah ada.
  Future<Preferensi> ubahPreferensi({
    required List<String> jenisPekerjaan,
    required List<String> bidangMinat,
  }) async {
    return simpanPreferensi(
      jenisPekerjaan: jenisPekerjaan,
      bidangMinat: bidangMinat,
    );
  }

  /// FR-14 (Delete): hapus / reset preferensi tersimpan di server.
  Future<void> hapusPreferensi() async {
    final token = _requireToken();
    try {
      await _api.deletePreferences(token);
    } on ApiException catch (e) {
      // 404 = memang belum ada preferensi, anggap sudah terhapus
      if (e.statusCode != 404) throw PreferensiException(e.message);
    }
    _preferensi = null;
  }

  /// Dipanggil saat logout agar data pengguna sebelumnya tidak terbawa.
  void clearCache() {
    _preferensi = null;
  }

  // ---------------------------------------------------------------------------
  // Helper internal
  // ---------------------------------------------------------------------------

  String _requireToken() {
    final token = UserSession().token;
    if (token == null || token.isEmpty) {
      throw const PreferensiException('Sesi login berakhir. Silakan login ulang.');
    }
    return token;
  }

  /// Ubah daftar nama menjadi daftar ID dari hasil /categories.
  List<int> _idsByName(Object? raw, Iterable<String> names) {
    final items = raw is List
        ? raw.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    final ids = <int>[];
    for (final name in names) {
      final match = items.where((m) => m['nama'] == name);
      if (match.isEmpty) {
        throw PreferensiException('Pilihan "$name" belum tersedia di server.');
      }
      ids.add((match.first['id'] as num).toInt());
    }
    return ids;
  }

  String _labelFromDbJobType(String nama) {
    for (final entry in _jobTypeLabelToDb.entries) {
      if (entry.value == nama) return entry.key;
    }
    return nama;
  }

  /// Map objek preferensi dari API ke model Preferensi.
  Preferensi _fromApi(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      throw const PreferensiException('Respons preferensi tidak valid.');
    }
    final jobTypes = (raw['job_types'] as List?) ?? const [];
    final fields = (raw['fields'] as List?) ?? const [];

    return Preferensi(
      userId: UserSession().currentUserId,
      namaPengguna: UserSession().fullName,
      programStudi: defaultProdi,
      jenisPekerjaan: jobTypes
          .whereType<Map>()
          .map((m) => _labelFromDbJobType((m['nama'] ?? '').toString()))
          .toList(),
      bidangMinat: fields
          .whereType<Map>()
          .map((m) => (m['nama'] ?? '').toString())
          .toList(),
      updatedAt: DateTime.tryParse(raw['updated_at']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
    );
  }
}
