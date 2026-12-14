import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../data/preferensi_repository.dart';
import '../models/preferensi.dart';

class PreferensiViewModel extends ChangeNotifier {
  PreferensiViewModel({
    PreferensiRepository? repository,
    AuthRepository? authRepository,
  })  : _repository = repository ?? PreferensiRepository(),
        _authRepo = authRepository ?? AuthRepository();

  final PreferensiRepository _repository;
  final AuthRepository _authRepo;

  String get fullName => _authRepo.fullName;

  final Set<String> _selectedJobTypes = {};
  final Set<String> _selectedInterests = {};
  bool _isSaving = false;
  bool _disposed = false;

  Set<String> get selectedJobTypes => Set.unmodifiable(_selectedJobTypes);
  Set<String> get selectedInterests => Set.unmodifiable(_selectedInterests);
  bool get isSaving => _isSaving;

  Future<void> loadExisting() async {
    final existing = await _repository.getPreferensi();
    if (existing == null) return;
    _selectedJobTypes
      ..clear()
      ..addAll(existing.jenisPekerjaan);
    _selectedInterests
      ..clear()
      ..addAll(existing.bidangMinat);
    notifyListeners();
  }

  void toggleJobType(String title) {
    if (_selectedJobTypes.contains(title)) {
      _selectedJobTypes.remove(title);
    } else {
      _selectedJobTypes.add(title);
    }
    notifyListeners();
  }

  bool toggleInterest(String interest) {
    if (_selectedInterests.contains(interest)) {
      _selectedInterests.remove(interest);
      notifyListeners();
      return true;
    }
    if (_selectedInterests.length >= 5) {
      return false;
    }
    _selectedInterests.add(interest);
    notifyListeners();
    return true;
  }

  void resetPilihan() {
    _selectedJobTypes.clear();
    _selectedInterests.clear();
    notifyListeners();
  }

  Future<Preferensi?> savePreferensi() async {
    _isSaving = true;
    notifyListeners();
    try {
      return await _repository.simpanPreferensi(
        jenisPekerjaan: _selectedJobTypes.toList(),
        bidangMinat: _selectedInterests.toList(),
      );
    } finally {
      _isSaving = false;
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
