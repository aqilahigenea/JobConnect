import '../services/api_service.dart';
import 'db_helper.dart';
import 'user_session.dart';

class AuthRepository {
  AuthRepository({
    ApiService? api,
    UserSession? session,
    DbHelper? db,
  })  : _api = api ?? ApiService(),
        _session = session ?? UserSession(),
        _db = db ?? DbHelper.db;

  final ApiService _api;
  final UserSession _session;
  final DbHelper _db;

  String get currentUserId => _session.currentUserId;
  String? get token => _session.token;
  bool get isApiAuthenticated => _session.isApiAuthenticated;
  String get fullName => _session.fullName;
  String get displayName => _session.displayName;
  String get displayInitial => _session.displayInitial;

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final result = await _api.login(email: email, password: password);
    final token = result['token']?.toString() ?? '';
    final user = result['user'] as Map<String, dynamic>?;
    _session.setAuthSession(
      token: token,
      email: user?['email']?.toString() ?? email,
      name: user?['nama']?.toString(),
      apiUserId: user?['id'] is int
          ? user!['id'] as int
          : int.tryParse(user?['id']?.toString() ?? ''),
    );
    await _session.persistSession();
  }

  Future<bool> restoreSession() => _session.restoreSession();

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _api.register(nama: name, email: email, password: password);
    _session.registerUser(name: name, email: email);
  }

  Future<void> logout() async {
    try {
      await _db.clearAll();
    } catch (_) {}
    await _session.clearPersistedSession();
    _session.logout();
  }

  Future<void> registerDevice(String fcmToken) async {
    final token = _session.token;
    if (token == null || token.isEmpty) return;
    await _api.registerDevice(token, fcmToken);
  }

  Future<void> unregisterDevice(String fcmToken) async {
    final token = _session.token;
    if (token == null || token.isEmpty) return;
    await _api.unregisterDevice(token, fcmToken);
  }
}
