import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/data/preferensi_repository.dart';
import 'package:job_connect/models/preferensi.dart';

void main() {
  group('FR-12 (Read): lihat preferensi', () {
    test('tanpa login, preferensi yang belum pernah diatur bernilai null', () async {
      final hasil = await PreferensiRepository().getPreferensi();
      expect(hasil, isNull);
    });

    test('model Preferensi dengan kedua daftar kosong dianggap kosong', () {
      final p = Preferensi(
        userId: '2411521005',
        namaPengguna: 'Qeel',
        programStudi: 'Sistem Informasi',
        jenisPekerjaan: const [],
        bidangMinat: const [],
        updatedAt: DateTime(2026, 12, 12),
      );
      expect(p.isEmpty, isTrue);
    });

    test('model Preferensi dengan isi tidak dianggap kosong', () {
      final p = Preferensi(
        userId: '2411521005',
        namaPengguna: 'Qeel',
        programStudi: 'Sistem Informasi',
        jenisPekerjaan: const ['Magang (Internship)'],
        bidangMinat: const ['IT & Software Development'],
        updatedAt: DateTime(2026, 12, 12),
      );
      expect(p.isEmpty, isFalse);
      expect(p.jenisPekerjaan, contains('Magang (Internship)'));
    });
  });
}
