import 'dart:async';
import 'dart:io';

import '../models/preferensi.dart';
import '../services/api_service.dart';
import 'local/preferensi_cache.dart';
import 'user_session.dart';

class PreferensiException implements Exception {
  final String message;
  const PreferensiException(this.message);

  @override
  String toString() => message;
}

class PreferensiRepository {
  static final PreferensiRepository _instance =
      PreferensiRepository._internal();
  factory PreferensiRepository() => _instance;
  PreferensiRepository._internal();

  final ApiService _api = ApiService();
  Preferensi? _preferensi;

  static const String defaultUserId = '2411521005';
  static const String defaultNama = 'Madani Fitri Nur Hidayati';
  static const String defaultProdi = 'Sistem Informasi';

  static const String _pesanOffline =
      'Tidak ada koneksi. Perubahan belum tersimpan.';

  static const Map<String, String> _jobTypeLabelToDb = {
    'Magang (Internship)': 'Magang',
    'Part-time (Paruh Waktu)': 'Part-time',
    'Freelance (Proyek Lepas)': 'Freelance',
  };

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
        _preferensi = null;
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

  bool get hasPreferensi => _preferensi != null && !_preferensi!.isEmpty;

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

  Future<Preferensi> ubahPreferensi({
    required List<String> jenisPekerjaan,
    required List<String> bidangMinat,
  }) async {
    return simpanPreferensi(
      jenisPekerjaan: jenisPekerjaan,
      bidangMinat: bidangMinat,
    );
  }

  Future<void> hapusPreferensi() async {
    final token = _requireToken();
    final userId = UserSession().currentUserId;
    try {
      await _api.deletePreferences(token);
    } on ApiException catch (e) {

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

  Future<void> clearCache() async {
    _preferensi = null;
    await PreferensiCache.clearUser(UserSession().currentUserId);
  }

  String _requireToken() {
    final token = UserSession().token;
    if (token == null || token.isEmpty) {
      throw const PreferensiException('Sesi login berakhir. Silakan login ulang.');
    }
    return token;
  }

  bool _gagalJaringan(Object e) {
    if (e is SocketException) return true;
    if (e is ApiException) return e.statusCode == 0;
    return false;
  }

  Future<Preferensi> _bacaCache(String userId) async {
    final raw = await PreferensiCache.baca(userId);
    if (raw == null) {
      throw const PreferensiException(
        'Tidak ada koneksi dan belum ada data preferensi tersimpan.',
      );
    }
    return _fromApi(raw);
  }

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