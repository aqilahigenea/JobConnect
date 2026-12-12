import '../models/cv_document.dart';
import '../models/job.dart';
import '../models/lamaran.dart';
import '../services/api_service.dart';
import 'db_helper.dart';
import 'user_session.dart';

/// Exception khusus untuk kegagalan mengelola lamaran
/// (sama polanya dengan AuthException di modul).
class LamaranException implements Exception {
  final String message;
  const LamaranException(this.message);

  @override
  String toString() => message;
}

/// Data layer lamaran (Modul 2). Sumber kebenaran adalah JobConnect API
/// (tabel `applications` di TiDB). [_cache] hanya salinan hasil server agar
/// layar bisa membaca data secara sinkron (findById / findByJobId).
class LamaranRepository {
  static final List<Lamaran> _cache = [];

  /// true jika daftar lamaran terakhir berasal dari SQLite (perangkat offline).
  static bool lastLoadFromCache = false;

  final ApiService _api = ApiService();

  /// Dipanggil saat logout agar data pengguna sebelumnya tidak terbawa.
  static void clearCache() => _cache.clear();

  /// Cari lamaran yang sudah pernah dikirim untuk lowongan tertentu.
  Lamaran? findByJobId(String jobId) {
    for (final l in _cache) {
      if (l.jobId == jobId) return l;
    }
    return null;
  }

