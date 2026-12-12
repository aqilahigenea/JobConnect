import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/data/preferensi_repository.dart';

void main() {
  group('FR-14 (Delete): reset preferensi', () {
    test('reset tanpa login ditolak dengan pesan sesi berakhir', () {
      expect(
        () => PreferensiRepository().hapusPreferensi(),
        throwsA(
          isA<PreferensiException>().having(
            (e) => e.message,
            'message',
            'Sesi login berakhir. Silakan login ulang.',
          ),
        ),
      );
    });
  });
}
