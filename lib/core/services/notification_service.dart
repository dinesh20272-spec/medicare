import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../features/medicines/domain/medicine.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  VoidCallback? onNotificationTap;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    _configureLocalTimezone();

    if (kIsWeb) {
      _initialized = true;
      return;
    }

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (details) {
        onNotificationTap?.call();
      },
    );
    _initialized = true;
  }

  void _configureLocalTimezone() {
    try {
      final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == offsetMs) {
          tz.setLocalLocation(loc);
          return;
        }
      }
    } catch (_) {}
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    final status = await Permission.notification.request();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();
    return status.isGranted;
  }

  Future<bool> hasPermission() async {
    if (kIsWeb) return false;
    return await Permission.notification.isGranted;
  }

  Future<void> rescheduleAll(List<Medicine> medicines) async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidImpl?.canScheduleExactNotifications() ?? false;
    final scheduleMode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final now = DateTime.now();
    for (final med in medicines) {
      if (med.status != 'active') continue;
      if (med.endDate != null &&
          med.endDate!.isBefore(DateTime(now.year, now.month, now.day))) {
        continue;
      }

      for (var i = 0; i < med.reminderTimes.length; i++) {
        final timeStr = med.reminderTimes[i];
        final parts = timeStr.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]) ?? 9;
        final minute = int.tryParse(parts[1]) ?? 0;

        for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
          final targetDate = DateTime(
            now.year,
            now.month,
            now.day + dayOffset,
            hour,
            minute,
          );
          if (targetDate.isBefore(now)) continue;
          if (!med.isScheduledOnDate(targetDate)) continue;

          final notifId = _stableId(med.id, i, dayOffset);
          final tzDate = tz.TZDateTime.from(targetDate, tz.local);

          const androidDetails = AndroidNotificationDetails(
            'medicare_reminders',
            'Medicine Reminders',
            channelDescription: 'Scheduled medicine reminder alerts',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
          );

          await _plugin.zonedSchedule(
            id: notifId,
            title: 'Medicine Reminder: ${med.name}',
            body: med.strength != null && med.strength!.isNotEmpty
                ? '${med.strength} • Scheduled for $timeStr'
                : 'Scheduled for $timeStr',
            scheduledDate: tzDate,
            notificationDetails: const NotificationDetails(
              android: androidDetails,
            ),
            androidScheduleMode: scheduleMode,
          );
        }
      }
    }
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
  }

  int _stableId(String medId, int slotIdx, int dayOffset) {
    final hash = medId.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x7FFFFF);
    return (hash % 100000) * 100 + slotIdx * 10 + dayOffset;
  }
}
