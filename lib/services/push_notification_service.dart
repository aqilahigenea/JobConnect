import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../data/job_repository.dart';
import '../data/notifikasi_repository.dart';
import '../data/user_session.dart';
import '../models/job.dart';
import '../routes/app_routes.dart';
import 'api_service.dart';
import 'local_notification_service.dart';

/// Handler pesan saat aplikasi berada di background atau sudah ditutup.
/// Harus fungsi top-level dengan anotasi ini (aturan dari modul Pertemuan 3).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Pesan background: ${message.messageId} ${message.data}');
}

/// Push notification FCM (FR-10 status lamaran, FR-15 lowongan baru).
/// Notifikasi dibuat dan dikirim oleh server; aplikasi hanya menerima,
/// menampilkan, dan menavigasi saat notifikasi ditekan.
class PushNotificationService {
  PushNotificationService(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);
  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  /// Notifikasi yang ditekan sebelum login, dibuka setelah masuk Home.
  RemoteMessage? _pending;

  StreamSubscription<String>? _registrationSub;
  StreamSubscription<RemoteMessage>? _messageSub;
  StreamSubscription<RemoteMessage>? _openedSub;

  /// Dipanggil sekali di main() sebelum runApp.
  Future<void> init() async {
    final settings = await _messaging.requestPermission();
    authorizationStatus.value = settings.authorizationStatus;
    _listen(); // berlangganan onRegistered SEBELUM register()
    try {
      await _messaging.register();
    } catch (e) {
      debugPrint('Gagal registrasi ke FCM: $e');
    }
  }

  /// Dipanggil Home setelah login: kirim ID ke server, lalu buka
  /// notifikasi yang tadi tertunda.
  Future<void> registerDevice() async {
    final session = UserSession();
    if (!session.isApiAuthenticated) return;

    final pending = _pending;
    _pending = null;
    if (pending != null) await _handleTap(pending);

    final id = installationId.value;
    if (id == null) return;
    try {
      await ApiService().registerDevice(session.token!, id);
    } catch (e) {
      debugPrint('Gagal mendaftarkan perangkat: $e');
    }
  }

  /// Lepas ID perangkat dari server sebelum logout.
  Future<void> unregisterDevice() async {
    final session = UserSession();
    final id = installationId.value;
    if (!session.isApiAuthenticated || id == null) return;
    try {
      await ApiService().unregisterDevice(session.token!, id);
    } catch (e) {
      debugPrint('Gagal melepas perangkat: $e');
    }
  }

  void _listen() {
    _registrationSub = _messaging.onRegistered.listen(
      (id) async {
        installationId.value = id;
        debugPrint('Firebase Installation ID: $id');
        final session = UserSession();
        if (!session.isApiAuthenticated) return;
        try {
          await ApiService().registerDevice(session.token!, id);
        } catch (e) {
          debugPrint('Gagal mendaftarkan perangkat: $e');
        }
      },
      onError: (Object e) => debugPrint('Gagal registrasi ke FCM: $e'),
    );

    // Aplikasi sedang terbuka: sistem tidak menampilkan notifikasi,
    // jadi tampilkan SnackBar dan segarkan daftar notifikasi di layar.
    _messageSub = FirebaseMessaging.onMessage.listen((message) {
      debugPrint('Data pesan: ${message.data}');
      LocalNotificationService().showPush(
  id: message.hashCode & 0x7fffffff,
  title: message.notification?.title ?? 'Notifikasi baru',
  body: message.notification?.body ?? '',
  jobId: message.data['type'] == 'status_lamaran'
      ? null
      : message.data['targetId'] ?? message.data['itemId'],
);
    });
    // Notifikasi ditekan saat aplikasi di background.
    _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
  }

  /// Notifikasi yang membuka aplikasi dari keadaan tertutup.
  /// Dipanggil setelah frame pertama (bukan di main sebelum runApp),
  /// karena navigatorKey belum punya state sebelum aplikasi digambar.
  Future<void> handleInitialMessage() async {
    final initial = await _messaging.getInitialMessage();
    if (initial != null) await _handleTap(initial);
  }

  void _showInAppBanner(RemoteMessage message) {
    final ctx = navigatorKey.currentState?.overlay?.context;
    if (ctx == null) return;
    final title = message.notification?.title ?? 'Notifikasi baru';
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(title),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Lihat',
          onPressed: () => _handleTap(message),
        ),
      ),
    );
  }

  /// Membaca payload data lalu berpindah ke layar yang sesuai.
  Future<void> _handleTap(RemoteMessage message) async {
    final type = message.data['type'];
    final targetId = message.data['targetId'] ?? message.data['itemId'];

    if (!UserSession().isApiAuthenticated) {
      _pending = message;
      return;
    }

    // FR-10: status lamaran -> daftar lamaran
    if (type == 'status_lamaran') {
      navigatorKey.currentState?.pushNamed(AppRoutes.lamaranList);
      return;
    }

    // FR-15 (dan pengingat deadline): lowongan -> detail lowongan
    if ((type == 'detail' || type == 'lowongan_baru' || type == 'deadline') &&
        targetId != null) {
      Job? job = JobRepository().findById(targetId);
      if (job == null) {
        try {
          job = await JobRepository().fetchJobDetail(targetId);
        } catch (_) {
          job = null;
        }
      }
      if (job == null) return;
      navigatorKey.currentState?.pushNamed(AppRoutes.detail, arguments: job);
      return;
    }

    debugPrint('Notifikasi tanpa data navigasi: ${message.data}');
  }

  void dispose() {
    _registrationSub?.cancel();
    installationId.dispose();
    authorizationStatus.dispose();
    _messageSub?.cancel();
    _openedSub?.cancel();
  }
}