import 'package:flutter_test/flutter_test.dart';
import 'package:medicare/core/services/reminder_intelligence.dart';
import 'package:medicare/features/auth/domain/user_profile.dart';
import 'package:medicare/features/medicines/domain/medicine.dart';
import 'package:medicare/features/reminders/domain/reminder_log.dart';

void main() {
  final baseMedicine = Medicine(
    id: 'med-dolo',
    ownerId: 'user-1',
    name: 'Dolo 650',
    strength: '650 mg',
    startDate: DateTime(2026, 12, 26),
    reminderTimes: const ['08:00', '20:00'],
    timeSlotLabels: const {'08:00': 'Morning', '20:00': 'Night'},
    alarmEnabled: false,
  );

  group('TimeSlotHelper', () {
    test('classifies morning, afternoon, evening, night, and formats 12h', () {
      expect(TimeSlotHelper.slotForTime('08:00'), 'Morning');
      expect(TimeSlotHelper.slotForTime('13:00'), 'Afternoon');
      expect(TimeSlotHelper.slotForTime('18:00'), 'Evening');
      expect(TimeSlotHelper.slotForTime('20:00'), 'Night');
      expect(
        TimeSlotHelper.slotForTime('09:30', overrides: {'09:30': 'Custom'}),
        'Custom',
      );
      expect(TimeSlotHelper.format12Hour('08:00'), '8:00 AM');
      expect(TimeSlotHelper.format12Hour('20:00'), '8:00 PM');
    });
  });

  group('ReminderIntelligence & Optional Alarm separation', () {
    test('builds MediCare | MEDICINE REMINDER Morning 8:00 AM notification cleanly', () {
      final content = ReminderIntelligence.buildSlotNotification(
        scheduledTime: DateTime(2026, 12, 26, 8, 0),
        timeStr: '08:00',
        medicines: [baseMedicine],
        logs: const [],
      );
      expect(content.title, 'MediCare • Morning Reminder');
      expect(content.bigTextBody, contains('Medicine: Dolo 650'));
      expect(content.bigTextBody, contains('Strength: 650 mg'));
      expect(content.bigTextBody, contains('Schedule: Morning'));
      expect(content.bigTextBody, contains('Time: 8:00 AM'));
      expect(content.alarmEnabled, isFalse);
    });

    test('Night reminder reflects confirmed Taken morning dose', () {
      final morningLog = ReminderLog(
        id: TimeSlotHelper.logId('med-dolo', DateTime(2026, 12, 26), '08:00'),
        ownerId: 'user-1',
        medicineId: 'med-dolo',
        medicineName: 'Dolo 650',
        scheduledDateKey: '2026-12-26',
        timeSlot: '08:00',
        slotLabel: 'Morning',
        scheduledTime: DateTime(2026, 12, 26, 8, 0),
        status: 'completed',
        actionTime: DateTime(2026, 12, 26, 8, 5),
      );

      final content = ReminderIntelligence.buildSlotNotification(
        scheduledTime: DateTime(2026, 12, 26, 20, 0),
        timeStr: '20:00',
        medicines: [baseMedicine],
        logs: [morningLog],
      );
      expect(content.title, 'MediCare • Night Reminder');
      expect(
        content.bigTextBody,
        contains('You took your morning medicine, so take your night medicine now.'),
      );
      expect(content.compactBody, contains('Morning confirmed'));
      expect(content.bigTextBody, contains('Schedule: Night'));
      expect(content.bigTextBody, contains('Time: 8:00 PM'));
    });

    test('Night reminder never assumes Taken when morning dose is Pending', () {
      final content = ReminderIntelligence.buildSlotNotification(
        scheduledTime: DateTime(2026, 12, 26, 20, 0),
        timeStr: '20:00',
        medicines: [baseMedicine],
        logs: const [],
      );
      expect(
        content.bigTextBody,
        contains('Your morning reminder is still unconfirmed.'),
      );
      expect(content.compactBody, contains('Morning unconfirmed'));
      expect(content.bigTextBody, isNot(contains('You took')));
    });

    test('Night reminder reports explicitly Skipped morning dose', () {
      final skippedLog = ReminderLog(
        id: TimeSlotHelper.logId('med-dolo', DateTime(2026, 12, 26), '08:00'),
        ownerId: 'user-1',
        medicineId: 'med-dolo',
        medicineName: 'Dolo 650',
        scheduledDateKey: '2026-12-26',
        timeSlot: '08:00',
        slotLabel: 'Morning',
        scheduledTime: DateTime(2026, 12, 26, 8, 0),
        status: 'skipped',
        actionTime: DateTime(2026, 12, 26, 8, 10),
      );

      final content = ReminderIntelligence.buildSlotNotification(
        scheduledTime: DateTime(2026, 12, 26, 20, 0),
        timeStr: '20:00',
        medicines: [baseMedicine],
        logs: [skippedLog],
      );
      expect(
        content.bigTextBody,
        contains('Your morning reminder was skipped.'),
      );
    });

    test('groups multiple medicines at the same time without mixing schedules', () {
      final med2 = Medicine(
        id: 'med-metformin',
        ownerId: 'user-1',
        name: 'Metformin',
        strength: '500 mg',
        startDate: DateTime(2026, 12, 26),
        reminderTimes: const ['08:00', '20:00'],
        alarmEnabled: true,
      );

      final doloMorning = ReminderLog(
        id: TimeSlotHelper.logId('med-dolo', DateTime(2026, 12, 26), '08:00'),
        ownerId: 'user-1',
        medicineId: 'med-dolo',
        medicineName: 'Dolo 650',
        scheduledDateKey: '2026-12-26',
        timeSlot: '08:00',
        scheduledTime: DateTime(2026, 12, 26, 8, 0),
        status: 'completed',
        actionTime: DateTime(2026, 12, 26, 8, 2),
      );

      final upcoming = ReminderIntelligence.buildUpcomingNotifications(
        medicines: [baseMedicine, med2],
        logs: [doloMorning],
        now: DateTime(2026, 12, 26, 19, 0),
        horizonDays: 2,
      );

      final tonight = upcoming.first;
      expect(tonight.isGrouped, isTrue);
      expect(tonight.alarmEnabled, isTrue);
      expect(tonight.title, 'MediCare • Night Reminder (2 Medicines)');
      expect(tonight.inboxLines.length, 2);
      expect(tonight.inboxLines[0], contains('Dolo 650 (650 mg) — Morning confirmed'));
      expect(tonight.inboxLines[1], contains('Metformin (500 mg) — Morning unconfirmed'));
    });

    test('turning off Optional Alarm keeps mandatory notification active', () {
      final alarmMed = baseMedicine.copyWith(alarmEnabled: true);
      final upcoming = ReminderIntelligence.buildUpcomingNotifications(
        medicines: [alarmMed],
        logs: const [],
        now: DateTime(2026, 12, 26, 7, 0),
        allowOptionalAlarms: false,
        snoozeMinutes: 15,
      );
      expect(upcoming, isNotEmpty);
      expect(upcoming.first.alarmEnabled, isFalse);
      expect(upcoming.first.snoozeMinutes, 15);
      expect(upcoming.first.notificationId, isNot(upcoming.first.alarmNotificationId));
    });

    test('payload round-trip and snooze ID preserve recurring schedule isolation', () {
      final content = ReminderIntelligence.buildSlotNotification(
        scheduledTime: DateTime(2026, 12, 26, 20, 0),
        timeStr: '20:00',
        medicines: [baseMedicine.copyWith(alarmEnabled: true)],
        logs: const [],
        snoozeMinutes: 30,
      );
      final encoded = content.encodePayload();
      final decoded = SlotNotificationContent.decodePayload(encoded);
      expect(decoded, isNotNull);
      expect(decoded!.items.single.medicineName, 'Dolo 650');
      expect(decoded.snoozeMinutes, 30);
      expect(decoded.alarmEnabled, isTrue);

      final snoozeId =
          TimeSlotHelper.snoozeNotificationId(content.dateKey, content.timeStr);
      expect(snoozeId, greaterThanOrEqualTo(9000000));
      expect(snoozeId, isNot(content.notificationId));
      expect(snoozeId, isNot(content.alarmNotificationId));
    });

    test('respects recurring days and skips already-taken occurrences', () {
      final takenTonight = ReminderLog(
        id: TimeSlotHelper.logId('med-dolo', DateTime(2026, 12, 26), '20:00'),
        ownerId: 'user-1',
        medicineId: 'med-dolo',
        medicineName: 'Dolo 650',
        scheduledDateKey: '2026-12-26',
        timeSlot: '20:00',
        scheduledTime: DateTime(2026, 12, 26, 20, 0),
        status: 'completed',
        actionTime: DateTime(2026, 12, 26, 19, 55),
      );

      final upcoming = ReminderIntelligence.buildUpcomingNotifications(
        medicines: [baseMedicine],
        logs: [takenTonight],
        now: DateTime(2026, 12, 26, 19, 56),
        horizonDays: 3,
      );

      expect(upcoming.first.dateKey, '2026-12-27');
      expect(upcoming.first.timeStr, '08:00');
    });

    test('UserProfile enforces mandatory notifications and defaults alarm OFF', () {
      final profile = UserProfile.fromMap({
        'email': 'test@example.com',
        'notificationsEnabled': false, // Legacy false must still keep mandatory ON
      }, 'u1');
      expect(profile.notificationsEnabled, isTrue);
      expect(profile.optionalAlarmEnabled, isFalse);
      expect(profile.snoozeDurationMinutes, 10);
      expect(profile.vibrationEnabled, isTrue);
    });
  });
}
