import 'package:shared_preferences/shared_preferences.dart';

class UserSession {
  static const _kToken = 'auth_token';
  static const _kEmail = 'auth_email';
  static const _kFullName = 'auth_full_name';
  static const _kApiUserId = 'auth_api_user_id';

  static final UserSession _instance = UserSession._internal();
  factory UserSession() => _instance;
  UserSession._internal();

  String? _currentUser;
  String? _fullName;
  String? _token;
  int? _apiUserId;

  String get currentUserId => _currentUser ?? '2411521005';

  String? get token => _token;

  bool get isApiAuthenticated => _token != null && _token!.isNotEmpty;

  int? get apiUserId => _apiUserId;

  void setAuthSession({
    required String token,
    required String email,
    String? name,
    int? apiUserId,
  }) {
    _token = token;
    _currentUser = email;
    _apiUserId = apiUserId;
    if (name != null && name.trim().isNotEmpty) {
      _fullName = name.trim();
    } else if (_fullName == null || _fullName!.isEmpty) {
      _fullName = displayName;
    }
  }

  void registerUser({required String name, required String email}) {
    _fullName = name;
    _currentUser = email;
  }

  void login(String identifier) {
    _currentUser = identifier;

    if (_fullName == null || _fullName!.isEmpty) {
      _fullName = displayName;
    }
  }

  Future<void> persistSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_token != null && _token!.isNotEmpty) {
        await prefs.setString(_kToken, _token!);
      } else {
        await prefs.remove(_kToken);
      }
      if (_currentUser != null) {
        await prefs.setString(_kEmail, _currentUser!);
      } else {
        await prefs.remove(_kEmail);
      }
      if (_fullName != null) {
        await prefs.setString(_kFullName, _fullName!);
      } else {
        await prefs.remove(_kFullName);
      }
      if (_apiUserId != null) {
        await prefs.setInt(_kApiUserId, _apiUserId!);
      } else {
        await prefs.remove(_kApiUserId);
      }
    } catch (_) {}
  }

  Future<bool> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_kToken);
      final savedEmail = prefs.getString(_kEmail);
      if (savedToken == null ||
          savedToken.isEmpty ||
          savedEmail == null ||
          savedEmail.isEmpty) {
        return false;
      }
      _token = savedToken;
      _currentUser = savedEmail;
      _fullName = prefs.getString(_kFullName);
      _apiUserId = prefs.getInt(_kApiUserId);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearPersistedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kToken);
      await prefs.remove(_kEmail);
      await prefs.remove(_kFullName);
      await prefs.remove(_kApiUserId);
    } catch (_) {}
  }

  void logout() {
    _currentUser = null;
    _fullName = null;
    _token = null;
    _apiUserId = null;
  }

  String get fullName {
    if (_fullName != null && _fullName!.isNotEmpty) {
      return _fullName!;
    }
    return displayName;
  }

  String get displayName {
    if (_currentUser == null || _currentUser!.isEmpty) {
      return 'Pengguna';
    }

    final input = _currentUser!.trim();

    if (input.contains('@')) {
      final namePart = input.split('@').first;
      if (namePart.isEmpty) return 'Pengguna';
      return namePart[0].toUpperCase() + namePart.substring(1);
    }

    final isNim = RegExp(r'^\d+$').hasMatch(input);
    if (isNim) {
      return 'Mahasiswa ($input)';
    }

    return input[0].toUpperCase() + input.substring(1);
  }

  String get displayInitial {
    final name = fullName;
    if (name.isEmpty) return 'U';
    return name[0].toUpperCase();
  }
}