import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Color;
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

  static const Color _brandColor = Color(0xFF007F73);
  static const String _reminderChannelId = 'medicare_reminders_v2';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  String? _defaultAlarmUri;
  Future<int> _rescheduleQueue = Future<int>.value(0);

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
    await androidImpl?.requestExactAlarmsPermission();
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
        await androidImpl?.canScheduleExactNotifications() ?? false;
    return NotificationPermissionStatus(
      notificationsGranted: notifGranted,
      exactAlarmsGranted: exactGranted,
    );
  }

  Future<int> pendingNotificationCount() async {
    if (kIsWeb) return 0;
    await init();
    final list = await _plugin.pendingNotificationRequests();
    return list.length;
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

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidImpl?.canScheduleExactNotifications() ?? false;

    final snoozeAt = DateTime.now().add(Duration(minutes: mins));
    final tzSnooze = tz.TZDateTime.from(snoozeAt, tz.local);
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

    await _scheduleWithFallback(
      id: snoozeId,
      title: snoozedContent.title,
      body: snoozedContent.compactBody,
      tzDate: tzSnooze,
      payload: content.encodePayload(),
      details: _buildMandatoryNotificationDetails(snoozedContent),
      preferExact: canExact,
    );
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

    _defaultAlarmUri ??= await AlarmSoundService.instance.getDefaultAlarmUri();
    final effectiveSoundUri = (alarmSoundUri != null && alarmSoundUri.isNotEmpty)
        ? alarmSoundUri
        : _defaultAlarmUri;

    final pending = await _plugin.pendingNotificationRequests();
    for (final req in pending) {
      if (req.id < 9000000) {
        await _plugin.cancel(id: req.id);
      }
    }

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidImpl?.canScheduleExactNotifications() ?? false;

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
    var alarmChannelPrepared = false;

    for (final slotContent in upcoming) {
      final tzDate = tz.TZDateTime.from(slotContent.scheduledTime, tz.local);
      if (!tzDate.isAfter(tz.TZDateTime.now(tz.local))) {
        continue;
      }

      // 1. MANDATORY MEDICINE NOTIFICATION
      final notifOk = await _scheduleWithFallback(
        id: slotContent.notificationId,
        title: slotContent.title,
        body: slotContent.compactBody,
        tzDate: tzDate,
        payload: slotContent.encodePayload(),
        details: _buildMandatoryNotificationDetails(slotContent),
        preferExact: canExact,
        isAlarm: false,
      );
      if (notifOk) scheduledCount++;

      // 2. OPTIONAL ALARM (Only when enabled on a medicine in this slot)
      if (slotContent.alarmEnabled) {
        if (!alarmChannelPrepared) {
          await _ensureOptionalAlarmChannel(slotContent);
          alarmChannelPrepared = true;
        }
        final alarmOk = await _scheduleWithFallback(
          id: slotContent.alarmNotificationId,
          title: 'MediCare Alarm • ${slotContent.slotLabel}',
          body: 'Alarm for ${slotContent.compactBody}',
          tzDate: tzDate,
          payload: slotContent.encodePayload(),
          details: _buildOptionalAlarmDetails(slotContent),
          preferExact: canExact,
          isAlarm: true,
        );
        if (alarmOk) scheduledCount++;
      }
    }
    return scheduledCount;
  }

  Future<bool> _scheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime tzDate,
    required String payload,
    required NotificationDetails details,
    required bool preferExact,
    bool isAlarm = false,
  }) async {
    final modes = <AndroidScheduleMode>[
      if (isAlarm && preferExact) AndroidScheduleMode.alarmClock,
      if (preferExact) AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ];

    for (final mode in modes) {
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tzDate,
          payload: payload,
          notificationDetails: details,
          androidScheduleMode: mode,
        );
        return true;
      } catch (e) {
        debugPrint('Schedule mode $mode failed for id=$id: $e');
      }
    }
    return false;
  }

  NotificationDetails _buildMandatoryNotificationDetails(
    SlotNotificationContent c,
  ) {
    final styleInformation = c.isGrouped
        ? InboxStyleInformation(
            c.inboxLines,
            contentTitle: c.title,
            summaryText: c.summaryText,
          )
        : BigTextStyleInformation(
            c.bigTextBody,
            contentTitle: c.title,
            summaryText: c.summaryText,
          );

    final actions = <AndroidNotificationAction>[
      const AndroidNotificationAction(
        'taken',
        'TAKEN',
        showsUserInterface: false,
        cancelNotification: true,
        semanticAction: SemanticAction.markAsRead,
      ),
      const AndroidNotificationAction(
        'snooze',
        'SNOOZE',
        showsUserInterface: false,
        cancelNotification: true,
      ),
      const AndroidNotificationAction(
        'view_details',
        'VIEW DETAILS',
        showsUserInterface: true,
        contextual: true,
      ),
    ];

    return NotificationDetails(
      android: AndroidNotificationDetails(
        _reminderChannelId,
        'Medicine Reminders (Required)',
        channelDescription:
            'Compulsory scheduled medicine reminder notifications',
        importance: Importance.max,
        priority: Priority.high,
        color: _brandColor,
        subText: c.summaryText,
        styleInformation: styleInformation,
        playSound: true,
        enableVibration: c.vibrationEnabled,
        category: AndroidNotificationCategory.reminder,
        audioAttributesUsage: AudioAttributesUsage.notification,
        actions: actions,
      ),
    );
  }

  String _optionalAlarmChannelId(SlotNotificationContent c) {
    final soundHash = (c.alarmSoundUri ?? 'default').hashCode & 0xFFFF;
    final vibTag = c.vibrationEnabled ? 'v1' : 'v0';
    return 'medicare_alarm_${vibTag}_$soundHash';
  }

  Future<void> _ensureOptionalAlarmChannel(SlotNotificationContent c) async {
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return;
    await androidImpl.createNotificationChannel(
      AndroidNotificationChannel(
        _optionalAlarmChannelId(c),
        'Optional Medicine Alarms',
        description: 'Optional high-priority alarm alerts for medicine doses',
        importance: Importance.max,
        bypassDnd: true,
        playSound: true,
        sound: (c.alarmSoundUri != null && c.alarmSoundUri!.isNotEmpty)
            ? UriAndroidNotificationSound(c.alarmSoundUri!)
            : null,
        enableVibration: c.vibrationEnabled,
        vibrationPattern: c.vibrationEnabled
            ? Int64List.fromList([0, 500, 350, 500])
            : null,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
  }

  NotificationDetails _buildOptionalAlarmDetails(SlotNotificationContent c) {
    final channelId = _optionalAlarmChannelId(c);

    final actions = <AndroidNotificationAction>[
      const AndroidNotificationAction(
        'stop_alarm',
        'STOP ALARM',
        showsUserInterface: false,
        cancelNotification: true,
      ),
      const AndroidNotificationAction(
        'snooze',
        'SNOOZE ALARM',
        showsUserInterface: false,
        cancelNotification: true,
      ),
      const AndroidNotificationAction(
        'view_details',
        'VIEW DETAILS',
        showsUserInterface: true,
        contextual: true,
      ),
    ];

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        'Optional Medicine Alarms',
        channelDescription:
            'Optional high-priority alarm alerts for medicine doses',
        importance: Importance.max,
        priority: Priority.max,
        color: _brandColor,
        subText: 'Alarm • ${c.summaryText}',
        styleInformation: BigTextStyleInformation(
          c.bigTextBody,
          contentTitle: 'MediCare Alarm • ${c.slotLabel}',
          summaryText: c.summaryText,
        ),
        playSound: true,
        sound: (c.alarmSoundUri != null && c.alarmSoundUri!.isNotEmpty)
            ? UriAndroidNotificationSound(c.alarmSoundUri!)
            : null,
        enableVibration: c.vibrationEnabled,
        vibrationPattern: c.vibrationEnabled
            ? Int64List.fromList([0, 500, 350, 500])
            : null,
        fullScreenIntent: true,
        additionalFlags: Int32List.fromList([4]),
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        actions: actions,
      ),
    );
  }

  Future<void> showInstantTestNotification({
    required SlotNotificationContent content,
  }) async {
    if (kIsWeb) return;
    await init();
    await _plugin.show(
      id: content.notificationId,
      title: content.title,
      body: content.compactBody,
      payload: content.encodePayload(),
      notificationDetails: _buildMandatoryNotificationDetails(content),
    );
    if (content.alarmEnabled) {
      await _ensureOptionalAlarmChannel(content);
      await _plugin.show(
        id: content.alarmNotificationId,
        title: 'MediCare Alarm • ${content.slotLabel}',
        body: 'Alarm for ${content.compactBody}',
        payload: content.encodePayload(),
        notificationDetails: _buildOptionalAlarmDetails(content),
      );
    }
  }

  Future<int> scheduleQuickTestInSeconds({
    required int seconds,
    required SlotNotificationContent content,
  }) async {
    if (kIsWeb) return 0;
    await init();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidImpl?.canScheduleExactNotifications() ?? false;
    final fireAt = tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds));

    await _scheduleWithFallback(
      id: 9900001,
      title: content.title,
      body: content.compactBody,
      tzDate: fireAt,
      payload: content.encodePayload(),
      details: _buildMandatoryNotificationDetails(content),
      preferExact: canExact,
      isAlarm: false,
    );
    if (content.alarmEnabled) {
      await _ensureOptionalAlarmChannel(content);
      await _scheduleWithFallback(
        id: 9900002,
        title: 'MediCare Alarm • ${content.slotLabel}',
        body: 'Alarm for ${content.compactBody}',
        tzDate: fireAt,
        payload: content.encodePayload(),
        details: _buildOptionalAlarmDetails(content),
        preferExact: canExact,
        isAlarm: true,
      );
    }
    return pendingNotificationCount();
  }

  Future<void> cancelAll() async {
    await AlarmSoundService.instance.stopAlarmPlayback();
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
  }
}
