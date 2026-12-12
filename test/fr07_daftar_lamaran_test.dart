import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/data/lamaran_repository.dart';

void main() {
  group('FR-07 (Read): daftar & status lamaran', () {
    test('cache kosong: lamaran tidak ditemukan berdasarkan id atau job', () {
      final repo = LamaranRepository();
      expect(repo.findById('999'), isNull);
      expect(repo.findByJobId('999'), isNull);
    });

    test('fetchAll melempar error jika koneksi gagal (simulasi)', () {
      expect(
        () => LamaranRepository().fetchAll(simulateError: true),
        throwsA(
          predicate(
            (e) => e.toString().contains('Gagal terhubung ke server'),
          ),
        ),
      );
    });

    test('fetchAll tanpa login ditolak dengan pesan sesi berakhir', () {
      // Tanpa token login, repository tidak boleh memanggil server.
      expect(
        () => LamaranRepository().fetchAll(),
        throwsA(
          isA<LamaranException>().having(
            (e) => e.message,
            'message',
            'Sesi login berakhir. Silakan login ulang.',
          ),
        ),
      );
    });
  });
}
