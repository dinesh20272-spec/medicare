import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/reminder_intelligence.dart';

class ReminderLog {
  final String id;
  final String ownerId;
  final String medicineId;
  final String medicineName;
  final String? medicineStrength;
  final String scheduledDateKey; // YYYY-MM-DD
  final String timeSlot; // HH:mm
  final String slotLabel; // Morning, Afternoon, Evening, Night, Custom
  final DateTime scheduledTime;
  final String status; // 'pending', 'completed' (Taken), 'skipped', 'missed'
  final DateTime? actionTime;
  final String? notes;

  const ReminderLog({
    required this.id,
    required this.ownerId,
    required this.medicineId,
    required this.medicineName,
    this.medicineStrength,
    required this.scheduledDateKey,
    required this.timeSlot,
    this.slotLabel = '',
    required this.scheduledTime,
    required this.status,
    this.actionTime,
    this.notes,
  });

  bool get isTaken => status == 'completed' || status == 'taken';

  String get resolvedSlotLabel => slotLabel.isNotEmpty
      ? slotLabel
      : TimeSlotHelper.slotForTime(timeSlot);

  factory ReminderLog.fromMap(Map<String, dynamic> map, String id) {
    final timeSlot = (map['timeSlot'] as String?) ?? '';
    final storedLabel = (map['slotLabel'] as String?) ?? '';
    return ReminderLog(
      id: id,
      ownerId: (map['ownerId'] as String?) ?? '',
      medicineId: (map['medicineId'] as String?) ?? '',
      medicineName: (map['medicineName'] as String?) ?? '',
      medicineStrength: map['medicineStrength'] as String?,
      scheduledDateKey: (map['scheduledDateKey'] as String?) ?? '',
      timeSlot: timeSlot,
      slotLabel: storedLabel.isNotEmpty
          ? storedLabel
          : TimeSlotHelper.slotForTime(timeSlot),
      scheduledTime:
          (map['scheduledTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: (map['status'] as String?) ?? 'pending',
      actionTime: (map['actionTime'] as Timestamp?)?.toDate(),
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerId': ownerId,
      'medicineId': medicineId,
      'medicineName': medicineName,
      'medicineStrength': medicineStrength,
      'scheduledDateKey': scheduledDateKey,
      'timeSlot': timeSlot,
      'slotLabel': resolvedSlotLabel,
      'scheduledTime': Timestamp.fromDate(scheduledTime),
      'status': status,
      'actionTime':
          actionTime != null ? Timestamp.fromDate(actionTime!) : null,
      'notes': notes,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class TodayReminderItem {
  final String logId;
  final String medicineId;
  final String medicineName;
  final String? strength;
  final String? instructions;
  final String timeSlot; // HH:mm
  final String slotLabel; // Morning, Afternoon, Evening, Night, Custom
  final DateTime scheduledTime;
  final String status; // 'pending', 'completed', 'skipped', 'missed'
  final bool alarmEnabled;
  final String? previousDoseSummary;

  const TodayReminderItem({
    required this.logId,
    required this.medicineId,
    required this.medicineName,
    this.strength,
    this.instructions,
    required this.timeSlot,
    this.slotLabel = '',
    required this.scheduledTime,
    required this.status,
    this.alarmEnabled = false,
    this.previousDoseSummary,
  });

  bool get isTaken => status == 'completed' || status == 'taken';

  String get resolvedSlotLabel => slotLabel.isNotEmpty
      ? slotLabel
      : TimeSlotHelper.slotForTime(timeSlot);
}
