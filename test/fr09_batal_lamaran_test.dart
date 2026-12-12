import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/data/lamaran_repository.dart';

void main() {
  group('FR-09 (Delete): batalkan lamaran', () {
    test('batal melempar error jika koneksi gagal (simulasi)', () {
      expect(
        () => LamaranRepository().delete('1', simulateError: true),
        throwsA(isA<Exception>()),
      );
    });

    test('batal lamaran yang tidak ada di cache ditolak', () {
      expect(
        () => LamaranRepository().delete('tidak-ada'),
        throwsA(
          isA<LamaranException>().having(
            (e) => e.message,
            'message',
            'Lamaran tidak ditemukan.',
          ),
        ),
      );
    });
  });
}
