import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/job.dart';

/// Service notifikasi lokal sistem HP (Android/iOS notification tray) untuk FR-05.
class LocalNotificationService {
  static final LocalNotificationService _instance =
      LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  static const String _channelId = 'jobconnect_deadline_channel';
  static const String _channelName = 'Pengingat Batas Akhir Lowongan';
  static const String _channelDescription =
      'Notifikasi pengingat lowongan yang akan ditutup dalam 24 jam (FR-05).';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Map<String, Job> _notifiedJobs = {};

  bool _initialized = false;
  void Function(String jobId)? _onNotificationTap;
  Future<void> Function(Job job, String title, String body)? _testShowHandler;
  Future<void> Function(int id, String title, String body, String? jobId)?
      _testShowPushHandler;

  /// Hook khusus untuk pengujian otomatis tanpa plugin native.
  void setTestShowHandler(
    Future<void> Function(Job job, String title, String body)? handler,
  ) {
    _testShowHandler = handler;
  }

  /// Hook khusus untuk pengujian otomatis [showPush] tanpa plugin native.
  void setTestShowPushHandler(
    Future<void> Function(int id, String title, String body, String? jobId)?
        handler,
  ) {
    _testShowPushHandler = handler;
  }

  /// Ambil objek Job yang tersimpan saat notifikasi dibuat.
  Job? getCachedJob(String jobId) => _notifiedJobs[jobId];

  Future<void> initialize({
    void Function(String jobId)? onNotificationTap,
  }) async {
    _onNotificationTap = onNotificationTap;
    if (_initialized || _testShowHandler != null) return;

    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          final jobId = response.payload;
          if (jobId != null && jobId.isNotEmpty) {
            _onNotificationTap?.call(jobId);
          }
        },
      );

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl =
            _plugin.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidImpl?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDescription,
            importance: Importance.max,
          ),
        );
        await androidImpl?.requestNotificationsPermission();
      }

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        _onNotificationTap?.call(launchPayload);
      }

      _initialized = true;
    } catch (_) {
      // Abaikan jika platform tidak mendukung / dalam environment widget test
    }
  }

  Future<void> requestPermissionIfNeeded() async {
    if (_testShowHandler != null) return;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }
    } catch (_) {
      // Abaikan saat test
    }
  }

  /// Tampilkan notifikasi pengingat batas akhir lowongan di notification tray HP.
  Future<void> showDeadlineNotification({
    required Job job,
    required String title,
    required String body,
  }) async {
    _notifiedJobs[job.id] = job;

    if (_testShowHandler != null) {
      await _testShowHandler!(job, title, body);
      return;
    }

    if (!_initialized) {
      await initialize(onNotificationTap: _onNotificationTap);
    }

    try {
      final notifId = ('fr05-${job.id}').hashCode & 0x7fffffff;
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        ticker: 'Pengingat Lowongan JobConnect',
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _plugin.show(
        id: notifId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: job.id,
      );
    } catch (e) {
      // Tetap aman jika dijalankan di widget test tanpa channel native
      debugPrint('FR-05 gagal menampilkan pop-up: $e');
    }

  }
  Future<void> showPush({
    required int id,
    required String title,
    required String body,
    String? jobId,
  }) async {
    if (_testShowPushHandler != null) {
      await _testShowPushHandler!(id, title, body, jobId);
      return;
    }
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      payload: jobId,
    );
  }

}
