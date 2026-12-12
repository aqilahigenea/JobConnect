import 'dart:async';

import '../data/job_repository.dart';
import '../data/notifikasi_repository.dart';
import '../data/user_session.dart';

/// Poller notifikasi tingkat aplikasi (NFR-05).
///
/// Menjalankan [Timer.periodic] setiap 30 detik selama pengguna terautentikasi
/// sehingga notifikasi tetap diproses meskipun pengguna berpindah dari Home.
class NotifikasiPoller {
  NotifikasiPoller._internal({
    NotifikasiRepository? notifikasiRepository,
    JobRepository? jobRepository,
  })  : _notifikasiRepo = notifikasiRepository ?? NotifikasiRepository(),
        _jobRepo = jobRepository ?? JobRepository();

  factory NotifikasiPoller() => _instance;
  static final NotifikasiPoller _instance = NotifikasiPoller._internal();

  /// Konstruktor terpisah untuk keperluan unit test.
  NotifikasiPoller.forTest({
    NotifikasiRepository? notifikasiRepository,
    JobRepository? jobRepository,
  })  : _notifikasiRepo = notifikasiRepository ?? NotifikasiRepository(),
        _jobRepo = jobRepository ?? JobRepository();

  static const Duration interval = Duration(seconds: 30);

  final NotifikasiRepository _notifikasiRepo;
  final JobRepository _jobRepo;
  Timer? _timer;

  bool get isActive => _timer?.isActive ?? false;

  /// Mulai polling berkala. Jika sudah aktif, tidak membuat timer kedua.
  void start() {
    if (isActive) return;
    _timer = Timer.periodic(interval, (_) {
      unawaited(pollNow());
    });
  }

  /// Hentikan polling berkala (dipanggil saat logout).
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Jalankan satu siklus sinkronisasi & pemeriksaan batas akhir.
  Future<void> pollNow({bool force = false}) async {
    final session = UserSession();
    if (!session.isApiAuthenticated) return;

    await _notifikasiRepo.sinkronkan(force: force);
    final jobs = _jobRepo.cachedJobs;
    if (jobs.isNotEmpty) {
      _notifikasiRepo.periksaPengingatBatasAkhir(
        userId: session.currentUserId,
        semuaLowongan: jobs,
      );
    }
  }
}
