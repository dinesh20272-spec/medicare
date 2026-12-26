import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

class SupportCategories {
  SupportCategories._();

  static const String accountLogin = 'Account/Login Issues';
  static const String medicineReminder = 'Medicine Reminder Issues';
  static const String notificationAlarm = 'Notification and Alarm Issues';
  static const String medicineScanner = 'Medicine Scanner Issues';
  static const String reportProblem = 'Report a Problem';
  static const String reportBug = 'Report a Bug';
  static const String sendFeedback = 'Send Feedback';
  static const String other = 'Other Issues';

  static const List<String> all = [
    accountLogin,
    medicineReminder,
    notificationAlarm,
    medicineScanner,
    reportProblem,
    reportBug,
    sendFeedback,
    other,
  ];
}

class SupportTicketStatus {
  SupportTicketStatus._();

  static const String newTicket = 'new';
  static const String open = 'open';
  static const String inProgress = 'in_progress';
  static const String resolved = 'resolved';

  static const List<String> all = [
    newTicket,
    open,
    inProgress,
    resolved,
  ];

  static String label(String status) {
    switch (status) {
      case newTicket:
        return 'New';
      case open:
        return 'Open';
      case inProgress:
        return 'In Progress';
      case resolved:
        return 'Resolved';
      default:
        return status;
    }
  }
}

class SupportTicket {
  final String ticketId;
  final String? ownerUid;
  final String customerName;
  final String customerEmail;
  final String category;
  final String subject;
  final String description;
  final String? screenshotBase64;
  final String status;
  final String source; // 'android_app' or 'website'
  final String? internalNotes;
  final bool emailDelivered;
  final bool ackEmailDelivered;
  final String? emailError;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SupportTicket({
    required this.ticketId,
    this.ownerUid,
    required this.customerName,
    required this.customerEmail,
    required this.category,
    required this.subject,
    required this.description,
    this.screenshotBase64,
    this.status = SupportTicketStatus.newTicket,
    this.source = 'android_app',
    this.internalNotes,
    this.emailDelivered = false,
    this.ackEmailDelivered = false,
    this.emailError,
    this.createdAt,
    this.updatedAt,
  });

  static String generateTicketId({DateTime? now}) {
    final dt = (now ?? DateTime.now()).toUtc();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    final suffix =
        List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
    return 'MC-$y$m$d-$suffix';
  }

  factory SupportTicket.fromMap(Map<String, dynamic> map, String id) {
    return SupportTicket(
      ticketId: (map['ticketId'] as String?) ?? id,
      ownerUid: map['ownerUid'] as String?,
      customerName: (map['customerName'] as String?) ?? '',
      customerEmail: (map['customerEmail'] as String?) ?? '',
      category: (map['category'] as String?) ?? SupportCategories.other,
      subject: (map['subject'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      screenshotBase64: map['screenshotBase64'] as String?,
      status: (map['status'] as String?) ?? SupportTicketStatus.newTicket,
      source: (map['source'] as String?) ?? 'android_app',
      internalNotes: map['internalNotes'] as String?,
      emailDelivered: (map['emailDelivered'] as bool?) ?? false,
      ackEmailDelivered: (map['ackEmailDelivered'] as bool?) ?? false,
      emailError: map['emailError'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap({bool isNew = false}) {
    return {
      'ticketId': ticketId,
      if (ownerUid != null) 'ownerUid': ownerUid,
      'customerName': customerName,
      'customerEmail': customerEmail,
      'category': category,
      'subject': subject,
      'description': description,
      if (screenshotBase64 != null) 'screenshotBase64': screenshotBase64,
      'status': status,
      'source': source,
      if (internalNotes != null) 'internalNotes': internalNotes,
      'emailDelivered': emailDelivered,
      'ackEmailDelivered': ackEmailDelivered,
      if (emailError != null) 'emailError': emailError,
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class SupportMessage {
  final String id;
  final String senderRole; // 'customer' or 'admin'
  final String senderName;
  final String senderEmail;
  final String body;
  final bool emailDelivered;
  final DateTime? createdAt;

  const SupportMessage({
    required this.id,
    required this.senderRole,
    required this.senderName,
    required this.senderEmail,
    required this.body,
    this.emailDelivered = false,
    this.createdAt,
  });

  factory SupportMessage.fromMap(Map<String, dynamic> map, String id) {
    return SupportMessage(
      id: (map['id'] as String?) ?? id,
      senderRole: (map['senderRole'] as String?) ?? 'customer',
      senderName: (map['senderName'] as String?) ?? '',
      senderEmail: (map['senderEmail'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      emailDelivered: (map['emailDelivered'] as bool?) ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap({bool isNew = true}) {
    return {
      'id': id,
      'senderRole': senderRole,
      'senderName': senderName,
      'senderEmail': senderEmail,
      'body': body,
      'emailDelivered': emailDelivered,
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
