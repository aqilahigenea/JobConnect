import '../services/notifikasi_poller.dart';

class UserSession {
  // Singleton pattern
  static final UserSession _instance = UserSession._internal();
  factory UserSession() => _instance;
  UserSession._internal();

  String? _currentUser;
  String? _fullName;
  String? _token;
  int? _apiUserId;

  /// ID unik pengguna aktif (default ke NIM mahasiswa jika belum login)
  String get currentUserId => _currentUser ?? '2411521005';

  /// JWT token autentikasi API (null jika login lokal/offline)
  String? get token => _token;

  /// Apakah pengguna sedang terautentikasi ke JobConnect API
  bool get isApiAuthenticated => _token != null && _token!.isNotEmpty;

  int? get apiUserId => _apiUserId;

  /// Simpan sesi hasil autentikasi dari JobConnect API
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

  /// Dipanggil saat registrasi pengguna baru
  void registerUser({required String name, required String email}) {
    _fullName = name;
    _currentUser = email;
  }

  /// Dipanggil saat login dengan email/NIM
  void login(String identifier) {
    _currentUser = identifier;
    // Jika nama lengkap belum pernah diisi (misal langsung login), 
    // gunakan nama depan dari email/NIM sebagai nama lengkap default
    if (_fullName == null || _fullName!.isEmpty) {
      _fullName = displayName;
    }
  }

  /// Dipanggil saat logout
  void logout() {
    NotifikasiPoller().stop();
    _currentUser = null;
    _fullName = null;
    _token = null;
    _apiUserId = null;
  }

  /// Getter untuk nama lengkap (memperbaiki error 'fullName')
  String get fullName {
    if (_fullName != null && _fullName!.isNotEmpty) {
      return _fullName!;
    }
    return displayName;
  }

  /// Mengambil nama tampilan secara otomatis dari email/NIM
  String get displayName {
    if (_currentUser == null || _currentUser!.isEmpty) {
      return 'Pengguna';
    }

    final input = _currentUser!.trim();

    // 1. Jika input berupa email (contoh: madani@gmail.com)
    if (input.contains('@')) {
      final namePart = input.split('@').first;
      if (namePart.isEmpty) return 'Pengguna';
      return namePart[0].toUpperCase() + namePart.substring(1);
    }

    // 2. Jika input berupa NIM/angka (contoh: 2411521005)
    final isNim = RegExp(r'^\d+$').hasMatch(input);
    if (isNim) {
      return 'Mahasiswa ($input)';
    }

    // 3. Jika input berupa teks nama biasa
    return input[0].toUpperCase() + input.substring(1);
  }

  /// Mengambil inisial huruf depan untuk Avatar di AppBar
  String get displayInitial {
    final name = fullName;
    if (name.isEmpty) return 'U';
    return name[0].toUpperCase();
  }
}