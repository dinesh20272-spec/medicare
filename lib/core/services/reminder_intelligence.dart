import 'dart:convert';
import '../../features/medicines/domain/medicine.dart';
import '../../features/reminders/domain/reminder_log.dart';

enum PreviousDoseState {
  none,
  taken,
  skipped,
  unconfirmed,
}

class PreviousDoseContext {
  final PreviousDoseState state;
  final String slotLabel;
  final String timeLabel;
  final DateTime? confirmedAt;

  const PreviousDoseContext({
    required this.state,
    this.slotLabel = '',
    this.timeLabel = '',
    this.confirmedAt,
  });

  String? get statusSentence {
    if (state == PreviousDoseState.none || slotLabel.isEmpty) return null;
    final lowerSlot = slotLabel.toLowerCase();
    switch (state) {
      case PreviousDoseState.taken:
        return 'You confirmed your $lowerSlot medicine.';
      case PreviousDoseState.skipped:
        return 'Your $lowerSlot reminder was skipped.';
      case PreviousDoseState.unconfirmed:
        return 'Your $lowerSlot reminder is still unconfirmed.';
      case PreviousDoseState.none:
        return null;
    }
  }

  String? get shortTag {
    if (state == PreviousDoseState.none || slotLabel.isEmpty) return null;
    switch (state) {
      case PreviousDoseState.taken:
        return '$slotLabel confirmed';
      case PreviousDoseState.skipped:
        return '$slotLabel skipped';
      case PreviousDoseState.unconfirmed:
        return '$slotLabel unconfirmed';
      case PreviousDoseState.none:
        return null;
    }
  }
}

class ScheduledOccurrencePayloadItem {
  final String logId;
  final String medicineId;
  final String medicineName;
  final String? strength;
  final String? instructions;
  final String dateKey;
  final String timeStr;
  final String slotLabel;
  final String scheduledIso;
  final bool alarmEnabled;
  final PreviousDoseState previousState;
  final String? previousSummary;

  const ScheduledOccurrencePayloadItem({
    required this.logId,
    required this.medicineId,
    required this.medicineName,
    this.strength,
    this.instructions,
    required this.dateKey,
    required this.timeStr,
    required this.slotLabel,
    required this.scheduledIso,
    required this.alarmEnabled,
    this.previousState = PreviousDoseState.none,
    this.previousSummary,
  });

  Map<String, dynamic> toJson() => {
        'logId': logId,
        'medicineId': medicineId,
        'medicineName': medicineName,
        'strength': strength,
        'instructions': instructions,
        'dateKey': dateKey,
        'timeStr': timeStr,
        'slotLabel': slotLabel,
        'scheduledIso': scheduledIso,
        'alarmEnabled': alarmEnabled,
        'previousState': previousState.name,
        'previousSummary': previousSummary,
      };

  factory ScheduledOccurrencePayloadItem.fromJson(Map<String, dynamic> map) {
    final prevName = (map['previousState'] as String?) ?? 'none';
    final prevState = PreviousDoseState.values.firstWhere(
      (v) => v.name == prevName,
      orElse: () => PreviousDoseState.none,
    );
    return ScheduledOccurrencePayloadItem(
      logId: (map['logId'] as String?) ?? '',
      medicineId: (map['medicineId'] as String?) ?? '',
      medicineName: (map['medicineName'] as String?) ?? '',
      strength: map['strength'] as String?,
      instructions: map['instructions'] as String?,
      dateKey: (map['dateKey'] as String?) ?? '',
      timeStr: (map['timeStr'] as String?) ?? '08:00',
      slotLabel: (map['slotLabel'] as String?) ?? 'Morning',
      scheduledIso: (map['scheduledIso'] as String?) ?? '',
      alarmEnabled: (map['alarmEnabled'] as bool?) ?? false,
      previousState: prevState,
      previousSummary: map['previousSummary'] as String?,
    );
  }
}

