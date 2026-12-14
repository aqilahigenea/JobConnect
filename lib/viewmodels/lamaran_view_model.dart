import 'package:flutter/foundation.dart';

import '../data/lamaran_repository.dart';
import '../models/cv_document.dart';
import '../models/job.dart';
import '../models/lamaran.dart';
import '../services/cv_picker.dart';

class LamaranListViewModel extends ChangeNotifier {
  LamaranListViewModel({LamaranRepository? repository})
      : _repository = repository ?? LamaranRepository();

  final LamaranRepository _repository;

  bool _isLoading = true;
  String? _errorMessage;
  List<Lamaran> _lamaranList = [];
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<Lamaran> get lamaranList => _lamaranList;

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _lamaranList = await _repository.fetchAll();
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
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

class LamaranDetailViewModel extends ChangeNotifier {
  LamaranDetailViewModel({
    required Lamaran initialLamaran,
    LamaranRepository? repository,
  })  : _lamaran = initialLamaran,
        _repository = repository ?? LamaranRepository();

  final LamaranRepository _repository;

  Lamaran _lamaran;
  bool _isProcessing = false;
  bool _simulateError = false;
  bool _disposed = false;

  Lamaran get lamaran => _lamaran;
  bool get isProcessing => _isProcessing;
  bool get simulateError => _simulateError;

  void toggleSimulateError() {
    _simulateError = !_simulateError;
    notifyListeners();
  }

  void updateLamaran(Lamaran updated) {
    _lamaran = updated;
    notifyListeners();
  }

  Future<void> deleteLamaran({bool simulateError = false}) async {
    _isProcessing = true;
    notifyListeners();
    try {
      await _repository.delete(_lamaran.id, simulateError: simulateError);
    } finally {
      _isProcessing = false;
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

class LamaranFormViewModel extends ChangeNotifier {
  LamaranFormViewModel({LamaranRepository? repository})
      : _repository = repository ?? LamaranRepository();

  final LamaranRepository _repository;

  bool _isSubmitting = false;
  String? _errorMessage;
  bool _simulateError = false;
  bool _disposed = false;

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  bool get simulateError => _simulateError;

  void toggleSimulateError() {
    _simulateError = !_simulateError;
    notifyListeners();
  }

  Future<CvDocument?> pickCv() => CvPicker.pickCv();

  Future<Lamaran?> submit({
    required Job job,
    required String namaPelamar,
    required String email,
    required String noHp,
    required String pesan,
    required CvDocument cv,
    CvDocument? dokumenTambahan,
    bool simulateError = false,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      return await _repository.submit(
        job: job,
        namaPelamar: namaPelamar,
        email: email,
        noHp: noHp,
        pesan: pesan,
        cv: cv,
        dokumenTambahan: dokumenTambahan,
        simulateError: simulateError,
      );
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<Lamaran?> update({
    required String id,
    required String namaPelamar,
    required String email,
    required String noHp,
    required String pesan,
    required CvDocument cv,
    CvDocument? dokumenTambahan,
    bool simulateError = false,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      return await _repository.update(
        id: id,
        namaPelamar: namaPelamar,
        email: email,
        noHp: noHp,
        pesan: pesan,
        cv: cv,
        dokumenTambahan: dokumenTambahan,
        simulateError: simulateError,
      );
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      _isSubmitting = false;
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
