import '../services/notifikasi_poller.dart';

class UserSession {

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
    if (token.isNotEmpty) {
      NotifikasiPoller().start();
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

  void logout() {
    NotifikasiPoller().stop();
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