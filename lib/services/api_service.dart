import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

/// Exception untuk kegagalan komunikasi dengan JobConnect REST API.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Service klien HTTP untuk JobConnect API (https://jobconnect-api-omega.vercel.app/).
class ApiService {
  static const String baseUrl = 'https://jobconnect-api-omega.vercel.app';  static const Duration _timeout = Duration(seconds: 15);
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  http.Client _client = http.Client();

  /// Override client untuk keperluan unit/widget testing.
  void setClient(http.Client client) {
    _client = client;
  }

  Map<String, String> _headers({String? token}) => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/auth/register');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'nama': nama,
              'email': email,
              'password': password,
            }),
          )
          .timeout(_timeout);
      return _decodeObject(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Koneksi timeout. Silakan coba lagi.');
    } catch (_) {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet.',
      );
    }
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/auth/login');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'email': email,
              'password': password,
            }),
          )
          .timeout(_timeout);
      return _decodeObject(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Koneksi timeout. Silakan coba lagi.');
    } catch (_) {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getJobs(String token) async {
    final uri = Uri.parse('$baseUrl/jobs');
    try {
      final response = await _client
          .get(uri, headers: _headers(token: token))
          .timeout(_timeout);
      final data = _decodeObject(response);
      final rawJobs = data['jobs'];
      if (rawJobs is List) {
        return rawJobs.whereType<Map<String, dynamic>>().toList();
      }
      return const [];
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Koneksi timeout saat memuat lowongan.');
    } catch (_) {
      throw const ApiException(
        'Gagal memuat data lowongan. Periksa koneksi internet.',
      );
    }
  }

  Future<Map<String, dynamic>> getJobDetail(String token, String id) async {
    final uri = Uri.parse('$baseUrl/jobs/$id');
    try {
      final response = await _client
          .get(uri, headers: _headers(token: token))
          .timeout(_timeout);
      final data = _decodeObject(response);
      final rawJob = data['job'];
      if (rawJob is Map<String, dynamic>) {
        return rawJob;
      }
      throw const ApiException('Data detail lowongan tidak ditemukan.');
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Koneksi timeout saat memuat detail lowongan.');
    } catch (_) {
      throw const ApiException(
        'Gagal memuat detail lowongan. Periksa koneksi internet.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Modul 2 – Lamaran (FR-06 s/d FR-09)
  // ---------------------------------------------------------------------------

  Map<String, String> _authHeaders(String token) => {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

  http.MultipartFile _pdfFile(String field, List<int> bytes, String filename) {
    return http.MultipartFile.fromBytes(
      field,
      bytes,
      filename: filename,
      contentType: MediaType('application', 'pdf'),
    );
  }

  /// Satu pintu untuk semua request ke API. Jika [files] diisi, request
  /// dikirim sebagai multipart/form-data; selain itu sebagai request biasa.
    Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    String? token,
    Map<String, String>? fields,
    List<http.MultipartFile>? files,
    Object? jsonBody,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = token == null || token.isEmpty
        ? const {'Accept': 'application/json'}
        : _authHeaders(token);
    try {
      final http.StreamedResponse streamed;
      if (files != null) {
        final request = http.MultipartRequest(method, uri)
          ..headers.addAll(headers)
          ..fields.addAll(fields ?? const {})
          ..files.addAll(files);
        streamed = await _client.send(request).timeout(_timeout);
      } else if (jsonBody != null) {
        final request = http.Request(method, uri)
          ..headers.addAll({...headers, 'Content-Type': 'application/json'})
          ..body = jsonEncode(jsonBody);
        streamed = await _client.send(request).timeout(_timeout);
      } else {
        final request = http.Request(method, uri)..headers.addAll(headers);
        streamed = await _client.send(request).timeout(_timeout);
      }
      final response = await http.Response.fromStream(streamed);
      return _decodeObject(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      // Server lambat, bukan offline. Data mungkin sudah tersimpan di server.
      throw const ApiException(
        'Server terlalu lama merespons. Silakan coba lagi.',
        statusCode: 408,
      );
    } on SocketException {
      throw const ApiException(
        'Tidak ada koneksi internet.',
        statusCode: 0,
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak ada koneksi internet.',
        statusCode: 0,
      );
    } on FormatException {
      throw const ApiException(
        'Respons server tidak valid.',
        statusCode: 500,
      );
    } catch (_) {
      throw const ApiException(
        'Terjadi kesalahan tak terduga.',
        statusCode: 500,
      );
    }
  }

  /// POST /applications – kirim lamaran baru beserta CV (dan dokumen tambahan).
  Future<Map<String, dynamic>> submitApplication({
    required String token,
    required String jobId,
    required String namaPelamar,
    required String email,
    required String noHp,
    required String pesan,
    required List<int> cvBytes,
    required String cvName,
    List<int>? extraBytes,
    String? extraName,
  }) {
    return _request(
      'POST',
      '/applications',
      token: token,
      fields: {
        'job_id': jobId,
        'nama_pelamar': namaPelamar,
        'email_pelamar': email,
        'no_hp': noHp,
        'pesan': pesan,
      },
      files: [
        _pdfFile('cv', cvBytes, cvName),
        if (extraBytes != null && extraName != null)
          _pdfFile('dokumen_tambahan', extraBytes, extraName),
      ],
    );
  }

  /// GET /applications – daftar lamaran milik pengguna (terbaru dulu).
  Future<List<Map<String, dynamic>>> getApplications(String token) async {
    final data = await _request('GET', '/applications', token: token);
    final raw = data['applications'];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  /// PUT /applications/:id – ubah data pelamar dan/atau berkas (status masih diproses).
  Future<Map<String, dynamic>> updateApplication({
    required String token,
    required String id,
    required String namaPelamar,
    required String email,
    required String noHp,
    required String pesan,
    List<int>? cvBytes,
    String? cvName,
    List<int>? extraBytes,
    String? extraName,
    bool hapusDokumenTambahan = false,
  }) {
    return _request(
      'PUT',
      '/applications/$id',
      token: token,
      fields: {
        'nama_pelamar': namaPelamar,
        'email_pelamar': email,
        'no_hp': noHp,
        'pesan': pesan,
        if (hapusDokumenTambahan) 'hapus_dokumen_tambahan': 'true',
      },
      files: [
        if (cvBytes != null && cvName != null) _pdfFile('cv', cvBytes, cvName),
        if (extraBytes != null && extraName != null)
          _pdfFile('dokumen_tambahan', extraBytes, extraName),
      ],
    );
  }

  /// DELETE /applications/:id – batalkan lamaran (status masih diproses).
  Future<Map<String, dynamic>> deleteApplication({
    required String token,
    required String id,
  }) {
    return _request('DELETE', '/applications/$id', token: token);
  }

  // ---------------------------------------------------------------------------
  // Modul 1 – Notifikasi (FR-05, FR-10, FR-15)
  // ---------------------------------------------------------------------------

  /// POST /notifications/sync – server mengecek deadline, status lamaran, dan
  /// lowongan baru, lalu membuat notifikasi yang belum pernah dibuat.
  Future<Map<String, dynamic>> syncNotifications(String token, {DateTime? since}) {
    final query = since == null
        ? ''
        : '?since=${Uri.encodeQueryComponent(since.toUtc().toIso8601String())}';
    return _request('POST', '/notifications/sync$query', token: token);
  }

  /// GET /notifications – seluruh riwayat notifikasi pengguna (terbaru dulu).
  Future<List<Map<String, dynamic>>> getNotifications(String token) async {
    final data = await _request('GET', '/notifications', token: token);
    return _listOf(data, 'notifications');
  }

  /// PATCH /notifications/:id/read – tandai notifikasi sudah dibaca.
  Future<void> markNotificationRead(String token, String id) async {
    await _request('PATCH', '/notifications/$id/read', token: token);
  }

  // ---------------------------------------------------------------------------
  // Modul 3 – Preferensi (FR-11 s/d FR-14) dan kategori
  // ---------------------------------------------------------------------------

  /// GET /categories -> { job_types: [{id, nama}], fields: [{id, nama}] }
  Future<Map<String, dynamic>> getCategories(String token) {
    return _request('GET', '/categories', token: token);
  }

  /// GET /preferences -> { preferences }. Status 404 berarti belum diatur.
  Future<Map<String, dynamic>> getPreferences(String token) {
    return _request('GET', '/preferences', token: token);
  }

  /// POST /preferences – simpan preferensi awal (FR-11).
  Future<Map<String, dynamic>> createPreferences(
    String token, {
    required List<int> jobTypeIds,
    required List<int> fieldIds,
  }) {
    return _request(
      'POST',
      '/preferences',
      token: token,
      jsonBody: {'job_type_ids': jobTypeIds, 'field_ids': fieldIds},
    );
  }

  /// PUT /preferences – ganti isi preferensi (FR-13).
  Future<Map<String, dynamic>> updatePreferences(
    String token, {
    required List<int> jobTypeIds,
    required List<int> fieldIds,
  }) {
    return _request(
      'PUT',
      '/preferences',
      token: token,
      jsonBody: {'job_type_ids': jobTypeIds, 'field_ids': fieldIds},
    );
  }

  /// DELETE /preferences – reset preferensi (FR-14).
  Future<Map<String, dynamic>> deletePreferences(String token) {
    return _request('DELETE', '/preferences', token: token);
  }

  List<Map<String, dynamic>> _listOf(Map<String, dynamic> data, String key) {
    final raw = data[key];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  // ---------------------------------------------------------------------------
  // Push notification (FCM) – token perangkat
  // ---------------------------------------------------------------------------

  /// POST /devices – daftarkan token FCM perangkat untuk pengguna yang login.
  Future<Map<String, dynamic>> registerDevice(String token, String fcmToken) {
    return _request('POST', '/devices', token: token, jsonBody: {'token': fcmToken});
  }

  /// DELETE /devices – lepas token FCM perangkat saat logout.
  Future<Map<String, dynamic>> unregisterDevice(String token, String fcmToken) {
    return _request('DELETE', '/devices', token: token, jsonBody: {'token': fcmToken});
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    Map<String, dynamic> body = {};
    if (response.body.isNotEmpty) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        body = decoded;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }

    final errorMsg = body['error']?.toString() ??
        body['message']?.toString() ??
        'Terjadi kesalahan server (${response.statusCode})';
    throw ApiException(errorMsg, statusCode: response.statusCode);
  }
}
