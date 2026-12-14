import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'data/auth_repository.dart';
import 'data/job_repository.dart';
import 'data/notifikasi_repository.dart';
import 'data/user_session.dart';
import 'firebase_options.dart';
import 'models/job.dart';
import 'models/notifikasi.dart';
import 'routes/app_routes.dart';
import 'services/local_notification_service.dart';
import 'services/push_notification_service.dart';
import 'theme/app_colors.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

final PushNotificationService pushNotificationService = PushNotificationService();

class AppCoordinator {
  AppCoordinator({
    required this.navigatorKey,
    required this.pushService,
    AuthRepository? authRepository,
    JobRepository? jobRepository,
    NotifikasiRepository? notifikasiRepository,
    LocalNotificationService? localNotificationService,
  })  : _authRepo = authRepository ?? AuthRepository(),
        _jobRepo = jobRepository ?? JobRepository(),
        _notifRepo = notifikasiRepository ?? NotifikasiRepository(),
        _localNotif = localNotificationService ?? LocalNotificationService();

  final GlobalKey<NavigatorState> navigatorKey;
  final PushNotificationService pushService;
  final AuthRepository _authRepo;
  final JobRepository _jobRepo;
  final NotifikasiRepository _notifRepo;
  final LocalNotificationService _localNotif;

  RemoteMessage? _pendingTap;
  StreamSubscription<String>? _idSub;
  StreamSubscription<RemoteMessage>? _fgSub;
  StreamSubscription<RemoteMessage>? _openSub;
  StreamSubscription<NotifikasiItem>? _notifSub;

  void start() {
    _idSub = pushService.onInstallationId.listen((id) async {
      if (!_authRepo.isApiAuthenticated) return;
      try {
        await _authRepo.registerDevice(id);
      } catch (e) {
        debugPrint('Gagal mendaftarkan perangkat: $e');
      }
    });

    _fgSub = pushService.onForegroundMessage.listen((_) {
      _notifRepo.sinkronkan(force: true);
    });

    _openSub = pushService.onMessageOpened.listen(_handlePushTap);

    _notifSub = _notifRepo.onNotifikasiBaru.listen((n) {
      if (n.jenis == JenisNotifikasi.pengingatBatasAkhir) return;
      unawaited(
        _localNotif
            .showPush(
              id: n.id.hashCode & 0x7fffffff,
              title: n.judul,
              body: n.pesan,
              jobId: n.jenis == JenisNotifikasi.statusLamaran
                  ? 'lamaran'
                  : n.idTujuan,
            )
            .catchError((_) {}),
      );
    });
  }

  Future<void> handleInitialMessage() async {
    final initial = await pushService.getInitialMessage();
    if (initial != null) await _handlePushTap(initial);
  }

  Future<void> registerDeviceIfAuthenticated() async {
    if (!_authRepo.isApiAuthenticated) return;

    final pending = _pendingTap;
    _pendingTap = null;
    if (pending != null) await _handlePushTap(pending);

    final id = pushService.installationId.value;
    if (id == null) return;
    try {
      await _authRepo.registerDevice(id);
    } catch (e) {
      debugPrint('Gagal mendaftarkan perangkat: $e');
    }
  }

  Future<void> unregisterDeviceIfAuthenticated() async {
    final id = pushService.installationId.value;
    if (!_authRepo.isApiAuthenticated || id == null) return;
    try {
      await _authRepo.unregisterDevice(id);
    } catch (e) {
      debugPrint('Gagal melepas perangkat: $e');
    }
  }

  Future<void> _handlePushTap(RemoteMessage message) async {
    final type = message.data['type'];
    final targetId = message.data['targetId'] ?? message.data['itemId'];

    if (!_authRepo.isApiAuthenticated) {
      _pendingTap = message;
      return;
    }

    if (type == 'status_lamaran') {
      navigatorKey.currentState?.pushNamed(AppRoutes.lamaranList);
      return;
    }

    if ((type == 'detail' || type == 'lowongan_baru' || type == 'deadline') &&
        targetId != null) {
      Job? job = _jobRepo.findById(targetId);
      if (job == null) {
        try {
          job = await _jobRepo.fetchJobDetail(targetId);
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
    _idSub?.cancel();
    _fgSub?.cancel();
    _openSub?.cancel();
    _notifSub?.cancel();
  }
}

final AppCoordinator appCoordinator = AppCoordinator(
  navigatorKey: appNavigatorKey,
  pushService: pushNotificationService,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  appCoordinator.start();
  await pushNotificationService.init();
  final hasSession = await AuthRepository().restoreSession();
  runApp(JobConnectApp(
    initialRoute: hasSession ? AppRoutes.home : AppRoutes.login,
  ));

  WidgetsBinding.instance.addPostFrameCallback(
    (_) => appCoordinator.handleInitialMessage(),
  );
}

class JobConnectApp extends StatefulWidget {
  const JobConnectApp({
    super.key,
    this.initialRoute = AppRoutes.login,
  });

  final String initialRoute;

  @override
  State<JobConnectApp> createState() => _JobConnectAppState();
}

class _JobConnectAppState extends State<JobConnectApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LocalNotificationService().initialize(
        onNotificationTap: _handleSystemNotificationTap,
      );
    });
  }

  Future<void> _handleSystemNotificationTap(String jobId) async {
    if (jobId == 'lamaran') {
      appNavigatorKey.currentState?.pushNamed(AppRoutes.lamaranList);
      return;
    }

    Job? job = LocalNotificationService().getCachedJob(jobId) ??
        JobRepository().findById(jobId);

    if (job == null && UserSession().isApiAuthenticated) {
      try {
        job = await JobRepository().fetchJobDetail(jobId);
      } catch (_) {}
    }

    if (job == null) return;

    NotifikasiRepository().tandaiDibacaByTujuan(jobId);
    appNavigatorKey.currentState?.pushNamed(
      AppRoutes.detail,
      arguments: job,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'JobConnect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryButton),
        scaffoldBackgroundColor: AppColors.background,
      ),
      initialRoute: widget.initialRoute,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      onUnknownRoute: AppRoutes.onUnknownRoute,
    );
  }
}
