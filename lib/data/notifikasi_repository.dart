import 'dart:async';
import 'package:flutter/foundation.dart';

import '../models/job.dart';
import '../models/notifikasi.dart';
import '../services/api_service.dart';
import '../services/local_notification_service.dart';
import 'lowongan_dilihat_repository.dart';
import 'user_session.dart';

class NotifikasiRepository {
  static final NotifikasiRepository _instance =
      NotifikasiRepository._internal();
  factory NotifikasiRepository() => _instance;
  NotifikasiRepository._internal();

  final ApiService _api = ApiService();
  final List<NotifikasiItem> _items = [];
  final Set<String> _seenIds = {};

  DateTime? _lastServerSync;
  DateTime? _lastAttempt;
  bool _syncing = false;
  bool _initialLoadDone = false;

  final ValueNotifier<List<NotifikasiItem>> notifikasiNotifier =
      ValueNotifier<List<NotifikasiItem>>([]);

  final StreamController<NotifikasiItem> _newNotifController =
      StreamController<NotifikasiItem>.broadcast();

  Stream<NotifikasiItem> get onNotifikasiBaru => _newNotifController.stream;

  void _notify() {
    _items.sort((a, b) => b.waktu.compareTo(a.waktu));
    notifikasiNotifier.value = List.unmodifiable(_items);
  }

  bool sudahTerkirim({
    required String userId,
    required String idTujuan,
    required JenisNotifikasi jenis,
  }) {
    return _items.any(
      (n) => n.userId == userId && n.idTujuan == idTujuan && n.jenis == jenis,
    );
  }

  final Set<String> _popupDeadlineDikirim = {};

  List<NotifikasiItem> periksaPengingatBatasAkhir({
    required String userId,
    required List<Job> semuaLowongan,
    DateTime? waktuSekarang,
  }) {
    unawaited(sinkronkan());

    final now = waktuSekarang ?? DateTime.now();
    for (final job in semuaLowongan) {
      final deadline = job.deadlineDate;
      debugPrint(
        'FR-05 cek job=${job.id} deadline=$deadline '
        'dilihat=${LowonganDilihatRepository().pernahDilihat(userId: userId, jobId: job.id)} '
        'now=$now',
      );
      if (deadline == null) continue;
      if (!LowonganDilihatRepository()
          .pernahDilihat(userId: userId, jobId: job.id)) {
        continue;
      }
      final sisa = deadline.difference(now);
      if (sisa <= Duration.zero || sisa > const Duration(hours: 24)) continue;
      if (_popupDeadlineDikirim.contains(job.id)) continue;

      _popupDeadlineDikirim.add(job.id);
      unawaited(
        LocalNotificationService().showDeadlineNotification(
          job: job,
          title: 'Pengingat Deadline: ${job.title}',
          body:
              'Lowongan "${job.title}" di ${job.company} akan ditutup kurang dari 24 jam lagi.',
        ),
      );
    }
    return const [];
  }

  Future<void> sinkronkan({bool force = false}) async {
    final token = UserSession().token;
    if (token == null || token.isEmpty) return;

    final now = DateTime.now();
    if (_syncing) return;
    if (!force &&
        _lastAttempt != null &&
        now.difference(_lastAttempt!) < const Duration(seconds: 20)) {
      return;
    }
    _syncing = true;
    _lastAttempt = now;

    try {
      final sync = await _api.syncNotifications(token, since: _lastServerSync);
      final serverTime = DateTime.tryParse(sync['server_time']?.toString() ?? '');
      if (serverTime != null) _lastServerSync = serverTime;

      final rows = await _api.getNotifications(token);
      final daftar = rows.map(_fromApi).toList();

      final baru = daftar.where((n) => !_seenIds.contains(n.id)).toList();

      final demo = _items.where((n) => n.id.startsWith('NTF-SIM-')).toList();

      _items
        ..clear()
        ..addAll(daftar)
        ..addAll(demo);
      _seenIds.addAll(daftar.map((n) => n.id));
      _notify();

      if (_initialLoadDone) {
        for (final n in baru) {
          _newNotifController.add(n);

          if (n.jenis == JenisNotifikasi.pengingatBatasAkhir) continue;

          try {
            await LocalNotificationService().showPush(
              id: n.id.hashCode & 0x7fffffff,
              title: n.judul,
              body: n.pesan,
              jobId: n.jenis == JenisNotifikasi.statusLamaran ? 'lamaran' : n.idTujuan,
            );
          } catch (_) {

          }
        }
      }
      _initialLoadDone = true;
} on ApiException catch (e) {
  debugPrint('Sinkron notifikasi gagal: ${e.message}');
} finally {
  _syncing = false;
}  }

