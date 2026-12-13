import '../models/cv_document.dart';
import '../models/job.dart';
import '../models/lamaran.dart';
import '../services/api_service.dart';
import 'db_helper.dart';
import 'user_session.dart';

class LamaranException implements Exception {
  final String message;
  const LamaranException(this.message);

  @override
  String toString() => message;
}

class LamaranRepository {
  static final List<Lamaran> _cache = [];

  static bool lastLoadFromCache = false;

  final ApiService _api = ApiService();

  static void clearCache() => _cache.clear();

  Lamaran? findByJobId(String jobId) {
    for (final l in _cache) {
      if (l.jobId == jobId) return l;
    }
    return null;
  }

  Lamaran? findById(String id) {
    for (final l in _cache) {
      if (l.id == id) return l;
    }
    return null;
  }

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

      if (e.statusCode != null) throw LamaranException(e.message);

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
    return List<Lamaran>.from(daftar);
  }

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

  Future<void> delete(String id, {bool simulateError = false}) async {
    if (simulateError) {
      throw Exception('Gagal terhubung ke server. Periksa koneksi internet.');
    }
    final lama = findById(id);
    if (lama == null) {
      throw const LamaranException('Lamaran tidak ditemukan.');
    }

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
    _cache.insert(0, lamaran);
  }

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
      default:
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
