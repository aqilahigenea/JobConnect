import 'dart:async';
import 'dart:io';

import '../models/preferensi.dart';
import '../services/api_service.dart';
import 'local/preferensi_cache.dart';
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
/// Saat offline, data dibaca dari salinan lokal [PreferensiCache].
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

  static const String _pesanOffline =
      'Tidak ada koneksi. Perubahan belum tersimpan.';

  // Label pilihan jenis pekerjaan di UI -> nama di tabel job_types.
  // Bidang minat sudah sama persis (lihat migrasi 003).
  static const Map<String, String> _jobTypeLabelToDb = {
    'Magang (Internship)': 'Magang',
    'Part-time (Paruh Waktu)': 'Part-time',
    'Freelance (Proyek Lepas)': 'Freelance',
  };

  /// FR-12 (Read): ambil preferensi dari server. Jika jaringan gagal,
  /// pakai salinan lokal milik user yang sedang login.
  Future<Preferensi?> getPreferensi({bool simulateDelay = false}) async {
    if (simulateDelay) {
      await Future.delayed(const Duration(milliseconds: 300));
    }
    final token = UserSession().token;
    if (token == null || token.isEmpty) return _preferensi;
    final userId = UserSession().currentUserId;

    try {
      final data = await _api.getPreferences(token);
      final raw = data['preferences'];
      if (raw is Map<String, dynamic>) {
        await PreferensiCache.simpan(userId, raw);
      }
      _preferensi = _fromApi(raw);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _preferensi = null; // belum pernah diatur
        await PreferensiCache.clearUser(userId);
      } else if (_gagalJaringan(e)) {
        _preferensi = await _bacaCache(userId);
      } else {
        throw PreferensiException(e.message);
      }
    } catch (e) {
      if (_gagalJaringan(e)) {
        _preferensi = await _bacaCache(userId);
      } else {
        rethrow;
      }
    }
    return _preferensi;
  }

  /// Cek apakah sudah ada preferensi tersimpan.
  bool get hasPreferensi => _preferensi != null && !_preferensi!.isEmpty;

  /// FR-11 (Create) dan FR-13 (Update): simpan preferensi ke server.
  /// Membuat data baru jika belum ada, selain itu memperbarui data yang ada.
  /// Saat offline, perubahan ditolak (tidak diantrekan).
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

    try {
      // Pastikan tahu apakah preferensi sudah ada di server.
      if (_preferensi == null) {
        await getPreferensi();
      }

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

      final raw = data['preferences'];
      if (raw is Map<String, dynamic>) {
        await PreferensiCache.simpan(UserSession().currentUserId, raw);
      }
      final baru = _fromApi(raw);
      _preferensi = baru;
      return baru;
    } on ApiException catch (e) {
      if (_gagalJaringan(e)) throw const PreferensiException(_pesanOffline);
      throw PreferensiException(e.message);
    } catch (e) {
      if (_gagalJaringan(e)) throw const PreferensiException(_pesanOffline);
      rethrow;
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
  /// Saat offline, penghapusan ditolak (tidak diantrekan).
  Future<void> hapusPreferensi() async {
    final token = _requireToken();
    final userId = UserSession().currentUserId;
    try {
      await _api.deletePreferences(token);
    } on ApiException catch (e) {
      // 404 = memang belum ada preferensi, anggap sudah terhapus
      if (e.statusCode != 404) {
        if (_gagalJaringan(e)) throw const PreferensiException(_pesanOffline);
        throw PreferensiException(e.message);
      }
    } catch (e) {
      if (_gagalJaringan(e)) throw const PreferensiException(_pesanOffline);
      rethrow;
    }
    _preferensi = null;
    await PreferensiCache.clearUser(userId);
  }

  /// Dipanggil saat logout agar data pengguna sebelumnya tidak terbawa.
  /// Penghapusan salinan lokal dijalankan tanpa menunggu (fire-and-forget)
  /// karena dipanggil dari _logout yang bersifat sinkron.
  /// Dipanggil saat logout. Cache user dihapus dulu (ditunggu), baru sesi
  /// dihapus oleh UserSession().logout(), sehingga currentUserId masih valid.
  Future<void> clearCache() async {
    _preferensi = null;
    await PreferensiCache.clearUser(UserSession().currentUserId);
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

  /// Gagal karena jaringan (bukan karena server menolak request).
  bool _gagalJaringan(Object e) {
    if (e is SocketException || e is TimeoutException) return true;
    if (e is ApiException) return e.statusCode == null || e.statusCode == 0;
    return false;
  }

  /// Baca salinan lokal. Jika tidak ada, lempar error yang jelas.
  Future<Preferensi> _bacaCache(String userId) async {
    final raw = await PreferensiCache.baca(userId);
    if (raw == null) {
      throw const PreferensiException(
        'Tidak ada koneksi dan belum ada data preferensi tersimpan.',
      );
    }
    return _fromApi(raw);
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