import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/main.dart';
import 'package:job_connect/screens/forgot_password_screen.dart';
import 'package:job_connect/screens/login_screen.dart';

void main() {
  testWidgets(
    'LoginScreen navigates to ForgotPasswordScreen with prefilled email and returns',
    (WidgetTester tester) async {
      await tester.pumpWidget(const JobConnectApp());
      expect(find.byType(LoginScreen), findsOneWidget);

      // Isi email di halaman login sebelum mengetuk Lupa Kata Sandi?
      await tester.enterText(
        find.byType(TextField).first,
        'mahasiswa@unand.ac.id',
      );
      await tester.pump();

      final forgotLink = find.text('Lupa Kata Sandi?');
      await tester.ensureVisible(forgotLink);
      await tester.tap(forgotLink);
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('mahasiswa@unand.ac.id'), findsOneWidget);

      // Submit untuk mengirim tautan reset
      final sendButton = find.text('Kirim Tautan Reset');
      await tester.ensureVisible(sendButton);
      await tester.tap(sendButton);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(find.text('Tautan Reset Terkirim'), findsOneWidget);

      // Kembali ke halaman masuk
      final backButton = find.text('Kembali ke Masuk');
      await tester.ensureVisible(backButton);
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('mahasiswa@unand.ac.id'), findsOneWidget);
    },
  );

  testWidgets(
    'ForgotPasswordScreen validates empty and invalid email',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: ForgotPasswordScreen()),
      );

      final sendButton = find.text('Kirim Tautan Reset');
      await tester.ensureVisible(sendButton);
      await tester.tap(sendButton);
      await tester.pump();

      expect(find.text('Email wajib diisi'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'bukan-email');
      await tester.pump();

      expect(find.text('Format email tidak valid'), findsOneWidget);
    },
  );
}
