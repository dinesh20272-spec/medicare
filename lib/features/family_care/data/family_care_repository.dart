import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/errors/firestore_error_info.dart';
import '../../medicines/domain/medicine.dart';
import '../../reminders/domain/reminder_log.dart';
import '../domain/care_link.dart';

class FamilyCareRepository {
  final FirebaseFirestore _firestore;

  FamilyCareRepository({required FirebaseFirestore firestore})
      : _firestore = firestore;

  Stream<List<CareLink>> watchSentInvites(String patientUid) {
    return _firestore
        .collection('care_links')
        .where('patientUid', isEqualTo: patientUid)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => CareLink.fromMap(d.data(), d.id))
            .where((l) => l.status != 'revoked')
            .toList())
        .handleError((Object error) {
      FirestoreErrorInfo.logIfPermissionError(
        error,
        FirestoreOperationType.list,
        'care_links',
      );
    });
  }

  Stream<List<CareLink>> watchReceivedLinks(String caregiverEmail) {
    final normalized = caregiverEmail.trim().toLowerCase();
    if (normalized.isEmpty) return Stream.value(const []);
    return _firestore
        .collection('care_links')
        .where('caregiverEmail', isEqualTo: normalized)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => CareLink.fromMap(d.data(), d.id))
            .where((l) => l.status != 'revoked')
            .toList())
        .handleError((Object error) {
      FirestoreErrorInfo.logIfPermissionError(
        error,
        FirestoreOperationType.list,
        'care_links',
      );
    });
  }

  Future<void> inviteCaregiver({
    required String patientUid,
    required String patientName,
    required String patientEmail,
    required String caregiverEmail,
    required String permission,
  }) async {
    final normalized = caregiverEmail.trim().toLowerCase();
    final safeEmailKey = normalized.replaceAll(RegExp(r'[^a-z0-9]'), '_');
    final linkId = '${patientUid}_$safeEmailKey';
    final link = CareLink(
      id: linkId,
      patientUid: patientUid,
      patientName: patientName.isEmpty ? patientEmail : patientName,
      patientEmail: patientEmail,
      caregiverEmail: normalized,
      permission: permission,
      status: 'pending',
    );
    await _firestore
        .collection('care_links')
        .doc(linkId)
        .set(link.toMap(), SetOptions(merge: true));
  }

  Future<void> acceptInvite(CareLink link, String caregiverUid) async {
    await _firestore.collection('care_links').doc(link.id).update({
      'caregiverUid': caregiverUid,
      'status': 'active',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _firestore
        .collection('users')
        .doc(link.patientUid)
        .collection('caregivers')
        .doc(caregiverUid)
        .set({
      'caregiverUid': caregiverUid,
      'caregiverEmail': link.caregiverEmail,
      'permission': link.permission,
      'linkId': link.id,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> revokeAccess(CareLink link) async {
    await _firestore.collection('care_links').doc(link.id).update({
      'status': 'revoked',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (link.caregiverUid != null && link.caregiverUid!.isNotEmpty) {
      await _firestore
          .collection('users')
          .doc(link.patientUid)
          .collection('caregivers')
          .doc(link.caregiverUid)
          .delete();
    }
  }

  Stream<List<Medicine>> watchSharedMedicines(String patientUid) {
    return _firestore
        .collection('users')
        .doc(patientUid)
        .collection('medicines')
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => Medicine.fromMap(d.data(), d.id)).toList());
  }

  Stream<List<ReminderLog>> watchSharedReminders(String patientUid) {
    return _firestore
        .collection('users')
        .doc(patientUid)
        .collection('reminders')
        .orderBy('scheduledTime', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ReminderLog.fromMap(d.data(), d.id)).toList());
  }
}
