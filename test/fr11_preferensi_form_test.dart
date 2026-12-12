import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/screens/preferensi_form_screen.dart';

Future<void> _pumpForm(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(const MaterialApp(home: PreferensiFormScreen()));
  await tester.pump();
}

void main() {
  group('FR-11/FR-13 PreferensiFormScreen', () {
    testWidgets('menampilkan pilihan jenis pekerjaan dan bidang minat',
        (tester) async {
      await _pumpForm(tester);

      expect(find.textContaining('Magang'), findsWidgets);
      expect(find.textContaining('Part-time'), findsWidgets);
      expect(find.textContaining('Freelance'), findsWidgets);
      expect(find.text('Tutor & Pendidikan'), findsWidgets);
    });

    testWidgets('menolak simpan jika belum memilih jenis pekerjaan',
        (tester) async {
      await _pumpForm(tester);

      await tester.tap(find.text('Simpan Preferensi'));
      await tester.pump();

      expect(find.text('Pilih minimal 1 jenis pekerjaan.'), findsOneWidget);
    });

    testWidgets('menolak simpan jika belum memilih bidang minat',
        (tester) async {
      await _pumpForm(tester);

      await tester.tap(find.textContaining('Magang'));
      await tester.pump();
      await tester.tap(find.text('Simpan Preferensi'));
      await tester.pump();

      expect(find.text('Pilih minimal 1 bidang yang diminati.'), findsOneWidget);
    });

    testWidgets('menolak memilih bidang minat lebih dari 5', (tester) async {
      await _pumpForm(tester);

      const bidang = [
        'IT & Software Development',
        'UI/UX & Desain Grafis',
        'F&B & Barista',
        'Digital Marketing & Sosmed',
        'Administrasi & Data Entry',
        'Content Creator & Video',
      ];
      for (final b in bidang) {
        await tester.ensureVisible(find.text(b));
        await tester.tap(find.text(b));
        await tester.pump();
      }

      expect(
        find.text('Maksimal 5 bidang yang dapat dipilih.'),
        findsOneWidget,
      );
    });
  });
}