class SlotNotificationContent {
  final int notificationId;
  final int alarmNotificationId;
  final DateTime scheduledTime;
  final String dateKey;
  final String timeStr;
  final String slotLabel;
  final String title;
  final String compactBody;
  final String bigTextBody;
  final List<String> inboxLines;
  final String summaryText;
  final bool alarmEnabled;
  final int snoozeMinutes;
  final String? alarmSoundUri;
  final bool vibrationEnabled;
  final List<ScheduledOccurrencePayloadItem> items;

  const SlotNotificationContent({
    required this.notificationId,
    required this.alarmNotificationId,
    required this.scheduledTime,
    required this.dateKey,
    required this.timeStr,
    required this.slotLabel,
    required this.title,
    required this.compactBody,
    required this.bigTextBody,
    required this.inboxLines,
    required this.summaryText,
    required this.alarmEnabled,
    this.snoozeMinutes = 10,
    this.alarmSoundUri,
    this.vibrationEnabled = true,
    required this.items,
  });

  bool get isGrouped => items.length > 1;

  String encodePayload() => jsonEncode({
        'dateKey': dateKey,
        'timeStr': timeStr,
        'slotLabel': slotLabel,
        'scheduledIso': scheduledTime.toIso8601String(),
        'alarmEnabled': alarmEnabled,
        'snoozeMinutes': snoozeMinutes,
        'alarmSoundUri': alarmSoundUri,
        'vibrationEnabled': vibrationEnabled,
        'items': items.map((i) => i.toJson()).toList(),
      });

  static SlotNotificationContent? decodePayload(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final rawItems = (decoded['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ScheduledOccurrencePayloadItem.fromJson)
          .toList();
      if (rawItems.isEmpty) return null;
      final scheduledTime = DateTime.tryParse(
            (decoded['scheduledIso'] as String?) ?? '',
          ) ??
          DateTime.now();
      final dateKey = (decoded['dateKey'] as String?) ??
          TimeSlotHelper.dateKey(scheduledTime);
      final timeStr = (decoded['timeStr'] as String?) ?? '08:00';
      final slotLabel = (decoded['slotLabel'] as String?) ??
          TimeSlotHelper.slotForTime(timeStr);
      final alarmEnabled = (decoded['alarmEnabled'] as bool?) ?? false;
      final snoozeMinutes = (decoded['snoozeMinutes'] as num?)?.toInt() ?? 10;
      final alarmSoundUri = decoded['alarmSoundUri'] as String?;
      final vibrationEnabled = (decoded['vibrationEnabled'] as bool?) ?? true;
      return SlotNotificationContent(
        notificationId: TimeSlotHelper.slotNotificationId(dateKey, timeStr),
        alarmNotificationId:
            TimeSlotHelper.alarmNotificationId(dateKey, timeStr),
        scheduledTime: scheduledTime,
        dateKey: dateKey,
        timeStr: timeStr,
        slotLabel: slotLabel,
        title: 'MediCare | MEDICINE REMINDER',
        compactBody: rawItems.map((e) => e.medicineName).join(', '),
        bigTextBody: rawItems.map((e) => e.medicineName).join('\n'),
        inboxLines: rawItems.map((e) => e.medicineName).toList(),
        summaryText: '$slotLabel • ${TimeSlotHelper.format12Hour(timeStr)}',
        alarmEnabled: alarmEnabled,
        snoozeMinutes: snoozeMinutes,
        alarmSoundUri: alarmSoundUri,
        vibrationEnabled: vibrationEnabled,
        items: rawItems,
      );
    } catch (_) {
      return null;
    }
  }
}

class TimeSlotHelper {
  TimeSlotHelper._();

  static const List<String> standardSlots = [
    'Morning',
    'Afternoon',
    'Evening',
    'Night',
    'Custom',
  ];

  static String slotForTime(String hhmm, {Map<String, String>? overrides}) {
    final override = overrides?[hhmm];
    if (override != null && override.trim().isNotEmpty) {
      return override.trim();
    }
    final parts = hhmm.split(':');
    final hour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 8) : 8;
    if (hour >= 5 && hour < 12) return 'Morning';
    if (hour >= 12 && hour < 17) return 'Afternoon';
    if (hour >= 17 && hour < 20) return 'Evening';
    return 'Night';
  }

