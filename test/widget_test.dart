import 'package:flutter_test/flutter_test.dart';
import 'package:medicare/features/medicines/domain/medicine.dart';

void main() {
  test('Medicine schedule evaluation respects daily and specific days', () {
    final dailyMed = Medicine(
      id: 'm1',
      ownerId: 'u1',
      name: 'Metformin',
      startDate: DateTime(2026, 1, 1),
      reminderTimes: const ['08:00', '20:00'],
      repeatFrequency: 'daily',
    );
    expect(dailyMed.isScheduledOnDate(DateTime(2026, 1, 5)), isTrue);

    final mondayOnly = Medicine(
      id: 'm2',
      ownerId: 'u1',
      name: 'Vitamin D',
      startDate: DateTime(2026, 1, 1),
      reminderTimes: const ['09:00'],
      repeatFrequency: 'specific_days',
      selectedDays: const [DateTime.monday],
    );
    expect(mondayOnly.isScheduledOnDate(DateTime(2026, 1, 5)), isTrue);
    expect(mondayOnly.isScheduledOnDate(DateTime(2026, 1, 6)), isFalse);
  });
}
