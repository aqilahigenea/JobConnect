import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../data/lowongan_dilihat_repository.dart';
import '../../data/notifikasi_repository.dart';
import '../../models/job.dart';
import '../../models/notifikasi.dart';
import '../../services/local_notification_service.dart';

class CheckDeadlineRemindersUseCase {
  CheckDeadlineRemindersUseCase({
    LowonganDilihatRepository? viewedRepo,
    NotifikasiRepository? notifikasiRepo,
    LocalNotificationService? localNotificationService,
  })  : _viewedRepo = viewedRepo ?? LowonganDilihatRepository(),
        _notifikasiRepo = notifikasiRepo ?? NotifikasiRepository(),
        _localNotificationService =
            localNotificationService ?? LocalNotificationService();

  final LowonganDilihatRepository _viewedRepo;
  final NotifikasiRepository _notifikasiRepo;
  final LocalNotificationService _localNotificationService;

  final Set<String> _popupDeadlineDikirim = {};

  List<NotifikasiItem> execute({
    required String userId,
    required List<Job> semuaLowongan,
    DateTime? waktuSekarang,
  }) {
    unawaited(_notifikasiRepo.sinkronkan());

    final now = waktuSekarang ?? DateTime.now();
    for (final job in semuaLowongan) {
      final deadline = job.deadlineDate;
      final dilihat = _viewedRepo.pernahDilihat(
        userId: userId,
        jobId: job.id,
      );
      debugPrint(
        'FR-05 cek job=${job.id} deadline=$deadline '
        'dilihat=$dilihat '
        'now=$now',
      );
      if (deadline == null || !dilihat) continue;

      final sisa = deadline.difference(now);
      if (sisa <= Duration.zero || sisa > const Duration(hours: 24)) continue;
      if (_popupDeadlineDikirim.contains(job.id)) continue;

      _popupDeadlineDikirim.add(job.id);
      unawaited(
        _localNotificationService.showDeadlineNotification(
          job: job,
          title: 'Pengingat Deadline: ${job.title}',
          body:
              'Lowongan "${job.title}" di ${job.company} akan ditutup kurang dari 24 jam lagi.',
        ),
      );
    }
    return const [];
  }

  NotifikasiItem simulate({
    required String userId,
    required Job job,
    int sisaJam = 18,
  }) {
    _viewedRepo.catatDilihat(userId: userId, jobId: job.id);
    final item = _notifikasiRepo.simulasiPengingatBatasAkhir(
      userId: userId,
      job: job,
      sisaJam: sisaJam,
    );
    unawaited(
      _localNotificationService.showDeadlineNotification(
        job: job,
        title: item.judul,
        body: item.pesan,
      ),
    );
    return item;
  }

  void reset() {
    _popupDeadlineDikirim.clear();
  }
}
