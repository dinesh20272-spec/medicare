import 'dart:async';
import 'dart:ui' show Color;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../features/medicines/domain/medicine.dart';
import '../../features/reminders/domain/reminder_log.dart';
import '../../firebase_options.dart';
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

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const Color _brandColor = Color(0xFF007F73);
  static const String _reminderChannelId = 'medicare_reminders';
  static const String _alarmChannelId = 'medicare_alarms';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  final StreamController<SlotNotificationContent> _openAlertController =
      StreamController<SlotNotificationContent>.broadcast();
  SlotNotificationContent? _pendingLaunchAlert;

  List<Medicine> _cachedMedicines = const [];
  List<ReminderLog> _cachedLogs = const [];

  Stream<SlotNotificationContent> get onOpenAlert =>
      _openAlertController.stream;

  SlotNotificationContent? consumePendingLaunchAlert() {
    final alert = _pendingLaunchAlert;
    _pendingLaunchAlert = null;
    return alert;
  }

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
        unawaited(
          handleNotificationResponse(details, fromBackgroundIsolate: false),
        );
      },
      onDidReceiveBackgroundNotificationResponse:
          mediCareBackgroundNotificationResponse,
    );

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
        unawaited(handleNotificationResponse(resp, fromBackgroundIsolate: false));
      }
    }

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

  Future<void> handleNotificationResponse(
    NotificationResponse details, {
    required bool fromBackgroundIsolate,
  }) async {
    final content = SlotNotificationContent.decodePayload(details.payload);
    if (content == null) return;

    final actionId = details.actionId ?? '';
    if (actionId == 'snooze') {
      await snoozeSlot(content, minutes: 10);
      return;
    }

    if (actionId == 'taken') {
      await _markSlotTaken(content);
      return;
    }

    // Default body tap or 'view_details' opens the in-app glassmorphism alert.
    if (!fromBackgroundIsolate) {
      _pendingLaunchAlert = content;
      _openAlertController.add(content);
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
        final scheduled = DateTime.tryParse(item.scheduledIso) ?? content.scheduledTime;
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
        await rescheduleAll(_cachedMedicines, logs: updatedLogs);
      }
    } catch (e) {
      debugPrint('Failed to mark dose taken from notification: $e');
    }
  }

  /// Schedules a one-off snooze alert without modifying recurring schedules.
  Future<void> snoozeSlot(
    SlotNotificationContent content, {
    int minutes = 10,
  }) async {
    if (kIsWeb) return;
    await init();

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidImpl?.canScheduleExactNotifications() ?? false;
    final scheduleMode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final snoozeAt = DateTime.now().add(Duration(minutes: minutes));
    final tzSnooze = tz.TZDateTime.from(snoozeAt, tz.local);
    final snoozeId =
        TimeSlotHelper.snoozeNotificationId(content.dateKey, content.timeStr);

    final snoozedContent = SlotNotificationContent(
      notificationId: snoozeId,
      scheduledTime: content.scheduledTime,
      dateKey: content.dateKey,
      timeStr: content.timeStr,
      slotLabel: content.slotLabel,
      title: 'Snoozed: ${content.title}',
      compactBody: content.compactBody,
      bigTextBody: content.bigTextBody,
      inboxLines: content.inboxLines,
      summaryText: 'Snoozed ${minutes}m • ${content.summaryText}',
      alarmEnabled: content.alarmEnabled,
      items: content.items,
    );

    await _plugin.zonedSchedule(
      id: snoozeId,
      title: snoozedContent.title,
      body: snoozedContent.compactBody,
      scheduledDate: tzSnooze,
      payload: content.encodePayload(),
      notificationDetails: _buildNotificationDetails(snoozedContent),
      androidScheduleMode: scheduleMode,
    );
  }

  Future<void> rescheduleAll(
    List<Medicine> medicines, {
    List<ReminderLog>? logs,
  }) async {
    _cachedMedicines = medicines;
    if (logs != null) {
      _cachedLogs = logs;
    }
    if (kIsWeb) return;
    await init();

    // Clear previously scheduled repeating slots (ids 100000..8999999) while
    // preserving active one-off snoozes (>= 9000000) unless all cancelled.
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
    final scheduleMode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final upcoming = ReminderIntelligence.buildUpcomingNotifications(
      medicines: medicines,
      logs: _cachedLogs,
      now: DateTime.now(),
      horizonDays: 7,
    );

    for (final slotContent in upcoming) {
      final tzDate = tz.TZDateTime.from(slotContent.scheduledTime, tz.local);
      await _plugin.zonedSchedule(
        id: slotContent.notificationId,
        title: slotContent.title,
        body: slotContent.compactBody,
        scheduledDate: tzDate,
        payload: slotContent.encodePayload(),
        notificationDetails: _buildNotificationDetails(slotContent),
        androidScheduleMode: scheduleMode,
      );
    }
  }

  NotificationDetails _buildNotificationDetails(SlotNotificationContent c) {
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

    final takenTitle = c.isGrouped ? 'Mark All Taken' : 'Taken';
    final actions = <AndroidNotificationAction>[
      AndroidNotificationAction(
        'taken',
        takenTitle,
        showsUserInterface: false,
        cancelNotification: true,
        semanticAction: SemanticAction.markAsRead,
      ),
      const AndroidNotificationAction(
        'snooze',
        'Snooze 10m',
        showsUserInterface: false,
        cancelNotification: true,
      ),
      const AndroidNotificationAction(
        'view_details',
        'View Details',
        showsUserInterface: true,
        contextual: true,
      ),
    ];

    final isAlarm = c.alarmEnabled;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        isAlarm ? _alarmChannelId : _reminderChannelId,
        isAlarm ? 'Medicine Alarms' : 'Medicine Reminders',
        channelDescription: isAlarm
            ? 'High-priority alarm alerts for scheduled medicines'
            : 'Scheduled time-slot medicine reminder notifications',
        importance: Importance.max,
        priority: isAlarm ? Priority.max : Priority.high,
        color: _brandColor,
        subText: c.summaryText,
        styleInformation: styleInformation,
        playSound: true,
        enableVibration: true,
        fullScreenIntent: isAlarm,
        category: isAlarm
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        audioAttributesUsage: isAlarm
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        actions: actions,
      ),
    );
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
  }
}