  static String greetingForSlot(String slotLabel) {
    switch (slotLabel.toLowerCase()) {
      case 'morning':
        return 'Good morning!';
      case 'afternoon':
        return 'Good afternoon!';
      case 'evening':
      case 'night':
        return 'Good evening!';
      default:
        return 'Hello!';
    }
  }

  static String format12Hour(String hhmm) {
    final parts = hhmm.split(':');
    final hour24 = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 8) : 8;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $period';
  }

  static String dateKey(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String logId(String medicineId, DateTime date, String hhmm) {
    return '${medicineId}_${dateKey(date)}_${hhmm.replaceAll(':', '')}';
  }

  /// Mandatory notification ID space: 100,000 .. 4,999,999
  static int slotNotificationId(String dateKey, String hhmm) {
    final key = '$dateKey|$hhmm';
    final hash = key.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x3FFFFFF);
    return 100000 + (hash % 4800000);
  }

  /// Optional alarm notification ID space: 5,000,000 .. 8,999,999
  static int alarmNotificationId(String dateKey, String hhmm) {
    return 5000000 + (slotNotificationId(dateKey, hhmm) % 3900000);
  }

  /// One-off snooze notification ID space: 9,000,000+
  static int snoozeNotificationId(String dateKey, String hhmm) {
    return 9000000 + (slotNotificationId(dateKey, hhmm) % 900000);
  }
}

class ReminderIntelligence {
  ReminderIntelligence._();

  static PreviousDoseContext findPreviousOccurrence({
    required Medicine medicine,
    required DateTime scheduledTime,
    required List<ReminderLog> logs,
  }) {
    final logById = {for (final l in logs) l.id: l};
    final sortedTimes = List<String>.from(medicine.reminderTimes)..sort();
    if (sortedTimes.isEmpty) {
      return const PreviousDoseContext(state: PreviousDoseState.none);
    }

    for (var backDays = 0; backDays <= 7; backDays++) {
      final candidateDate = DateTime(
        scheduledTime.year,
        scheduledTime.month,
        scheduledTime.day - backDays,
      );
      if (!medicine.isScheduledOnDate(candidateDate)) continue;

      for (var i = sortedTimes.length - 1; i >= 0; i--) {
        final tStr = sortedTimes[i];
        final parts = tStr.split(':');
        if (parts.length != 2) continue;
        final h = int.tryParse(parts[0]) ?? 8;
        final m = int.tryParse(parts[1]) ?? 0;
        final occTime = DateTime(
          candidateDate.year,
          candidateDate.month,
          candidateDate.day,
          h,
          m,
        );
        if (!occTime.isBefore(scheduledTime)) continue;

        final prevSlot = medicine.slotForTime(tStr);
        final prevLogId = TimeSlotHelper.logId(medicine.id, candidateDate, tStr);
        final prevLog = logById[prevLogId];
        final timeFormatted = TimeSlotHelper.format12Hour(tStr);

        if (prevLog != null && prevLog.isTaken) {
          return PreviousDoseContext(
            state: PreviousDoseState.taken,
            slotLabel: prevSlot,
            timeLabel: timeFormatted,
            confirmedAt: prevLog.actionTime,
          );
        }
        if (prevLog != null && prevLog.status == 'skipped') {
          return PreviousDoseContext(
            state: PreviousDoseState.skipped,
            slotLabel: prevSlot,
            timeLabel: timeFormatted,
          );
        }
        return PreviousDoseContext(
          state: PreviousDoseState.unconfirmed,
          slotLabel: prevSlot,
          timeLabel: timeFormatted,
        );
      }
    }

    return const PreviousDoseContext(state: PreviousDoseState.none);
  }

