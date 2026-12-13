import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:job_connect/data/lowongan_dilihat_repository.dart';
import 'package:job_connect/data/notifikasi_repository.dart';
import 'package:job_connect/data/user_session.dart';
import 'package:job_connect/models/job.dart';
import 'package:job_connect/services/api_service.dart';
import 'package:job_connect/services/local_notification_service.dart';
import 'package:job_connect/services/notifikasi_poller.dart';

Job _makeJob({
  required String id,
  DateTime? deadlineDate,
}) {
  return Job(
    id: id,
    title: 'Software Engineer Intern $id',
    company: 'PT JobConnect',
    location: 'Padang',
    type: 'Magang',
    description: 'Deskripsi',
    salary: 'Rp 2 jt',
    postedAgo: '1 hari lalu',
    match: 90,
    deadlineDate: deadlineDate,
  );
}

void main() {
  final repo = NotifikasiRepository();
  final localNotif = LocalNotificationService();

  setUp(() {
    UserSession().logout();
    repo.reset();
    LowonganDilihatRepository().reset();
    localNotif.setTestShowHandler(null);
    localNotif.setTestShowPushHandler(null);
    ApiService().setClient(http.Client());
  });

  tearDown(() {
    UserSession().logout();
    NotifikasiPoller().stop();
    localNotif.setTestShowHandler(null);
    localNotif.setTestShowPushHandler(null);
    ApiService().setClient(http.Client());
  });

  group('NotifikasiRepository.sinkronkan', () {
    test(
      'pemuatan pertama tidak memicu showPush, notifikasi baru memicu showPush 1x, '
      'yang sudah dilihat tidak memicu lagi, pengingatBatasAkhir tidak memicu showPush, '
      'dan NTF-SIM- tetap dipertahankan',
      () async {
        final pushCalls = <Map<String, dynamic>>[];
        localNotif.setTestShowPushHandler((id, title, body, jobId) async {
          pushCalls.add({
            'id': id,
            'title': title,
            'body': body,
            'jobId': jobId,
          });
        });
        localNotif.setTestShowHandler((job, title, body) async {});

        List<Map<String, dynamic>> serverRows = [
          {
            'id': 1,
            'kind': 'status_lamaran',
            'judul': 'Status Lamaran Diperbarui',
            'pesan': 'Lamaran Anda diproses',
            'target_id': 'job-1',
            'is_read': 0,
            'created_at': '2026-12-12T10:00:00.000Z',
          },
        ];

        ApiService().setClient(MockClient((req) async {
          if (req.url.path == '/notifications/sync') {
            return http.Response(
              jsonEncode({'server_time': '2026-12-12T10:00:00.000Z'}),
              200,
            );
          }
          if (req.url.path == '/notifications') {
            return http.Response(
              jsonEncode({'notifications': serverRows}),
              200,
            );
          }
          return http.Response('{}', 404);
        }));

        UserSession().setAuthSession(
          token: 'token-uji',
          email: 'uji@unand.ac.id',
        );
        NotifikasiPoller().stop();

        repo.simulasiPengingatBatasAkhir(
          userId: UserSession().currentUserId,
          job: _makeJob(id: 'sim-1'),
        );

        await repo.sinkronkan(force: true);
        expect(pushCalls, isEmpty);
        expect(
          repo
              .getNotifikasi(UserSession().currentUserId)
              .any((n) => n.id.startsWith('NTF-SIM-')),
          isTrue,
        );

        await repo.sinkronkan(force: true);
        expect(pushCalls, isEmpty);

        serverRows = [
          ...serverRows,
          {
            'id': 2,
            'kind': 'lowongan_baru',
            'judul': 'Lowongan Baru Cocok',
            'pesan': 'Ada lowongan magang baru',
            'target_id': 'job-2',
            'is_read': 0,
            'created_at': '2026-12-12T10:05:00.000Z',
          },
          {
            'id': 3,
            'kind': 'deadline',
            'judul': 'Deadline Segera Berakhir',
            'pesan': 'Kurang dari 24 jam',
            'target_id': 'job-3',
            'is_read': 0,
            'created_at': '2026-12-12T10:06:00.000Z',
          },
        ];

        await repo.sinkronkan(force: true);

        expect(pushCalls, hasLength(1));
        expect(pushCalls.first['title'], 'Lowongan Baru Cocok');
        expect(pushCalls.first['jobId'], 'job-2');

        await repo.sinkronkan(force: true);
        expect(pushCalls, hasLength(1));

        expect(
          repo
              .getNotifikasi(UserSession().currentUserId)
              .any((n) => n.id.startsWith('NTF-SIM-')),
          isTrue,
        );
      },
    );
  });

  group('NotifikasiRepository.periksaPengingatBatasAkhir (FR-05)', () {
    test('(a) lowongan yang belum pernah dilihat tidak memicu pengingat', () {
      var shownCount = 0;
      localNotif.setTestShowHandler((_, _, _) async {
        shownCount++;
      });

      final now = DateTime(2026, 12, 12, 12, 0);
      final job = _makeJob(
        id: 'fr05-unseen',
        deadlineDate: now.add(const Duration(hours: 12)),
      );

      repo.periksaPengingatBatasAkhir(
        userId: 'user-a',
        semuaLowongan: [job],
        waktuSekarang: now,
      );

      expect(shownCount, 0);
    });

    test(
      '(b) lowongan dengan sisa waktu > 24 jam tidak memicu pengingat walau pernah dilihat',
      () {
        var shownCount = 0;
        localNotif.setTestShowHandler((_, _, _) async {
          shownCount++;
        });

        final now = DateTime(2026, 12, 12, 12, 0);
        final job = _makeJob(
          id: 'fr05-over24h',
          deadlineDate: now.add(const Duration(hours: 30)),
        );
        LowonganDilihatRepository().catatDilihat(
          userId: 'user-b',
          jobId: job.id,
        );

        repo.periksaPengingatBatasAkhir(
          userId: 'user-b',
          semuaLowongan: [job],
          waktuSekarang: now,
        );

        expect(shownCount, 0);
      },
    );

    test(
      '(c) lowongan dengan sisa waktu < 24 jam dan sudah dilihat memicu tepat 1 pengingat '
      'dan (d) pemanggilan kedua berturut-turut tidak memicu pengingat kedua',
      () {
        var shownCount = 0;
        localNotif.setTestShowHandler((_, _, _) async {
          shownCount++;
        });

        final now = DateTime(2026, 12, 12, 12, 0);
        final job = _makeJob(
          id: 'fr05-within24h',
          deadlineDate: now.add(const Duration(hours: 10)),
        );
        LowonganDilihatRepository().catatDilihat(
          userId: 'user-c',
          jobId: job.id,
        );

        repo.periksaPengingatBatasAkhir(
          userId: 'user-c',
          semuaLowongan: [job],
          waktuSekarang: now,
        );
        expect(shownCount, 1);

        repo.periksaPengingatBatasAkhir(
          userId: 'user-c',
          semuaLowongan: [job],
          waktuSekarang: now,
        );
        expect(shownCount, 1);
      },
    );
  });

  group('NotifikasiPoller', () {
    test('interval timer adalah 30 detik', () {
      expect(NotifikasiPoller.interval, const Duration(seconds: 30));
    });

    test('timer dimulai saat login (setAuthSession) dan dihentikan saat logout',
        () {
      expect(NotifikasiPoller().isActive, isFalse);

      UserSession().setAuthSession(
        token: 'jwt-token',
        email: 'mahasiswa@unand.ac.id',
      );
      expect(NotifikasiPoller().isActive, isTrue);

      UserSession().logout();
      expect(NotifikasiPoller().isActive, isFalse);
    });

    test('tidak ada dua timer aktif bersamaan jika start dipanggil dua kali',
        () {
      final poller = NotifikasiPoller();
      poller.start();
      expect(poller.isActive, isTrue);

      poller.start();
      expect(poller.isActive, isTrue);

      poller.stop();
      expect(poller.isActive, isFalse);
    });
  });
}
