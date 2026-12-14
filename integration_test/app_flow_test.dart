import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:job_connect/data/user_session.dart';
import 'package:job_connect/main.dart';
import 'package:job_connect/services/api_service.dart';
import 'package:job_connect/services/local_notification_service.dart';
import 'package:job_connect/services/location_service.dart';
import 'package:job_connect/services/route_service.dart';
import 'package:job_connect/widgets/primary_button.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    UserSession().logout();

    LocalNotificationService().setTestShowHandler((job, title, body) async {});
    LocalNotificationService()
        .setTestShowPushHandler((id, title, body, jobId) async {});

    LocationService().setTestProvider(
      () async => const LocationResult(
        position: LatLng(-0.9144, 100.4582),
        status: LocationStatus.success,
      ),
    );
    RouteService().setTestProvider(
      (origin, destination) async => RouteResult(
        points: [origin, destination],
        straightLineMeters: 1200,
        isRoadRoute: false,
      ),
    );

    ApiService().setClient(
      MockClient((req) async {
        if (req.url.path == '/auth/login') {
          return http.Response(
            jsonEncode({
              'token': 'jwt-integration-token',
              'user': {
                'id': 101,
                'email': 'mahasiswa@student.unand.ac.id',
                'nama': 'Mahasiswa Uji',
              },
            }),
            200,
          );
        }
        if (req.url.path == '/jobs') {
          return http.Response(
            jsonEncode({
              'jobs': [
                {
                  'id': 1,
                  'judul': 'Flutter Developer Intern',
                  'nama_pemberi_kerja': 'PT Teknologi Padang',
                  'jenis_pekerjaan': 'Magang',
                  'bidang': 'IT & Software Development',
                  'kompensasi': 'Rp 1.500.000/bulan',
                  'alamat': 'Limau Manis, Padang',
                  'latitude': -0.9144,
                  'longitude': 100.4582,
                  'deskripsi': 'Mengembangkan aplikasi mobile Flutter.',
                  'syarat': 'Mahasiswa aktif Informatika.',
                  'kontak': 'hr@teknologipadang.id',
                  'deadline_at': '2027-01-20T23:59:59.000Z',
                  'published_at': '2026-12-10T08:00:00.000Z',
                  'status': 'dibuka',
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/jobs/1') {
          return http.Response(
            jsonEncode({
              'job': {
                'id': 1,
                'judul': 'Flutter Developer Intern',
                'nama_pemberi_kerja': 'PT Teknologi Padang',
                'jenis_pekerjaan': 'Magang',
                'bidang': 'IT & Software Development',
                'kompensasi': 'Rp 1.500.000/bulan',
                'alamat': 'Limau Manis, Padang',
                'latitude': -0.9144,
                'longitude': 100.4582,
                'deskripsi': 'Mengembangkan aplikasi mobile Flutter.',
                'syarat': 'Mahasiswa aktif Informatika.',
                'kontak': 'hr@teknologipadang.id',
                'deadline_at': '2027-01-20T23:59:59.000Z',
                'published_at': '2026-12-10T08:00:00.000Z',
                'status': 'dibuka',
              },
            }),
            200,
          );
        }
        if (req.url.path == '/preferences') {
          return http.Response(
            jsonEncode({
              'preferences': {
                'job_types': [
                  {'id': 1, 'nama': 'Magang'},
                ],
                'fields': [
                  {'id': 1, 'nama': 'IT & Software Development'},
                ],
                'updated_at': '2026-12-14T00:00:00.000Z',
              },
            }),
            200,
          );
        }
        if (req.url.path == '/notifications/sync') {
          return http.Response(
            jsonEncode({'server_time': '2026-12-14T00:00:00.000Z'}),
            200,
          );
        }
        if (req.url.path == '/notifications') {
          return http.Response(jsonEncode({'notifications': []}), 200);
        }
        return http.Response('{}', 200);
      }),
    );
  });

  tearDown(() {
    UserSession().logout();
    ApiService().setClient(http.Client());
    LocationService().setTestProvider(null);
    RouteService().setTestProvider(null);
    LocalNotificationService().setTestShowHandler(null);
    LocalNotificationService().setTestShowPushHandler(null);
  });

  testWidgets('Alur end-to-end: Login -> Home -> Detail -> Profil -> Logout',
      (WidgetTester tester) async {
    await tester.pumpWidget(const JobConnectApp());
    await tester.pumpAndSettle(const Duration(seconds: 3));

    if (find.text('Profil').evaluate().isNotEmpty) {
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Logout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();
    }

    if (find.text('Mulai').evaluate().isNotEmpty) {
      await tester.tap(find.text('Mulai'));
      await tester.pumpAndSettle();
    } else if (find.text('Masuk').evaluate().isNotEmpty &&
        find.byType(EditableText).evaluate().isEmpty) {
      await tester.tap(find.text('Masuk').first);
      await tester.pumpAndSettle();
    }

    final fields = find.byType(EditableText);
    expect(fields, findsAtLeastNWidgets(2));
    await tester.enterText(fields.at(0), 'mahasiswa@student.unand.ac.id');
    await tester.enterText(fields.at(1), 'password123');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();

    expect(find.text('Flutter Developer Intern'), findsAtLeastNWidgets(1));
    expect(UserSession().isApiAuthenticated, isTrue);

    await tester.tap(find.text('Flutter Developer Intern').first);
    await tester.pumpAndSettle();
    expect(find.text('PT Teknologi Padang'), findsAtLeastNWidgets(1));

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Mahasiswa Uji'), findsAtLeastNWidgets(1));

    await tester.tap(find.byTooltip('Logout'));
    await tester.pumpAndSettle();
    expect(find.text('Keluar dari akun?'), findsOneWidget);

    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    expect(UserSession().isApiAuthenticated, isFalse);
    expect(find.byType(PrimaryButton), findsOneWidget);
  });
}