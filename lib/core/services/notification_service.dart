import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../features/auth/domain/user_profile.dart';
import '../../features/medicines/domain/medicine.dart';
import '../../features/reminders/domain/reminder_log.dart';
import '../../firebase_options.dart';
import 'alarm_sound_service.dart';
import 'reminder_intelligence.dart';

@pragma('vm:entry-point')
Future<void> mediCareBackgroundNotificationResponse(
  NotificationResponse details,
) async {
  await NotificationService.instance.handleNotificationResponse(
    details,
    fromBackgroundIsolate: true,
  );
}

class NotificationPermissionStatus {
  final bool notificationsGranted;
  final bool exactAlarmsGranted;

  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
  });
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _reminderChannelId = 'medicare_reminders_v2';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  String? _defaultAlarmUri;
  Future<int> _rescheduleQueue = Future<int>.value(0);
  String? lastScheduleError;
  String lastScheduleInfo = '';

  final StreamController<SlotNotificationContent> _openAlertController =
      StreamController<SlotNotificationContent>.broadcast();
  SlotNotificationContent? _pendingLaunchAlert;

  List<Medicine> _cachedMedicines = const [];
  List<ReminderLog> _cachedLogs = const [];
  bool _cachedAllowAlarms = true;
  int _cachedSnoozeMinutes = 10;
  String? _cachedAlarmSoundUri;
  bool _cachedVibration = true;

  Stream<SlotNotificationContent> get onOpenAlert =>
      _openAlertController.stream;

  SlotNotificationContent? consumePendingLaunchAlert() {
    final alert = _pendingLaunchAlert;
    _pendingLaunchAlert = null;
    return alert;
  }

  Future<void> init({String? preferredTimezone}) async {
    if (!_initialized) {
      tz.initializeTimeZones();
      _configureLocalTimezone(preferredTimezone: preferredTimezone);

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
          unawaited(
            handleNotificationResponse(details, fromBackgroundIsolate: false),
          );
        },
        onDidReceiveBackgroundNotificationResponse:
            mediCareBackgroundNotificationResponse,
      );

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          _reminderChannelId,
          'Medicine Reminders (Required)',
          description: 'Compulsory scheduled medicine reminder notifications',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );

      _defaultAlarmUri = await AlarmSoundService.instance.getDefaultAlarmUri();

      AlarmSoundService.instance.setNotificationActionHandler(
        (method, payload) async {
          final decoded = SlotNotificationContent.decodePayload(payload);
          if (decoded == null) return;
          if (method == 'onNotificationOpened') {
            _openAlertController.add(decoded);
          } else if (method == 'onNotificationTaken') {
            await _markSlotTaken(decoded);
          }
        },
      );

      final nativeLaunchPayload =
          await AlarmSoundService.instance.consumeInitialNotificationPayload();
      if (nativeLaunchPayload != null && nativeLaunchPayload.isNotEmpty) {
        final decoded = SlotNotificationContent.decodePayload(nativeLaunchPayload);
        if (decoded != null) {
          _pendingLaunchAlert = decoded;
        }
      }

      final pendingTaken =
          await AlarmSoundService.instance.consumePendingTakenPayloads();
      for (final raw in pendingTaken) {
        final decoded = SlotNotificationContent.decodePayload(raw);
        if (decoded != null) {
          unawaited(_markSlotTaken(decoded));
        }
      }

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if ((launchDetails?.didNotificationLaunchApp ?? false) &&
          launchDetails?.notificationResponse != null) {
        final resp = launchDetails!.notificationResponse!;
        if (resp.actionId == null ||
            resp.actionId!.isEmpty ||
            resp.actionId == 'view_details') {
          final decoded = SlotNotificationContent.decodePayload(resp.payload);
          if (decoded != null) {
            _pendingLaunchAlert = decoded;
          }
        } else {
          unawaited(
              handleNotificationResponse(resp, fromBackgroundIsolate: false));
        }
      }

      _initialized = true;
    } else if (preferredTimezone != null) {
      _configureLocalTimezone(preferredTimezone: preferredTimezone);
    }
  }

  void _configureLocalTimezone({String? preferredTimezone}) {
    if (preferredTimezone != null && preferredTimezone.isNotEmpty) {
      try {
        tz.setLocalLocation(tz.getLocation(preferredTimezone));
        return;
      } catch (_) {}
    }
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
    await init();
    final status = await Permission.notification.request();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    final alreadyExact =
        (await androidImpl?.canScheduleExactNotifications() ?? false) ||
            await AlarmSoundService.instance.hasExactAlarmPermission();
    if (!alreadyExact) {
      await androidImpl?.requestExactAlarmsPermission();
    }
    return status.isGranted || await Permission.notification.isGranted;
  }

  Future<bool> hasPermission() async {
    if (kIsWeb) return false;
    return await Permission.notification.isGranted;
  }

  Future<NotificationPermissionStatus> checkPermissionStatus() async {
    if (kIsWeb) {
      return const NotificationPermissionStatus(
        notificationsGranted: false,
        exactAlarmsGranted: false,
      );
    }
    await init();
    final notifGranted = await Permission.notification.isGranted;
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exactGranted =
        (await androidImpl?.canScheduleExactNotifications() ?? false) ||
            await AlarmSoundService.instance.hasExactAlarmPermission();
    return NotificationPermissionStatus(
      notificationsGranted: notifGranted,
      exactAlarmsGranted: exactGranted,
    );
  }

  Future<int> pendingNotificationCount() async {
    if (kIsWeb) return 0;
    await init();
    final nativeCount = await AlarmSoundService.instance.getNativeNotificationCount();
    final pluginList = await _plugin.pendingNotificationRequests();
    return nativeCount > 0 ? nativeCount : pluginList.length;
  }

  Future<void> handleNotificationResponse(
    NotificationResponse details, {
    required bool fromBackgroundIsolate,
  }) async {
    final content = SlotNotificationContent.decodePayload(details.payload);
    if (content == null) return;

    final actionId = details.actionId ?? '';
    if (actionId == 'stop_alarm') {
      await stopAlarmForSlot(content);
      return;
    }

    if (actionId == 'snooze') {
      await stopAlarmForSlot(content);
      await snoozeSlot(content, minutes: content.snoozeMinutes);
      return;
    }

    if (actionId == 'taken') {
      await stopAlarmForSlot(content);
      await _markSlotTaken(content);
      return;
    }

    if (!fromBackgroundIsolate) {
      _pendingLaunchAlert = content;
      _openAlertController.add(content);
    }
  }

  Future<void> stopAlarmForSlot(SlotNotificationContent content) async {
    await AlarmSoundService.instance.stopAlarmPlayback();
    if (!kIsWeb) {
      await init();
      await _plugin.cancel(id: content.alarmNotificationId);
    }
  }

  Future<void> _markSlotTaken(SlotNotificationContent content) async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      final firestore = FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: DefaultFirebaseOptions.firestoreDatabaseId,
      );
      final now = DateTime.now();

      for (final item in content.items) {
        final scheduled =
            DateTime.tryParse(item.scheduledIso) ?? content.scheduledTime;
        final log = ReminderLog(
          id: item.logId,
          ownerId: uid,
          medicineId: item.medicineId,
          medicineName: item.medicineName,
          medicineStrength: item.strength,
          scheduledDateKey: item.dateKey,
          timeSlot: item.timeStr,
          slotLabel: item.slotLabel,
          scheduledTime: scheduled,
          status: 'completed',
          actionTime: now,
        );
        await firestore
            .collection('users')
            .doc(uid)
            .collection('reminders')
            .doc(item.logId)
            .set(log.toMap(), SetOptions(merge: true));
      }

      if (!kIsWeb) {
        await _plugin.cancel(id: content.notificationId);
        await _plugin.cancel(
          id: TimeSlotHelper.snoozeNotificationId(
              content.dateKey, content.timeStr),
        );
      }

      if (_cachedMedicines.isNotEmpty) {
        final updatedLogs = List<ReminderLog>.from(_cachedLogs);
        for (final item in content.items) {
          final scheduled =
              DateTime.tryParse(item.scheduledIso) ?? content.scheduledTime;
          updatedLogs.removeWhere((l) => l.id == item.logId);
          updatedLogs.add(
            ReminderLog(
              id: item.logId,
              ownerId: uid,
              medicineId: item.medicineId,
              medicineName: item.medicineName,
              medicineStrength: item.strength,
              scheduledDateKey: item.dateKey,
              timeSlot: item.timeStr,
              slotLabel: item.slotLabel,
              scheduledTime: scheduled,
              status: 'completed',
              actionTime: now,
            ),
          );
        }
        await rescheduleAll(
          _cachedMedicines,
          logs: updatedLogs,
          allowOptionalAlarms: _cachedAllowAlarms,
          snoozeMinutes: _cachedSnoozeMinutes,
          alarmSoundUri: _cachedAlarmSoundUri,
          vibrationEnabled: _cachedVibration,
        );
      }
    } catch (e) {
      debugPrint('Failed to mark dose taken from notification: $e');
    }
  }

  Future<void> snoozeSlot(
    SlotNotificationContent content, {
    int? minutes,
  }) async {
    if (kIsWeb) return;
    await init();
    final mins = minutes ?? content.snoozeMinutes;

    final snoozeAt = DateTime.now().add(Duration(minutes: mins));
    final snoozeId =
        TimeSlotHelper.snoozeNotificationId(content.dateKey, content.timeStr);

    final snoozedContent = SlotNotificationContent(
      notificationId: snoozeId,
      alarmNotificationId: content.alarmNotificationId,
      scheduledTime: content.scheduledTime,
      dateKey: content.dateKey,
      timeStr: content.timeStr,
      slotLabel: content.slotLabel,
      title: 'Snoozed • ${content.title}',
      compactBody: content.compactBody,
      bigTextBody: content.bigTextBody,
      inboxLines: content.inboxLines,
      summaryText: 'Snoozed ${mins}m • ${content.summaryText}',
      alarmEnabled: content.alarmEnabled,
      snoozeMinutes: mins,
      alarmSoundUri: content.alarmSoundUri,
      vibrationEnabled: content.vibrationEnabled,
      items: content.items,
    );

    await AlarmSoundService.instance.scheduleNativeNotification(
      notifId: snoozeId,
      scheduledTime: snoozeAt,
      title: snoozedContent.title,
      compactBody: snoozedContent.compactBody,
      bigBody: snoozedContent.bigTextBody,
      summary: snoozedContent.summaryText,
      payload: content.encodePayload(),
      snoozeMinutes: mins,
      alarmEnabled: content.alarmEnabled,
      soundUri: content.alarmSoundUri,
      vibrate: content.vibrationEnabled,
    );
    if (content.alarmEnabled) {
      await AlarmSoundService.instance.scheduleNativeAlarm(
        alarmId: snoozeId + 1,
        scheduledTime: snoozeAt,
        title: 'MediCare Alarm • ${content.slotLabel} (Snoozed)',
        body: 'Time for ${content.compactBody}',
        soundUri: content.alarmSoundUri,
        vibrate: content.vibrationEnabled,
        snoozeMinutes: mins,
      );
    }
  }

  Future<int> syncForProfile({
    required List<Medicine> medicines,
    required List<ReminderLog> logs,
    UserProfile? profile,
  }) async {
    return rescheduleAll(
      medicines,
      logs: logs,
      allowOptionalAlarms: true, // Per-medicine Enable Alarm controls alarms
      snoozeMinutes: profile?.snoozeDurationMinutes ?? 10,
      alarmSoundUri: profile?.alarmSoundUri,
      vibrationEnabled: profile?.vibrationEnabled ?? true,
      preferredTimezone: profile?.timezone,
    );
  }

  Future<int> rescheduleAll(
    List<Medicine> medicines, {
    List<ReminderLog>? logs,
    bool allowOptionalAlarms = true,
    int snoozeMinutes = 10,
    String? alarmSoundUri,
    bool vibrationEnabled = true,
    String? preferredTimezone,
  }) {
    final next = _rescheduleQueue.then<int>(
      (_) => _rescheduleAllInternal(
        medicines,
        logs: logs,
        allowOptionalAlarms: allowOptionalAlarms,
        snoozeMinutes: snoozeMinutes,
        alarmSoundUri: alarmSoundUri,
        vibrationEnabled: vibrationEnabled,
        preferredTimezone: preferredTimezone,
      ),
    );
    _rescheduleQueue = next.catchError((_) => 0);
    return next;
  }

  Future<int> _rescheduleAllInternal(
    List<Medicine> medicines, {
    List<ReminderLog>? logs,
    bool allowOptionalAlarms = true,
    int snoozeMinutes = 10,
    String? alarmSoundUri,
    bool vibrationEnabled = true,
    String? preferredTimezone,
  }) async {
    _cachedMedicines = medicines;
    if (logs != null) _cachedLogs = logs;
    _cachedAllowAlarms = allowOptionalAlarms;
    _cachedSnoozeMinutes = snoozeMinutes;
    _cachedAlarmSoundUri = alarmSoundUri;
    _cachedVibration = vibrationEnabled;

    if (kIsWeb) return 0;
    await init(preferredTimezone: preferredTimezone);
    lastScheduleError = null;

    _defaultAlarmUri ??= await AlarmSoundService.instance.getDefaultAlarmUri();
    final effectiveSoundUri = (alarmSoundUri != null && alarmSoundUri.isNotEmpty)
        ? alarmSoundUri
        : _defaultAlarmUri;

    await AlarmSoundService.instance.cancelAllNativeNotifications();
    final pending = await _plugin.pendingNotificationRequests();
    for (final req in pending) {
      if (req.id < 9000000) {
        await _plugin.cancel(id: req.id);
      }
    }

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        (await androidImpl?.canScheduleExactNotifications() ?? false) ||
            await AlarmSoundService.instance.hasExactAlarmPermission();

    final upcoming = ReminderIntelligence.buildUpcomingNotifications(
      medicines: medicines,
      logs: _cachedLogs,
      now: DateTime.now(),
      horizonDays: 7,
      allowOptionalAlarms: allowOptionalAlarms,
      snoozeMinutes: snoozeMinutes,
      alarmSoundUri: effectiveSoundUri,
      vibrationEnabled: vibrationEnabled,
    );

    var scheduledCount = 0;

    for (final slotContent in upcoming) {
      final tzDate = tz.TZDateTime.from(slotContent.scheduledTime, tz.local);
      if (!tzDate.isAfter(tz.TZDateTime.now(tz.local))) {
        continue;
      }

      // 1. MANDATORY MEDICINE NOTIFICATION (Native AlarmManager.setAlarmClock + NotificationCompat)
      final notifMode = await AlarmSoundService.instance.scheduleNativeNotification(
        notifId: slotContent.notificationId,
        scheduledTime: slotContent.scheduledTime,
        title: slotContent.title,
        compactBody: slotContent.compactBody,
        bigBody: slotContent.bigTextBody,
        summary: slotContent.summaryText,
        payload: slotContent.encodePayload(),
        snoozeMinutes: snoozeMinutes,
        alarmEnabled: slotContent.alarmEnabled,
        soundUri: effectiveSoundUri,
        vibrate: vibrationEnabled,
      );
      if (notifMode != null) {
        scheduledCount++;
      } else {
        lastScheduleError =
            'Failed to schedule native notification id=${slotContent.notificationId}';
      }

      // 2. OPTIONAL ALARM (Native Foreground Alarm Service + AudioAttributes.USAGE_ALARM)
      if (slotContent.alarmEnabled) {
        final mode = await AlarmSoundService.instance.scheduleNativeAlarm(
          alarmId: slotContent.alarmNotificationId,
          scheduledTime: slotContent.scheduledTime,
          title: 'MediCare Alarm • ${slotContent.slotLabel}',
          body: 'Time for ${slotContent.compactBody}',
          soundUri: effectiveSoundUri,
          vibrate: vibrationEnabled,
          snoozeMinutes: snoozeMinutes,
        );
        if (mode != null) {
          scheduledCount++;
        } else {
          lastScheduleError = 'Failed to schedule native alarm id=${slotContent.alarmNotificationId}';
        }
      } else {
        await AlarmSoundService.instance.cancelNativeAlarm(
          slotContent.alarmNotificationId,
        );
      }
    }
    lastScheduleInfo =
        'tz=${tz.local.name}, exact=$canExact, upcomingSlots=${upcoming.length}, scheduled=$scheduledCount';
    debugPrint('MediCare schedule summary: $lastScheduleInfo');
    return scheduledCount;
  }

  Future<void> showInstantTestNotification({
    required SlotNotificationContent content,
  }) async {
    if (kIsWeb) return;
    await init();
    await AlarmSoundService.instance.showNativeNotificationNow(
      notifId: content.notificationId,
      title: content.title,
      compactBody: content.compactBody,
      bigBody: content.bigTextBody,
      summary: content.summaryText,
      payload: content.encodePayload(),
      snoozeMinutes: content.snoozeMinutes,
      alarmEnabled: content.alarmEnabled,
      soundUri: content.alarmSoundUri,
      vibrate: content.vibrationEnabled,
    );
    if (content.alarmEnabled) {
      await AlarmSoundService.instance.startAlarmPlayback(
        uri: content.alarmSoundUri,
        vibrate: content.vibrationEnabled,
      );
    }
  }

  Future<int> scheduleQuickTestInSeconds({
    required int seconds,
    required SlotNotificationContent content,
  }) async {
    if (kIsWeb) return 0;
    await init();
    lastScheduleError = null;
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        (await androidImpl?.canScheduleExactNotifications() ?? false) ||
            await AlarmSoundService.instance.hasExactAlarmPermission();
    final nowLocal = DateTime.now();
    final fireAtLocal = nowLocal.add(Duration(seconds: seconds));

    final notifMode = await AlarmSoundService.instance.scheduleNativeNotification(
      notifId: 9900001,
      scheduledTime: fireAtLocal,
      title: content.title,
      compactBody: content.compactBody,
      bigBody: content.bigTextBody,
      summary: content.summaryText,
      payload: content.encodePayload(),
      snoozeMinutes: content.snoozeMinutes,
      alarmEnabled: content.alarmEnabled,
      soundUri: content.alarmSoundUri,
      vibrate: content.vibrationEnabled,
    );
    if (content.alarmEnabled) {
      await AlarmSoundService.instance.scheduleNativeAlarm(
        alarmId: 9900002,
        scheduledTime: fireAtLocal,
        title: 'MediCare Alarm • ${content.slotLabel}',
        body: 'Alarm for ${content.compactBody}',
        soundUri: content.alarmSoundUri,
        vibrate: content.vibrationEnabled,
        snoozeMinutes: content.snoozeMinutes,
      );
    }
    lastScheduleInfo =
        'quickTest(${seconds}s): notifMode=$notifMode, alarm=${content.alarmEnabled}, exact=$canExact, tz=${tz.local.name}';
    debugPrint(lastScheduleInfo);
    return pendingNotificationCount();
  }

  Future<void> cancelAll() async {
    await AlarmSoundService.instance.cancelAllNativeAlarms();
    await AlarmSoundService.instance.cancelAllNativeNotifications();
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
  }
}
