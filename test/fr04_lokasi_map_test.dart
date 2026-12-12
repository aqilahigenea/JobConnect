import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:job_connect/data/job_repository.dart';
import 'package:job_connect/models/job.dart';
import 'package:job_connect/screens/detail_screen.dart';
import 'package:job_connect/services/location_service.dart';
import 'package:job_connect/services/route_service.dart';
import 'package:latlong2/latlong.dart';

void main() {
  tearDown(() {
    LocationService().setTestProvider(null);
    RouteService().setTestProvider(null);
    RouteService().setClient(http.Client());
  });

  group('FR-04 Model & Parsing API JobConnect', () {
    test('Job memiliki koordinat latitude dan longitude default', () {
      const job = Job(
        id: 'test',
        title: 'Tester',
        company: 'Company',
        location: 'Padang',
        type: 'Magang',
        description: 'Testing',
        salary: '1 jt',
        postedAgo: 'Hari ini',
        match: 90,
      );

      expect(job.latitude, -0.9471);
      expect(job.longitude, 100.4172);
      expect(job.isRemote, isFalse);
    });

    test('Job.fromApiJson memetakan lowongan on-site dari database API', () {
      final apiJob = Job.fromApiJson({
        'id': 8,
        'judul': 'Staf IT Support Magang',
        'nama_pemberi_kerja': 'Klinik Sehat Bersama Padang',
        'deskripsi': 'Membantu tim IT klinik.',
        'syarat': 'Mahasiswa IT semester 3. Memahami jaringan komputer.',
        'kompensasi': 'Uang saku Rp 800.000/bulan',
        'job_type_nama': 'Magang',
        'field_nama': 'IT',
        'alamat': 'Jl. Khatib Sulaiman No. 77, Padang Utara, Kota Padang',
        'latitude': '-0.9270000',
        'longitude': '100.3690000',
        'kontak': 'WA: 0811-6677-8899 (Pak Dedi – HRD)',
        'deadline_at': '2026-12-07T09:25:44.000Z',
        'status': 'dibuka',
      });

      expect(apiJob.id, '8');
      expect(apiJob.title, 'Staf IT Support Magang');
      expect(apiJob.company, 'Klinik Sehat Bersama Padang');
      expect(apiJob.latitude, closeTo(-0.927, 0.0001));
      expect(apiJob.longitude, closeTo(100.369, 0.0001));
      expect(apiJob.isRemote, isFalse);
      expect(apiJob.requirements.length, 2);
      expect(apiJob.contactName, 'Pak Dedi – HRD');
      expect(apiJob.contactPhone, 'WA: 0811-6677-8899');
    });

    test('Job.fromApiJson mendeteksi lowongan remote dari database API', () {
      final remoteApiJob = Job.fromApiJson({
        'id': 2,
        'judul': 'Desainer Konten Media Sosial',
        'nama_pemberi_kerja': 'Warung Kopi Minang Digital',
        'deskripsi': 'Kerja remote, deadline mingguan.',
        'kompensasi': 'Rp 150.000/konten',
        'job_type_nama': 'Freelance',
        'field_nama': 'Desain',
        'alamat': 'Remote – berbasis di Padang Utara, Kota Padang',
        'latitude': '-0.9280000',
        'longitude': '100.3620000',
        'status': 'dibuka',
      });

      expect(remoteApiJob.isRemote, isTrue);
      expect(remoteApiJob.location, 'Remote');
    });

    test('Data dummy di JobRepository memiliki koordinat lokasi yang valid',
        () async {
      final repo = JobRepository();
      final jobs = await repo.fetchJobs();

      expect(jobs.isNotEmpty, isTrue);
      for (final job in jobs) {
        expect(job.latitude, lessThan(0.0));
        expect(job.longitude, greaterThan(100.0));
      }
    });
  });

  group('FR-04 Perhitungan Jarak Garis Lurus & Rute OSRM', () {
    test('Menghitung dan memformat jarak garis lurus secara akurat', () {
      const origin = LatLng(-0.9146, 100.4586);
      const destination = LatLng(-0.9270, 100.3690);

      final meters =
          RouteService.calculateStraightLineMeters(origin, destination);
      expect(meters, greaterThan(9500));
      expect(meters, lessThan(11000));
      expect(RouteService.formatDistance(meters), endsWith('km'));
      expect(RouteService.formatDistance(650), '650 m');
    });

    test('RouteService mem-parsing rute GeoJSON OSRM dengan benar', () async {
      RouteService().setClient(
        MockClient((request) async {
          expect(request.url.host, 'router.project-osrm.org');
          return http.Response(
            jsonEncode({
              'code': 'Ok',
              'routes': [
                {
                  'distance': 12773.9,
                  'duration': 955.3,
                  'geometry': {
                    'type': 'LineString',
                    'coordinates': [
                      [100.4586, -0.9146],
                      [100.4100, -0.9200],
                      [100.3690, -0.9270],
                    ],
                  },
                }
              ],
            }),
            200,
          );
        }),
      );

      final result = await RouteService().fetchRoute(
        origin: const LatLng(-0.9146, 100.4586),
        destination: const LatLng(-0.9270, 100.3690),
      );

      expect(result.isRoadRoute, isTrue);
      expect(result.points.length, 3);
      expect(result.routeDistanceMeters, closeTo(12773.9, 0.1));
      expect(result.durationSeconds, closeTo(955.3, 0.1));
    });

    test('RouteService menyambungkan ujung garis tepat ke origin dan destination',
        () async {
      const origin = LatLng(-0.9146, 100.4586);
      const destination = LatLng(-0.9270, 100.3690);

      RouteService().setClient(
        MockClient((_) async {
          return http.Response(
            jsonEncode({
              'code': 'Ok',
              'routes': [
                {
                  'distance': 12773.9,
                  'duration': 955.3,
                  'geometry': {
                    'type': 'LineString',
                    'coordinates': [
                      [100.4580, -0.9140], // agak bergeser dari origin
                      [100.4100, -0.9200],
                      [100.3685, -0.9265], // agak bergeser dari destination
                    ],
                  },
                }
              ],
            }),
            200,
          );
        }),
      );

      final result = await RouteService().fetchRoute(
        origin: origin,
        destination: destination,
      );

      expect(result.points.first, origin);
      expect(result.points.last, destination);
    });

    test('RouteService fallback ke garis lurus jika OSRM gagal', () async {
      RouteService().setClient(
        MockClient((_) async => http.Response('error', 500)),
      );

      const origin = LatLng(-0.9146, 100.4586);
      const destination = LatLng(-0.9270, 100.3690);
      final result = await RouteService().fetchRoute(
        origin: origin,
        destination: destination,
      );

      expect(result.isRoadRoute, isFalse);
      expect(result.points, [origin, destination]);
    });
  });

  group('FR-04 UI Peta DetailScreen: Remote vs Tempat Kerja', () {
    const remoteJob = Job(
      id: '2',
      title: 'Desainer Konten Media Sosial',
      company: 'Warung Kopi Minang Digital',
      location: 'Remote',
      type: 'Freelance',
      description: 'Kerja remote, deadline mingguan.',
      salary: 'Rp 150.000/konten',
      postedAgo: '1 hari lalu',
      match: 95,
      officeName: 'Warung Kopi Minang Digital (Remote)',
      fullAddress: 'Remote – berbasis di Padang Utara, Kota Padang',
      latitude: -0.9280,
      longitude: 100.3620,
    );

    const onsiteJob = Job(
      id: '8',
      title: 'Staf IT Support Magang',
      company: 'Klinik Sehat Bersama Padang',
      location: 'Padang',
      type: 'Magang',
      description: 'Membantu tim IT klinik.',
      salary: 'Rp 800.000/bulan',
      postedAgo: '1 hari lalu',
      match: 90,
      officeName: 'Klinik Sehat Bersama Padang',
      fullAddress: 'Jl. Khatib Sulaiman No. 77, Padang Utara, Kota Padang',
      latitude: -0.9270,
      longitude: 100.3690,
    );

    testWidgets(
        'Pekerjaan Remote hanya menampilkan posisi GPS pengguna saat ini tanpa rute & pin kantor',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      LocationService().setTestProvider(
        () async => const LocationResult(
          position: LatLng(-0.9146, 100.4586),
          status: LocationStatus.success,
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: DetailScreen(item: remoteJob),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('Kerja Remote • Posisi Anda saat ini'), findsOneWidget);
      expect(find.text('Posisi Anda'), findsOneWidget);
      expect(find.text('Perbarui Posisi Saat Ini'), findsOneWidget);

      // Tidak ada rute polyline dan tidak ada pin tempat kerja / jarak rute
      expect(find.byType(PolylineLayer), findsNothing);
      expect(find.byIcon(Icons.location_on), findsNothing);
      expect(find.text('Jarak Garis Lurus'), findsNothing);
    });

    testWidgets(
        'Pekerjaan Remote menampilkan prompt GPS saat izin lokasi ditolak',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      LocationService().setTestProvider(
        () async => const LocationResult(
          status: LocationStatus.permissionDenied,
          message: 'Izin lokasi ditolak.',
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: DetailScreen(item: remoteJob),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aktifkan / Izinkan GPS'), findsOneWidget);
    });

    testWidgets(
        'Pekerjaan dengan tempat kerja menampilkan jarak garis lurus (FR-04) & rute dari GPS ke tempat kerja',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      LocationService().setTestProvider(
        () async => const LocationResult(
          position: LatLng(-0.9146, 100.4586),
          status: LocationStatus.success,
        ),
      );

      RouteService().setTestProvider((origin, destination) async {
        return RouteResult(
          points: [
            origin,
            const LatLng(-0.9210, 100.4100),
            destination,
          ],
          straightLineMeters: 10050,
          routeDistanceMeters: 12800,
          durationSeconds: 960,
          isRoadRoute: true,
        );
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: DetailScreen(item: onsiteJob),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lokasi Tempat Kerja'), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);

      // Menampilkan rute PolylineLayer + kedua marker (user GPS & tempat kerja)
      expect(find.byType(PolylineLayer), findsOneWidget);
      expect(find.text('Posisi Anda'), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsOneWidget);
      expect(find.text('Klinik Sehat Bersama Padang'), findsWidgets);

      // Menampilkan jarak garis lurus (FR-04) & estimasi rute
      expect(find.text('Jarak Garis Lurus'), findsOneWidget);
      expect(find.text('10.1 km'), findsOneWidget);
      expect(find.text('Estimasi Rute'), findsOneWidget);
      expect(find.text('12.8 km (± 16 mnt)'), findsOneWidget);

      // Tombol rute Google Maps
      expect(find.text('Buka Rute di Google Maps'), findsOneWidget);

      // Ketuk pin tempat kerja untuk toggle tooltip
      await tester.tap(find.byIcon(Icons.location_on).first);
      await tester.pumpAndSettle();
    });
  });
}
