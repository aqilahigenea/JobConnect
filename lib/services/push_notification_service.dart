import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Pesan background: ${message.messageId} ${message.data}');
}

class PushNotificationService {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);
  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  final StreamController<String> _installationIdController =
      StreamController<String>.broadcast();
  final StreamController<RemoteMessage> _foregroundMessageController =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<RemoteMessage> _messageOpenedController =
      StreamController<RemoteMessage>.broadcast();

  Stream<String> get onInstallationId => _installationIdController.stream;
  Stream<RemoteMessage> get onForegroundMessage =>
      _foregroundMessageController.stream;
  Stream<RemoteMessage> get onMessageOpened => _messageOpenedController.stream;

  StreamSubscription<String>? _registrationSub;
  StreamSubscription<RemoteMessage>? _messageSub;
  StreamSubscription<RemoteMessage>? _openedSub;

  Future<void> init() async {
    final settings = await _messaging.requestPermission();
    authorizationStatus.value = settings.authorizationStatus;

    _registrationSub = _messaging.onRegistered.listen(
      (id) {
        installationId.value = id;
        debugPrint('Firebase Installation ID: $id');
        _installationIdController.add(id);
      },
      onError: (Object e) => debugPrint('Gagal registrasi ke FCM: $e'),
    );

    _messageSub = FirebaseMessaging.onMessage.listen((message) {
      debugPrint('Pesan saat aplikasi terbuka: ${message.data}');
      _foregroundMessageController.add(message);
    });

    _openedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _messageOpenedController.add(message);
    });

    try {
      await _messaging.register();
    } catch (e) {
      debugPrint('Gagal registrasi ke FCM: $e');
    }
  }

  Future<RemoteMessage?> getInitialMessage() => _messaging.getInitialMessage();

  void dispose() {
    _registrationSub?.cancel();
    _messageSub?.cancel();
    _openedSub?.cancel();
    _installationIdController.close();
    _foregroundMessageController.close();
    _messageOpenedController.close();
    installationId.dispose();
    authorizationStatus.dispose();
  }
}
