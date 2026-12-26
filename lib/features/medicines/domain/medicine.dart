import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/reminder_intelligence.dart';

class Medicine {
  final String id;
  final String ownerId;
  final String name;
  final String? description;
  final String? strength;
  final String? notes;
  final String? prescribedInstructions;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isOngoing;
  final List<String> reminderTimes; // e.g. ['08:00', '20:00']
  final Map<String, String> timeSlotLabels; // e.g. {'08:00': 'Morning'}
  final bool alarmEnabled;
  final String repeatFrequency; // 'daily', 'specific_days', 'every_other_day'
  final List<int> selectedDays; // 1=Mon .. 7=Sun
  final String status; // 'active', 'paused', 'completed'
  final String entryMethod; // 'manual', 'camera', 'voice'
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Medicine({
    required this.id,
    required this.ownerId,
    required this.name,
    this.description,
    this.strength,
    this.notes,
    this.prescribedInstructions,
    required this.startDate,
    this.endDate,
    this.isOngoing = true,
    required this.reminderTimes,
    this.timeSlotLabels = const {},
    this.alarmEnabled = false,
    this.repeatFrequency = 'daily',
    this.selectedDays = const [1, 2, 3, 4, 5, 6, 7],
    this.status = 'active',
    this.entryMethod = 'manual',
    this.createdAt,
    this.updatedAt,
  });

  String slotForTime(String timeStr) {
    return TimeSlotHelper.slotForTime(timeStr, overrides: timeSlotLabels);
  }

  bool isScheduledOnDate(DateTime date) {
    final dayOnly = DateTime(date.year, date.month, date.day);
    final startOnly = DateTime(startDate.year, startDate.month, startDate.day);
    if (dayOnly.isBefore(startOnly)) return false;
    if (!isOngoing && endDate != null) {
      final endOnly = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (dayOnly.isAfter(endOnly)) return false;
    }

    switch (repeatFrequency) {
      case 'specific_days':
        return selectedDays.contains(dayOnly.weekday);
      case 'every_other_day':
        final diff = dayOnly.difference(startOnly).inDays;
        return diff % 2 == 0;
      case 'daily':
      default:
        return true;
    }
  }

  String get scheduleSummary {
    final times = reminderTimes
        .map((t) => '${slotForTime(t)} (${TimeSlotHelper.format12Hour(t)})')
        .join(', ');
    switch (repeatFrequency) {
      case 'specific_days':
        const names = {
          1: 'Mon',
          2: 'Tue',
          3: 'Wed',
          4: 'Thu',
          5: 'Fri',
          6: 'Sat',
          7: 'Sun',
        };
        final days = selectedDays.map((d) => names[d] ?? '').join(', ');
        return '$days • $times';
      case 'every_other_day':
        return 'Every other day • $times';
      case 'daily':
      default:
        return 'Daily • $times';
    }
  }

  factory Medicine.fromMap(Map<String, dynamic> map, String id) {
    final rawSlots = map['timeSlotLabels'];
    final slotMap = <String, String>{};
    if (rawSlots is Map) {
      for (final entry in rawSlots.entries) {
        if (entry.key is String && entry.value is String) {
          slotMap[entry.key as String] = entry.value as String;
        }
      }
    }

    return Medicine(
      id: id,
      ownerId: (map['ownerId'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      description: map['description'] as String?,
      strength: map['strength'] as String?,
      notes: map['notes'] as String?,
      prescribedInstructions: map['prescribedInstructions'] as String?,
      startDate: (map['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (map['endDate'] as Timestamp?)?.toDate(),
      isOngoing: (map['isOngoing'] as bool?) ?? true,
      reminderTimes: List<String>.from(map['reminderTimes'] ?? ['08:00']),
      timeSlotLabels: slotMap,
      alarmEnabled: (map['alarmEnabled'] as bool?) ?? false,
      repeatFrequency: (map['repeatFrequency'] as String?) ?? 'daily',
      selectedDays:
          List<int>.from(map['selectedDays'] ?? const [1, 2, 3, 4, 5, 6, 7]),
      status: (map['status'] as String?) ?? 'active',
      entryMethod: (map['entryMethod'] as String?) ?? 'manual',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap({bool isNew = false}) {
    return {
      'id': id,
      'ownerId': ownerId,
      'name': name,
      'description': description,
      'strength': strength,
      'notes': notes,
      'prescribedInstructions': prescribedInstructions,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'isOngoing': isOngoing,
      'reminderTimes': reminderTimes,
      'timeSlotLabels': timeSlotLabels,
      'alarmEnabled': alarmEnabled,
      'repeatFrequency': repeatFrequency,
      'selectedDays': selectedDays,
      'status': status,
      'entryMethod': entryMethod,
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Medicine copyWith({
    String? name,
    String? description,
    String? strength,
    String? notes,
    String? prescribedInstructions,
    DateTime? startDate,
    DateTime? endDate,
    bool? isOngoing,
    List<String>? reminderTimes,
    Map<String, String>? timeSlotLabels,
    bool? alarmEnabled,
    String? repeatFrequency,
    List<int>? selectedDays,
    String? status,
  }) {
    return Medicine(
      id: id,
      ownerId: ownerId,
      name: name ?? this.name,
      description: description ?? this.description,
      strength: strength ?? this.strength,
      notes: notes ?? this.notes,
      prescribedInstructions:
          prescribedInstructions ?? this.prescribedInstructions,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isOngoing: isOngoing ?? this.isOngoing,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      timeSlotLabels: timeSlotLabels ?? this.timeSlotLabels,
      alarmEnabled: alarmEnabled ?? this.alarmEnabled,
      repeatFrequency: repeatFrequency ?? this.repeatFrequency,
      selectedDays: selectedDays ?? this.selectedDays,
      status: status ?? this.status,
      entryMethod: entryMethod,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
