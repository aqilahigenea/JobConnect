import 'package:flutter/foundation.dart';

import '../data/user_session.dart';
import '../services/api_service.dart';

/// ViewModel layar Login: menjalankan proses masuk ke JobConnect API dan
/// menyimpan sesi. Layar cukup membaca [isLoading] / [errorMessage].
class LoginViewModel extends ChangeNotifier {
  LoginViewModel({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;

  bool _isLoading = false;
  String? _errorMessage;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Mengembalikan true jika login berhasil (sesi sudah tersimpan).
  /// Jika gagal, pesan kesalahan ada di [errorMessage].
  Future<bool> login({
    required String identifier,
    required String password,
  }) async {
    if (_isLoading) return false;
    _errorMessage = null;
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _api.login(email: identifier, password: password);

      final token = result['token']?.toString() ?? '';
      final user = result['user'] as Map<String, dynamic>?;
      UserSession().setAuthSession(
        token: token,
        email: user?['email']?.toString() ?? identifier,
        name: user?['nama']?.toString(),
        apiUserId: user?['id'] is int
            ? user!['id'] as int
            : int.tryParse(user?['id']?.toString() ?? ''),
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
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
