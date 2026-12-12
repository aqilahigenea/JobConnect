import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'data/job_repository.dart';
import 'firebase_options.dart';
import 'data/notifikasi_repository.dart';
import 'data/user_session.dart';
import 'models/job.dart';
import 'routes/app_routes.dart';
import 'services/local_notification_service.dart';
import 'services/push_notification_service.dart';
import 'theme/app_colors.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Layanan push notification FCM (FR-10 & FR-15).
final PushNotificationService pushNotificationService =
    PushNotificationService(appNavigatorKey);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Harus didaftarkan sebelum runApp agar pesan saat aplikasi tertutup tetap ditangani
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await pushNotificationService.init();
  runApp(const JobConnectApp());

  // Notifikasi yang membuka aplikasi dari keadaan tertutup, setelah frame pertama
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => pushNotificationService.handleInitialMessage(),
  );
}

class JobConnectApp extends StatefulWidget {
  const JobConnectApp({super.key});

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
    // FR-10: notifikasi status lamaran -> buka daftar lamaran
    if (jobId == 'lamaran') {
      appNavigatorKey.currentState?.pushNamed(AppRoutes.lamaranList);
      return;
    }

    Job? job = LocalNotificationService().getCachedJob(jobId) ??
        JobRepository().findById(jobId);

    if (job == null && UserSession().isApiAuthenticated) {
      try {
        job = await JobRepository().fetchJobDetail(jobId);
      } catch (_) {
        // Abaikan jika gagal mengambil detail
      }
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
      initialRoute: AppRoutes.login,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      onUnknownRoute: AppRoutes.onUnknownRoute,
    );
  }
}
