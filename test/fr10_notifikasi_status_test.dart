import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/models/notifikasi.dart';

void main() {
  group('FR-10: notifikasi perubahan status lamaran', () {
    final notif = NotifikasiItem(
      id: 'N1',
      userId: '2411521005',
      jenis: JenisNotifikasi.statusLamaran,
      judul: 'Status Lamaran Diterima',
      pesan: 'Lamaran Anda untuk Barista & Kasir diterima.',
      waktu: DateTime(2026, 12, 12, 9),
      idTujuan: 'L1',
      isRead: false,
    );

    test('notifikasi status lamaran memakai jenis statusLamaran', () {
      expect(notif.jenis, JenisNotifikasi.statusLamaran);
    });

    test('notifikasi baru belum dibaca', () {
      expect(notif.isRead, isFalse);
    });

    test('copyWith menandai notifikasi sudah dibaca tanpa mengubah isi', () {
      final dibaca = notif.copyWith(isRead: true);
      expect(dibaca.isRead, isTrue);
      expect(dibaca.id, notif.id);
      expect(dibaca.idTujuan, notif.idTujuan);
      expect(dibaca.judul, notif.judul);
    });
  });
}
