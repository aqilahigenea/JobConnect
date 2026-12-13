import '../models/lowongan_dilihat.dart';

class LowonganDilihatRepository {
  static final LowonganDilihatRepository _instance =
      LowonganDilihatRepository._internal();
  factory LowonganDilihatRepository() => _instance;
  LowonganDilihatRepository._internal();

  final List<LowonganDilihat> _items = [];

  void catatDilihat({
    required String userId,
    required String jobId,
    DateTime? waktuDilihat,
  }) {
    final now = waktuDilihat ?? DateTime.now();
    final index = _items.indexWhere(
      (item) => item.userId == userId && item.jobId == jobId,
    );

    if (index >= 0) {
      _items[index] = LowonganDilihat(
        userId: userId,
        jobId: jobId,
        viewedAt: now,
      );
    } else {
      _items.add(LowonganDilihat(
        userId: userId,
        jobId: jobId,
        viewedAt: now,
      ));
    }
  }

  bool pernahDilihat({required String userId, required String jobId}) {
    return _items.any((item) => item.userId == userId && item.jobId == jobId);
  }

  List<String> getJobIdsDilihat(String userId) {
    return _items
        .where((item) => item.userId == userId)
        .map((item) => item.jobId)
        .toList();
  }

  List<LowonganDilihat> getRiwayatDilihat(String userId) {
    return _items.where((item) => item.userId == userId).toList();
  }

  void reset() {
    _items.clear();
  }
}