  NotifikasiItem simulasiPengingatBatasAkhir({
    required String userId,
    required Job job,
    int sisaJam = 18,
  }) {
    LowonganDilihatRepository().catatDilihat(
      userId: userId,
      jobId: job.id,
    );

    final item = NotifikasiItem(
      id: 'NTF-SIM-${job.id}-${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      jenis: JenisNotifikasi.pengingatBatasAkhir,
      judul: 'Pengingat Batas Akhir Lowongan',
      pesan:
          'Lowongan "${job.title}" di ${job.company} akan segera ditutup dalam $sisaJam jam! Segera lengkapi dan kirim lamaranmu.',
      waktu: DateTime.now(),
      idTujuan: job.id,
      extraData: job.company,
    );

    _items.insert(0, item);
    _notify();
    _newNotifController.add(item);
    unawaited(
      LocalNotificationService().showDeadlineNotification(
        job: job,
        title: item.judul,
        body: item.pesan,
      ),
    );
    return item;
  }

  List<NotifikasiItem> getNotifikasi(String userId) {
    return _items.where((n) => n.userId == userId).toList();
  }

  int getUnreadCount(String userId) {
    return _items.where((n) => n.userId == userId && !n.isRead).length;
  }

  void tandaiDibaca(String notifikasiId) {
    final index = _items.indexWhere((n) => n.id == notifikasiId);
    if (index >= 0 && !_items[index].isRead) {
      _items[index] = _items[index].copyWith(isRead: true);
      _notify();
      _markRemote(notifikasiId);
    }
  }

  void tandaiDibacaByTujuan(String idTujuan) {
    bool changed = false;
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].idTujuan == idTujuan && !_items[i].isRead) {
        _items[i] = _items[i].copyWith(isRead: true);
        _markRemote(_items[i].id);
        changed = true;
      }
    }
    if (changed) _notify();
  }

  void tandaiSemuaDibaca(String userId) {
    bool changed = false;
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].userId == userId && !_items[i].isRead) {
        _items[i] = _items[i].copyWith(isRead: true);
        _markRemote(_items[i].id);
        changed = true;
      }
    }
    if (changed) _notify();
  }

  void hapusNotifikasi(String notifikasiId) {
    _items.removeWhere((n) => n.id == notifikasiId);
    _notify();
  }

  void reset() {
    _items.clear();
    _seenIds.clear();
    _initialLoadDone = false;
    _lastServerSync = null;
    _lastAttempt = null;
    _notify();
  }

  void _markRemote(String id) {
    final token = UserSession().token;
    if (token == null || token.isEmpty || int.tryParse(id) == null) return;
    unawaited(_api.markNotificationRead(token, id).catchError((_) {}));
  }

  NotifikasiItem _fromApi(Map<String, dynamic> m) {
    final kind = (m['kind'] ?? '').toString();
    final jenis = switch (kind) {
      'deadline' => JenisNotifikasi.pengingatBatasAkhir,
      'status_lamaran' => JenisNotifikasi.statusLamaran,
      _ => JenisNotifikasi.lowonganPreferensi,
    };

    return NotifikasiItem(
      id: (m['id'] ?? '').toString(),
      userId: UserSession().currentUserId,
      jenis: jenis,
      judul: (m['judul'] ?? '').toString(),
      pesan: (m['pesan'] ?? '').toString(),
      waktu: DateTime.tryParse(m['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      idTujuan: (m['target_id'] ?? '').toString(),
      isRead: m['read_at'] != null,
    );
  }
}