  /// Ambil 1 lamaran dari cache berdasarkan id (null jika tidak ada).
  Lamaran? findById(String id) {
    for (final l in _cache) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// FR-06 (Create): kirim lamaran baru beserta CV ke server.
  /// [simulateError] = true -> melempar exception untuk menguji error state.
  Future<Lamaran> submit({
    required Job job,
    required String namaPelamar,
    required String email,
    required String noHp,
    required String pesan,
    required CvDocument cv,
    CvDocument? dokumenTambahan,
    bool simulateError = false,
  }) async {
    if (simulateError) {
      throw Exception('Gagal terhubung ke server. Periksa koneksi internet.');
    }
    if (findByJobId(job.id) != null) {
      throw const LamaranException('Kamu sudah melamar lowongan ini.');
    }

    final cvBytes = cv.bytes;
    if (cvBytes == null) {
      throw const LamaranException('Berkas CV tidak terbaca. Pilih ulang berkas.');
    }
    final token = _requireToken();
    final extraBytes = dokumenTambahan?.bytes;

    final json = await _guard(() => _api.submitApplication(
          token: token,
          jobId: job.id,
          namaPelamar: namaPelamar,
          email: email,
          noHp: noHp,
          pesan: pesan,
          cvBytes: cvBytes,
          cvName: cv.name,
          extraBytes: extraBytes,
          extraName: extraBytes == null ? null : dokumenTambahan!.name,
        ));

    final lamaran = _parseOne(json);
    _upsert(lamaran);
    await _simpanLokal(lamaran);
    return lamaran;
  }

  /// FR-07 (Read): ambil SEMUA lamaran milik pengguna, yang terbaru di atas.
  Future<List<Lamaran>> fetchAll({bool simulateError = false}) async {
    if (simulateError) {
      throw Exception('Gagal terhubung ke server. Periksa koneksi internet.');
    }
    final token = _requireToken();
    final userId = UserSession().currentUserId;

    final List<Map<String, dynamic>> rows;
    try {
      rows = await _api.getApplications(token);
    } on ApiException catch (e) {
      // Server menolak (mis. 401): jangan tampilkan data lokal.
      if (e.statusCode != null) throw LamaranException(e.message);
      // Tidak ada koneksi: pakai salinan SQLite jika ada.
      final lokal = await _bacaLokal(userId);
      if (lokal.isEmpty) throw LamaranException(e.message);
      _cache
        ..clear()
        ..addAll(lokal);
      lastLoadFromCache = true;
      return List<Lamaran>.from(lokal);
    }

    final daftar = rows.map(_fromApi).toList();
    _cache
      ..clear()
      ..addAll(daftar);
    lastLoadFromCache = false;
    await _simpanSemuaLokal(userId, daftar);
    return List<Lamaran>.from(daftar); // salinan: layar tidak mengubah cache
  }

  /// FR-08 (Update): ubah data lamaran yang masih "diproses".
  /// CV / dokumen tambahan hanya dikirim jika berkasnya baru (bytes != null).
  /// Dokumen tambahan dihapus di server jika [dokumenTambahan] null
  /// tetapi lamaran sebelumnya punya dokumen tambahan.
  Future<Lamaran> update({
    required String id,
    required String namaPelamar,
    required String email,
    required String noHp,
    required String pesan,
    required CvDocument cv,
    CvDocument? dokumenTambahan,
    bool simulateError = false,
  }) async {
    if (simulateError) {
      throw Exception('Gagal terhubung ke server. Periksa koneksi internet.');
    }
    final lama = findById(id);
    if (lama == null) {
      throw const LamaranException('Lamaran tidak ditemukan.');
    }
    // aturan bisnis PRD FR-08: hanya status "diproses" yang boleh diedit
    if (!lama.bisaDiubah) {
      throw LamaranException(
        'Lamaran berstatus ${lama.status.label} tidak dapat diedit.',
      );
    }

    final token = _requireToken();
    final cvBytes = cv.bytes;
    final extraBytes = dokumenTambahan?.bytes;

    final json = await _guard(() => _api.updateApplication(
          token: token,
          id: id,
          namaPelamar: namaPelamar,
          email: email,
          noHp: noHp,
          pesan: pesan,
          cvBytes: cvBytes,
          cvName: cvBytes == null ? null : cv.name,
          extraBytes: extraBytes,
          extraName: extraBytes == null ? null : dokumenTambahan!.name,
          hapusDokumenTambahan:
              dokumenTambahan == null && lama.dokumenTambahan != null,
        ));

    final baru = _parseOne(json);
    _upsert(baru);
    await _simpanLokal(baru);
    return baru;
  }

  /// FR-09 (Delete): batalkan (hapus) lamaran yang masih "diproses".
  Future<void> delete(String id, {bool simulateError = false}) async {
    if (simulateError) {
      throw Exception('Gagal terhubung ke server. Periksa koneksi internet.');
    }
    final lama = findById(id);
    if (lama == null) {
      throw const LamaranException('Lamaran tidak ditemukan.');
    }
    // aturan bisnis PRD FR-09: hanya status "diproses" yang boleh dibatalkan
    if (!lama.bisaDiubah) {
      throw LamaranException(
        'Lamaran berstatus ${lama.status.label} tidak dapat dibatalkan.',
      );
    }

    final token = _requireToken();
    await _guard(() => _api.deleteApplication(token: token, id: id));
    _cache.removeWhere((l) => l.id == id);
    await _hapusLokal(id);
  }

  // ---------------------------------------------------------------------------
  // Helper internal
  // ---------------------------------------------------------------------------

  // ---- Penyimpanan lokal SQLite (kegagalan tidak boleh mengganggu alur utama) ----

  Future<void> _simpanLokal(Lamaran lamaran) async {
    try {
      await DbHelper.db.upsertLamaran(UserSession().currentUserId, lamaran);
    } catch (_) {}
  }

  Future<void> _simpanSemuaLokal(String userId, List<Lamaran> daftar) async {
    try {
      await DbHelper.db.replaceLamaran(userId, daftar);
    } catch (_) {}
  }

  Future<List<Lamaran>> _bacaLokal(String userId) async {
    try {
      return await DbHelper.db.getLamaran(userId);
    } catch (_) {
      return <Lamaran>[];
    }
  }

  Future<void> _hapusLokal(String id) async {
    try {
      await DbHelper.db.deleteLamaran(id);
    } catch (_) {}
  }

  String _requireToken() {
    final token = UserSession().token;
    if (token == null || token.isEmpty) {
      throw const LamaranException('Sesi login berakhir. Silakan login ulang.');
    }
    return token;
  }

  /// Ubah ApiException dari service menjadi LamaranException agar layar
  /// bisa menampilkan pesan yang sama polanya.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApiException catch (e) {
      throw LamaranException(e.message);
    }
  }

  Lamaran _parseOne(Map<String, dynamic> json) {
    final raw = json['application'];
    if (raw is! Map<String, dynamic>) {
      throw const LamaranException('Respons server tidak valid.');
    }
    return _fromApi(raw);
  }

  void _upsert(Lamaran lamaran) {
    _cache.removeWhere((l) => l.id == lamaran.id);
    _cache.insert(0, lamaran); // terbaru di atas
  }

  /// Map baris `applications` dari API ke model Lamaran.
  /// Server menyimpan 4 status ('dikirim','diproses','diterima','ditolak');
  /// PRD hanya memakai 3, jadi 'dikirim' ditampilkan sebagai 'diproses'.
  Lamaran _fromApi(Map<String, dynamic> m) {
    final extraName = _str(m, 'dok_tambahan_filename');

    return Lamaran(
      id: _str(m, 'id'),
      jobId: _str(m, 'job_id'),
      jobTitle: _str(m, 'job_judul', fallback: '-'),
      company: _str(m, 'nama_pemberi_kerja', fallback: '-'),
      jobType: _str(m, 'job_type_nama', fallback: '-'),
      jobLocation: _str(m, 'job_alamat', fallback: '-'),
      namaPelamar: _str(m, 'nama_pelamar'),
      email: _str(m, 'email_pelamar'),
      noHp: _str(m, 'no_hp'),
      pesan: _str(m, 'catatan'),
      cv: CvDocument(
        name: _str(m, 'cv_filename', fallback: 'cv.pdf'),
        sizeInBytes: _int(m['cv_size']),
      ),
      dokumenTambahan: extraName.isEmpty
          ? null
          : CvDocument(
              name: extraName,
              sizeInBytes: _int(m['dok_tambahan_size']),
            ),
      status: _statusFromApi(_str(m, 'status')),
      tanggalPengajuan: _date(m['created_at']),
    );
  }

  LamaranStatus _statusFromApi(String raw) {
    switch (raw) {
      case 'diterima':
        return LamaranStatus.diterima;
      case 'ditolak':
        return LamaranStatus.ditolak;
      default: // 'dikirim' dan 'diproses'
        return LamaranStatus.diproses;
    }
  }

  String _str(Map<String, dynamic> m, String key, {String fallback = ''}) {
    final v = m[key];
    return v == null ? fallback : v.toString();
  }

  int _int(Object? v) => v is num ? v.toInt() : 0;

  DateTime _date(Object? v) {
    final parsed = DateTime.tryParse(v?.toString() ?? '');
    return parsed?.toLocal() ?? DateTime.now();
  }
}
