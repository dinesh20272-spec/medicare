import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/reminder_intelligence.dart';
import '../../firebase_options.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/domain/user_profile.dart';
import '../../features/medicines/data/medicine_repository.dart';
import '../../features/medicines/domain/medicine.dart';
import '../../features/reminders/domain/reminder_log.dart';
import '../../features/family_care/data/family_care_repository.dart';
import '../../features/family_care/domain/care_link.dart';
import '../../features/support/data/support_repository.dart';
import '../../features/support/domain/support_ticket.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instanceFor(
    app: Firebase.app(),
    databaseId: DefaultFirebaseOptions.firestoreDatabaseId,
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    auth: ref.watch(firebaseAuthProvider),
    firestore: ref.watch(firestoreProvider),
  );
});

final medicineRepositoryProvider = Provider<MedicineRepository>((ref) {
  return MedicineRepository(firestore: ref.watch(firestoreProvider));
});

final familyCareRepositoryProvider = Provider<FamilyCareRepository>((ref) {
  return FamilyCareRepository(firestore: ref.watch(firestoreProvider));
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final userProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).watchProfile(user.uid);
});

final medicinesProvider = StreamProvider<List<Medicine>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(medicineRepositoryProvider).watchMedicines(user.uid);
});

final reminderLogsProvider = StreamProvider<List<ReminderLog>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(medicineRepositoryProvider).watchReminderLogs(user.uid);
});

final todayRemindersProvider = Provider<List<TodayReminderItem>>((ref) {
  final medicines = ref.watch(medicinesProvider).value ?? const [];
  final logs = ref.watch(reminderLogsProvider).value ?? const [];
  final profile = ref.watch(userProfileProvider).value;

  // Mandatory medicine notifications remain always enabled whenever active
  // schedules exist; optional alarm preferences customize alarm audio,
  // vibration, and snooze duration independently.
  NotificationService.instance.syncForProfile(
    medicines: medicines,
    logs: logs,
    profile: profile,
  );

  final now = DateTime.now();
  final logById = {for (final l in logs) l.id: l};
  final items = <TodayReminderItem>[];

  for (final med in medicines) {
    if (med.status != 'active') continue;
    if (!med.isScheduledOnDate(now)) continue;

    for (final timeStr in med.reminderTimes) {
      final parts = timeStr.split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = int.tryParse(parts[1]) ?? 0;
      final scheduledTime =
          DateTime(now.year, now.month, now.day, hour, minute);
      final logId = TimeSlotHelper.logId(med.id, now, timeStr);
      final existing = logById[logId];

      final String resolvedStatus;
      if (existing != null &&
          (existing.isTaken || existing.status == 'skipped')) {
        resolvedStatus = existing.status;
      } else if (scheduledTime
          .isBefore(now.subtract(const Duration(minutes: 30)))) {
        resolvedStatus = 'missed';
      } else {
        resolvedStatus = existing?.status ?? 'pending';
      }

      final prev = ReminderIntelligence.findPreviousOccurrence(
        medicine: med,
        scheduledTime: scheduledTime,
        logs: logs,
      );

      items.add(TodayReminderItem(
        logId: logId,
        medicineId: med.id,
        medicineName: med.name,
        strength: med.strength,
        instructions: med.prescribedInstructions,
        timeSlot: timeStr,
        slotLabel: med.slotForTime(timeStr),
        scheduledTime: scheduledTime,
        status: resolvedStatus,
        alarmEnabled: med.alarmEnabled,
        previousDoseSummary: prev.statusSentence,
      ));
    }
  }

  items.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
  return items;
});

final sentCareLinksProvider = StreamProvider<List<CareLink>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(familyCareRepositoryProvider).watchSentInvites(user.uid);
});

final receivedCareLinksProvider = StreamProvider<List<CareLink>>((ref) {
  final user = ref.watch(authStateProvider).value;
  final email = user?.email;
  if (user == null || email == null) return Stream.value(const []);
  return ref.watch(familyCareRepositoryProvider).watchReceivedLinks(email);
});

final themeModeProvider = Provider<ThemeMode>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  switch (profile?.themeMode) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
});

final largeTextProvider = Provider<bool>((ref) {
  return ref.watch(userProfileProvider).value?.largeTextMode ?? false;
});

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  return SupportRepository(
    ref.watch(firestoreProvider),
    ref.watch(firebaseAuthProvider),
  );
});

final isSupportAdminProvider = FutureProvider<bool>((ref) async {
  final user = ref.watch(authStateProvider).value;
  return ref.watch(supportRepositoryProvider).isCurrentUserAdmin(user);
});

final mySupportTicketsProvider = StreamProvider<List<SupportTicket>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(supportRepositoryProvider).watchMyTickets(user.uid);
});

final allSupportTicketsProvider = StreamProvider<List<SupportTicket>>((ref) {
  final isAdmin = ref.watch(isSupportAdminProvider).value ?? false;
  if (!isAdmin) return Stream.value(const []);
  return ref.watch(supportRepositoryProvider).watchAllTickets();
});

final supportMessagesProvider =
    StreamProvider.family<List<SupportMessage>, String>((ref, ticketId) {
  return ref.watch(supportRepositoryProvider).watchMessages(ticketId);
});
