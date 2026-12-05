import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Exception untuk kegagalan komunikasi dengan JobConnect REST API.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Service klien HTTP untuk JobConnect API (https://jobconnect-api-sigma.vercel.app/).
class ApiService {
  static const String baseUrl = 'https://jobconnect-api-sigma.vercel.app';
  static const Duration _timeout = Duration(seconds: 15);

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
