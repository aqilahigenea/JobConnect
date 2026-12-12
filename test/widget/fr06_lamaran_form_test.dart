import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/models/job.dart';
import 'package:job_connect/screens/lamaran_form_screen.dart';

const _job = Job(
  id: '1',
  title: 'Barista & Kasir',
  company: 'Cafe Unit Biologi',
  location: 'Limau Manis, Padang',
  type: 'Paruh Waktu',
  description: 'Melayani pelanggan',
  salary: 'Rp 1.200.000',
  postedAgo: 'Hari ini',
  match: 80,
);

void main() {
  group('FR-06 LamaranFormScreen: validasi form', () {
    testWidgets('form kosong menampilkan pesan validasi saat dikirim',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(home: LamaranFormScreen(job: _job)),
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Kirim Lamaran'));
      await tester.tap(find.text('Kirim Lamaran'));
      await tester.pump();

      expect(find.text('Nama lengkap wajib diisi'), findsOneWidget);
      expect(find.text('CV wajib dilampirkan'), findsOneWidget);
    });
  });
}
