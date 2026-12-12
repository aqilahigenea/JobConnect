import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/data/preferensi_repository.dart';
import 'package:job_connect/models/preferensi.dart';

void main() {
  group('FR-11/FR-13 PreferensiRepository: validasi input', () {
    // Validasi dilakukan sebelum memanggil server, jadi tes ini tidak butuh login.
    test('menolak jika jenis pekerjaan kosong', () {
      expect(
        () => PreferensiRepository().simpanPreferensi(
          jenisPekerjaan: const [],
          bidangMinat: const ['IT & Software Development'],
        ),
        throwsA(isA<PreferensiException>()),
      );
    });

    test('menolak jika bidang minat kosong', () {
      expect(
        () => PreferensiRepository().simpanPreferensi(
          jenisPekerjaan: const ['Part-time (Paruh Waktu)'],
          bidangMinat: const [],
        ),
        throwsA(isA<PreferensiException>()),
      );
    });

    test('menolak jika bidang minat lebih dari 5', () {
      expect(
        () => PreferensiRepository().simpanPreferensi(
          jenisPekerjaan: const ['Magang (Internship)'],
          bidangMinat: const ['A', 'B', 'C', 'D', 'E', 'F'],
        ),
        throwsA(isA<PreferensiException>()),
      );
    });
  });

  group('FR-12 Preferensi model', () {
    test('isEmpty bernilai true jika kedua daftar kosong', () {
      final p = Preferensi(
        userId: '1',
        namaPengguna: 'Qeel',
        programStudi: 'SI',
        jenisPekerjaan: const [],
        bidangMinat: const [],
        updatedAt: DateTime(2026),
      );
      expect(p.isEmpty, isTrue);
    });
  });
}
