import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/data/preferensi_repository.dart';

void main() {
  group('FR-13 (Update): ubah preferensi', () {
    test('ubah menolak jika jenis pekerjaan kosong', () {
      expect(
        () => PreferensiRepository().ubahPreferensi(
          jenisPekerjaan: const [],
          bidangMinat: const ['IT & Software Development'],
        ),
        throwsA(isA<PreferensiException>()),
      );
    });

    test('ubah menolak jika bidang minat lebih dari 5', () {
      expect(
        () => PreferensiRepository().ubahPreferensi(
          jenisPekerjaan: const ['Freelance (Proyek Lepas)'],
          bidangMinat: const ['A', 'B', 'C', 'D', 'E', 'F'],
        ),
        throwsA(isA<PreferensiException>()),
      );
    });
  });
}
