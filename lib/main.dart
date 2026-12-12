import 'dart:async';

import 'package:flutter/material.dart';

import 'data/job_repository.dart';
import 'data/notifikasi_repository.dart';
import 'data/user_session.dart';
import 'models/job.dart';
import 'routes/app_routes.dart';
import 'services/local_notification_service.dart';
import 'services/notifikasi_poller.dart';
import 'theme/app_colors.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JobConnectApp());
}

class JobConnectApp extends StatefulWidget {
  const JobConnectApp({super.key});

  @override
  State<JobConnectApp> createState() => _JobConnectAppState();
}

class _JobConnectAppState extends State<JobConnectApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LocalNotificationService().initialize(
        onNotificationTap: _handleSystemNotificationTap,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        UserSession().isApiAuthenticated) {
      unawaited(NotifikasiPoller().pollNow(force: true));
    }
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
