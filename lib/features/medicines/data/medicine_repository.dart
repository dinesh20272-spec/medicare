import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/errors/firestore_error_info.dart';
import '../../../core/services/notification_service.dart';
import '../domain/medicine.dart';
import '../../reminders/domain/reminder_log.dart';

class MedicineRepository {
  final FirebaseFirestore _firestore;

  MedicineRepository({required FirebaseFirestore firestore})
      : _firestore = firestore;

  Stream<List<Medicine>> watchMedicines(String uid) {
    final path = 'users/$uid/medicines';
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('medicines')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((doc) => Medicine.fromMap(doc.data(), doc.id))
          .toList();
      NotificationService.instance.rescheduleAll(list);
      return list;
    }).handleError((Object error) {
      FirestoreErrorInfo.logIfPermissionError(
        error,
        FirestoreOperationType.list,
        path,
      );
    });
  }

  Future<void> saveMedicine(String uid, Medicine medicine,
      {bool isNew = false}) async {
    final path = 'users/$uid/medicines/${medicine.id}';
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('medicines')
          .doc(medicine.id)
          .set(medicine.toMap(isNew: isNew), SetOptions(merge: true));
    } catch (e) {
      FirestoreErrorInfo.logIfPermissionError(
        e,
        FirestoreOperationType.write,
        path,
      );
      rethrow;
    }
  }

  Future<void> deleteMedicine(String uid, String medicineId) async {
    final path = 'users/$uid/medicines/$medicineId';
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('medicines')
          .doc(medicineId)
          .delete();
    } catch (e) {
      FirestoreErrorInfo.logIfPermissionError(
        e,
        FirestoreOperationType.delete,
        path,
      );
      rethrow;
    }
  }

  Future<void> updateStatus(String uid, String medicineId, String status) async {
    final path = 'users/$uid/medicines/$medicineId';
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('medicines')
          .doc(medicineId)
          .update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      FirestoreErrorInfo.logIfPermissionError(
        e,
        FirestoreOperationType.update,
        path,
      );
      rethrow;
    }
  }

  Stream<List<ReminderLog>> watchReminderLogs(String uid) {
    final path = 'users/$uid/reminders';
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('reminders')
        .orderBy('scheduledTime', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => ReminderLog.fromMap(doc.data(), doc.id))
            .toList())
        .handleError((Object error) {
      FirestoreErrorInfo.logIfPermissionError(
        error,
        FirestoreOperationType.list,
        path,
      );
    });
  }

  Future<void> logReminderAction({
    required String uid,
    required TodayReminderItem item,
    required String status, // 'completed' or 'skipped'
    String? notes,
  }) async {
    final path = 'users/$uid/reminders/${item.logId}';
    final now = DateTime.now();
    final dateKey =
        '${item.scheduledTime.year}-${item.scheduledTime.month.toString().padLeft(2, '0')}-${item.scheduledTime.day.toString().padLeft(2, '0')}';

    final log = ReminderLog(
      id: item.logId,
      ownerId: uid,
      medicineId: item.medicineId,
      medicineName: item.medicineName,
      medicineStrength: item.strength,
      scheduledDateKey: dateKey,
      timeSlot: item.timeSlot,
      scheduledTime: item.scheduledTime,
      status: status,
      actionTime: now,
      notes: notes,
    );

    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('reminders')
          .doc(item.logId)
          .set(log.toMap(), SetOptions(merge: true));
    } catch (e) {
      FirestoreErrorInfo.logIfPermissionError(
        e,
        FirestoreOperationType.write,
        path,
      );
      rethrow;
    }
  }
}
