import 'package:cloud_firestore/cloud_firestore.dart';

class CareLink {
  final String id;
  final String patientUid;
  final String patientName;
  final String patientEmail;
  final String caregiverEmail;
  final String? caregiverUid;
  final String permission; // 'view_only' or 'manage_reminders'
  final String status; // 'pending', 'active', 'revoked'
  final DateTime? createdAt;

  const CareLink({
    required this.id,
    required this.patientUid,
    required this.patientName,
    required this.patientEmail,
    required this.caregiverEmail,
    this.caregiverUid,
    this.permission = 'view_only',
    this.status = 'pending',
    this.createdAt,
  });

  factory CareLink.fromMap(Map<String, dynamic> map, String id) {
    return CareLink(
      id: id,
      patientUid: (map['patientUid'] as String?) ?? '',
      patientName: (map['patientName'] as String?) ?? '',
      patientEmail: (map['patientEmail'] as String?) ?? '',
      caregiverEmail: (map['caregiverEmail'] as String?) ?? '',
      caregiverUid: map['caregiverUid'] as String?,
      permission: (map['permission'] as String?) ?? 'view_only',
      status: (map['status'] as String?) ?? 'pending',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'patientUid': patientUid,
      'patientName': patientName,
      'patientEmail': patientEmail,
      'caregiverEmail': caregiverEmail.toLowerCase(),
      'caregiverUid': caregiverUid,
      'permission': permission,
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
