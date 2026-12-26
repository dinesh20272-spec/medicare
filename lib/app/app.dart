import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/notification_service.dart';
import '../core/services/reminder_intelligence.dart';
import 'providers/app_providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class MediCareApp extends ConsumerStatefulWidget {
  const MediCareApp({super.key});

  @override
  ConsumerState<MediCareApp> createState() => _MediCareAppState();
}

class _MediCareAppState extends ConsumerState<MediCareApp> {
  StreamSubscription<SlotNotificationContent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = NotificationService.instance.onOpenAlert.listen(_openAlert);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = NotificationService.instance.consumePendingLaunchAlert();
      if (pending != null) {
        _openAlert(pending);
      }
    });
  }

  void _openAlert(SlotNotificationContent content) {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    ref.read(routerProvider).push('/reminder-alert', extra: content);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final largeText = ref.watch(largeTextProvider);

    return MaterialApp.router(
      title: 'MediCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(largeText: largeText),
      darkTheme: AppTheme.dark(largeText: largeText),
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 280),
      themeAnimationCurve: Curves.easeInOut,
      routerConfig: router,
    );
  }
}
