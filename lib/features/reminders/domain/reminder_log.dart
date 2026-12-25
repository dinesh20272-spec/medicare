import 'package:cloud_firestore/cloud_firestore.dart';

class ReminderLog {
  final String id;
  final String ownerId;
  final String medicineId;
  final String medicineName;
  final String? medicineStrength;
  final String scheduledDateKey; // YYYY-MM-DD
  final String timeSlot; // HH:mm
  final DateTime scheduledTime;
  final String status; // 'pending', 'completed', 'skipped'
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
    required this.scheduledTime,
    required this.status,
    this.actionTime,
    this.notes,
  });

  factory ReminderLog.fromMap(Map<String, dynamic> map, String id) {
    return ReminderLog(
      id: id,
      ownerId: (map['ownerId'] as String?) ?? '',
      medicineId: (map['medicineId'] as String?) ?? '',
      medicineName: (map['medicineName'] as String?) ?? '',
      medicineStrength: map['medicineStrength'] as String?,
      scheduledDateKey: (map['scheduledDateKey'] as String?) ?? '',
      timeSlot: (map['timeSlot'] as String?) ?? '',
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
  final String timeSlot;
  final DateTime scheduledTime;
  final String status; // 'pending', 'completed', 'skipped'

  const TodayReminderItem({
    required this.logId,
    required this.medicineId,
    required this.medicineName,
    this.strength,
    this.instructions,
    required this.timeSlot,
    required this.scheduledTime,
    required this.status,
  });
}
