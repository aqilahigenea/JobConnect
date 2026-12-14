import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../data/lamaran_repository.dart';
import '../data/lowongan_dilihat_repository.dart';
import '../data/notifikasi_repository.dart';
import '../data/preferensi_repository.dart';
import '../domain/use_cases/check_deadline_reminders_use_case.dart';
import '../models/preferensi.dart';

class ProfilViewModel extends ChangeNotifier {
  ProfilViewModel({
    AuthRepository? authRepository,
    PreferensiRepository? preferensiRepository,
    LowonganDilihatRepository? viewedRepository,
    NotifikasiRepository? notifikasiRepository,
    CheckDeadlineRemindersUseCase? checkDeadlineUseCase,
    this.onBeforeLogout,
  })  : _authRepo = authRepository ?? AuthRepository(),
        _preferensiRepo = preferensiRepository ?? PreferensiRepository(),
        _viewedRepo = viewedRepository ?? LowonganDilihatRepository(),
        _notifRepo = notifikasiRepository ?? NotifikasiRepository(),
        _checkDeadlineUseCase =
            checkDeadlineUseCase ?? CheckDeadlineRemindersUseCase();

  final AuthRepository _authRepo;
  final PreferensiRepository _preferensiRepo;
  final LowonganDilihatRepository _viewedRepo;
  final NotifikasiRepository _notifRepo;
  final CheckDeadlineRemindersUseCase _checkDeadlineUseCase;
  final Future<void> Function()? onBeforeLogout;

  Preferensi? _preferensi;
  bool _isLoading = true;
  bool _disposed = false;

  Preferensi? get preferensi => _preferensi;
  bool get isLoading => _isLoading;

  String get fullName => _authRepo.fullName;
  String get displayInitial => _authRepo.displayInitial;

  Future<void> loadPreferensi() async {
    _isLoading = true;
    notifyListeners();
    try {
      _preferensi = await _preferensiRepo.getPreferensi();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> hapusPreferensi() => _preferensiRepo.hapusPreferensi();

  Future<void> logout() async {
    if (onBeforeLogout != null) {
      await onBeforeLogout!();
    }
    try {
      await _preferensiRepo.clearCache();
    } catch (_) {}
    LamaranRepository.clearCache();
    _viewedRepo.reset();
    _notifRepo.reset();
    _checkDeadlineUseCase.reset();
    await _authRepo.logout();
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