  static List<SlotNotificationContent> buildUpcomingNotifications({
    required List<Medicine> medicines,
    required List<ReminderLog> logs,
    required DateTime now,
    int horizonDays = 7,
    bool allowOptionalAlarms = true,
    int snoozeMinutes = 10,
    String? alarmSoundUri,
    bool vibrationEnabled = true,
  }) {
    final logById = {for (final l in logs) l.id: l};
    final grouped = <String, List<(Medicine, DateTime, String)>>{};

    for (final med in medicines) {
      if (med.status != 'active') continue;
      if (med.endDate != null &&
          med.endDate!.isBefore(DateTime(now.year, now.month, now.day))) {
        continue;
      }

      for (final timeStr in med.reminderTimes) {
        final parts = timeStr.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]) ?? 8;
        final minute = int.tryParse(parts[1]) ?? 0;

        for (var dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
          final targetDate = DateTime(
            now.year,
            now.month,
            now.day + dayOffset,
            hour,
            minute,
          );
          if (!targetDate.isAfter(now)) continue;
          if (!med.isScheduledOnDate(targetDate)) continue;

          final id = TimeSlotHelper.logId(med.id, targetDate, timeStr);
          final existingLog = logById[id];
          if (existingLog != null &&
              (existingLog.isTaken || existingLog.status == 'skipped')) {
            continue;
          }

          final dKey = TimeSlotHelper.dateKey(targetDate);
          final groupKey = '$dKey|$timeStr';
          grouped.putIfAbsent(groupKey, () => []).add((med, targetDate, timeStr));
        }
      }
    }

    final results = <SlotNotificationContent>[];
    final sortedKeys = grouped.keys.toList()..sort();
    for (final key in sortedKeys) {
      final entries = grouped[key]!;
      final dt = entries.first.$2;
      final tStr = entries.first.$3;
      results.add(
        buildSlotNotification(
          scheduledTime: dt,
          timeStr: tStr,
          medicines: entries.map((e) => e.$1).toList(),
          logs: logs,
          allowOptionalAlarms: allowOptionalAlarms,
          snoozeMinutes: snoozeMinutes,
          alarmSoundUri: alarmSoundUri,
          vibrationEnabled: vibrationEnabled,
        ),
      );
    }
    return results;
  }

  static SlotNotificationContent buildSlotNotification({
    required DateTime scheduledTime,
    required String timeStr,
    required List<Medicine> medicines,
    required List<ReminderLog> logs,
    bool allowOptionalAlarms = true,
    int snoozeMinutes = 10,
    String? alarmSoundUri,
    bool vibrationEnabled = true,
  }) {
    final dKey = TimeSlotHelper.dateKey(scheduledTime);
    final formattedTime = TimeSlotHelper.format12Hour(timeStr);
    final slotLabels = medicines.map((m) => m.slotForTime(timeStr)).toSet();
    final primarySlot = slotLabels.length == 1
        ? slotLabels.first
        : TimeSlotHelper.slotForTime(timeStr);
    final anyAlarm =
        allowOptionalAlarms && medicines.any((m) => m.alarmEnabled);

    final payloadItems = <ScheduledOccurrencePayloadItem>[];
    final inboxLines = <String>[];

    for (final med in medicines) {
      final slot = med.slotForTime(timeStr);
      final prev = findPreviousOccurrence(
        medicine: med,
        scheduledTime: scheduledTime,
        logs: logs,
      );
      final logId = TimeSlotHelper.logId(med.id, scheduledTime, timeStr);
      final medAlarm = allowOptionalAlarms && med.alarmEnabled;
      payloadItems.add(
        ScheduledOccurrencePayloadItem(
          logId: logId,
          medicineId: med.id,
          medicineName: med.name,
          strength: med.strength,
          instructions: med.prescribedInstructions,
          dateKey: dKey,
          timeStr: timeStr,
          slotLabel: slot,
          scheduledIso: scheduledTime.toIso8601String(),
          alarmEnabled: medAlarm,
          previousState: prev.state,
          previousSummary: prev.statusSentence,
        ),
      );

      final strengthPart = (med.strength != null && med.strength!.isNotEmpty)
          ? ' (${med.strength})'
          : '';
      final tagPart = prev.shortTag != null ? ' — ${prev.shortTag}' : '';
      inboxLines.add('• ${med.name}$strengthPart$tagPart');
    }

    if (medicines.length == 1) {
      final med = medicines.first;
      final item = payloadItems.first;
      final medSlot = item.slotLabel;
      final medLowerSlot = medSlot.toLowerCase();
      final medGreeting = TimeSlotHelper.greetingForSlot(medSlot);
      final prev = findPreviousOccurrence(
        medicine: med,
        scheduledTime: scheduledTime,
        logs: logs,
      );

      final String headline;
      switch (prev.state) {
        case PreviousDoseState.taken:
          headline =
              '$medGreeting You took your ${prev.slotLabel.toLowerCase()} medicine, so take your $medLowerSlot medicine now.';
        case PreviousDoseState.skipped:
          headline =
              "It's time for your $medLowerSlot medicine. Your ${prev.slotLabel.toLowerCase()} reminder was skipped.";
        case PreviousDoseState.unconfirmed:
          headline =
              "It's time for your $medLowerSlot medicine. Your ${prev.slotLabel.toLowerCase()} reminder is still unconfirmed.";
        case PreviousDoseState.none:
          headline =
              "$medGreeting It's time for your scheduled $medLowerSlot medicine.";
      }

      final detailLines = <String>[
        headline,
        'Medicine: ${med.name}',
        if (med.strength != null && med.strength!.isNotEmpty)
          'Strength: ${med.strength}',
        'Schedule: $medSlot',
        'Time: $formattedTime',
        if (med.prescribedInstructions != null &&
            med.prescribedInstructions!.isNotEmpty)
          'Notes: ${med.prescribedInstructions}',
      ];

      final compactParts = <String>[
        med.name,
        if (med.strength != null && med.strength!.isNotEmpty) med.strength!,
        formattedTime,
        if (prev.shortTag != null) prev.shortTag!,
      ];

      return SlotNotificationContent(
        notificationId: TimeSlotHelper.slotNotificationId(dKey, timeStr),
        alarmNotificationId: TimeSlotHelper.alarmNotificationId(dKey, timeStr),
        scheduledTime: scheduledTime,
        dateKey: dKey,
        timeStr: timeStr,
        slotLabel: medSlot,
        title: 'MediCare • $medSlot Reminder',
        compactBody: compactParts.join(' • '),
        bigTextBody: detailLines.join('\n'),
        inboxLines: inboxLines,
        summaryText: '$medSlot • $formattedTime',
        alarmEnabled: anyAlarm,
        snoozeMinutes: snoozeMinutes,
        alarmSoundUri: alarmSoundUri,
        vibrationEnabled: vibrationEnabled,
        items: payloadItems,
      );
    }

    final namesList = medicines.map((m) => m.name).join(', ');
    final bigLines = <String>[
      "It's time for your scheduled ${primarySlot.toLowerCase()} medicines!",
      'Schedule: $primarySlot • $formattedTime',
      ...inboxLines,
    ];

    return SlotNotificationContent(
      notificationId: TimeSlotHelper.slotNotificationId(dKey, timeStr),
      alarmNotificationId: TimeSlotHelper.alarmNotificationId(dKey, timeStr),
      scheduledTime: scheduledTime,
      dateKey: dKey,
      timeStr: timeStr,
      slotLabel: primarySlot,
      title: 'MediCare • $primarySlot Reminder (${medicines.length} Medicines)',
      compactBody: '$namesList • $formattedTime',
      bigTextBody: bigLines.join('\n'),
      inboxLines: inboxLines,
      summaryText: '$primarySlot • $formattedTime',
      alarmEnabled: anyAlarm,
      snoozeMinutes: snoozeMinutes,
      alarmSoundUri: alarmSoundUri,
      vibrationEnabled: vibrationEnabled,
      items: payloadItems,
    );
  }
}
