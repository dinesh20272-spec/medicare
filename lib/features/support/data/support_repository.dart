import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_constants.dart';
import '../domain/support_ticket.dart';

class SupportSubmissionResult {
  final SupportTicket ticket;
  final bool emailDelivered;
  final bool ackEmailDelivered;
  final String? errorMessage;

  const SupportSubmissionResult({
    required this.ticket,
    required this.emailDelivered,
    required this.ackEmailDelivered,
    this.errorMessage,
  });
}

class SupportReplyResult {
  final bool emailDelivered;
  final String? errorMessage;

  const SupportReplyResult({
    required this.emailDelivered,
    this.errorMessage,
  });
}

class SupportRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  SupportRepository(this._firestore, this._auth);

  static const Set<String> _adminEmails = {
    'dinesh20272@gmail.com',
    'medicare.customercaree@gmail.com',
  };

  CollectionReference<Map<String, dynamic>> get _ticketsRef =>
      _firestore.collection('support_tickets');

  Future<bool> isCurrentUserAdmin(User? user) async {
    if (user == null || !user.emailVerified) return false;
    final email = (user.email ?? '').trim().toLowerCase();
    if (_adminEmails.contains(email)) return true;
    try {
      final doc =
          await _firestore.collection('support_admins').doc(user.uid).get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  Stream<List<SupportTicket>> watchMyTickets(String uid) {
    return _ticketsRef
        .where('ownerUid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => SupportTicket.fromMap(d.data(), d.id))
          .toList();
      list.sort(
        (a, b) => (b.createdAt ?? DateTime(2000))
            .compareTo(a.createdAt ?? DateTime(2000)),
      );
      return list;
    });
  }

  Stream<List<SupportTicket>> watchAllTickets() {
    return _ticketsRef.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => SupportTicket.fromMap(d.data(), d.id))
          .toList();
      list.sort(
        (a, b) => (b.createdAt ?? DateTime(2000))
            .compareTo(a.createdAt ?? DateTime(2000)),
      );
      return list;
    });
  }

  Stream<List<SupportMessage>> watchMessages(String ticketId) {
    return _ticketsRef
        .doc(ticketId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => SupportMessage.fromMap(d.data(), d.id))
              .toList(),
        );
  }

  Future<SupportSubmissionResult> submitTicket({
    required String customerName,
    required String customerEmail,
    required String category,
    required String subject,
    required String description,
    String? screenshotBase64,
    String source = 'android_app',
  }) async {
    final user = _auth.currentUser;
    final ticketId = SupportTicket.generateTicketId();

    final initialTicket = SupportTicket(
      ticketId: ticketId,
      ownerUid: user?.uid,
      customerName: customerName.trim(),
      customerEmail: customerEmail.trim(),
      category: category,
      subject: subject.trim(),
      description: description.trim(),
      screenshotBase64: screenshotBase64,
      status: SupportTicketStatus.newTicket,
      source: source,
      emailDelivered: false,
      ackEmailDelivered: false,
    );

    if (user != null) {
      await _ticketsRef.doc(ticketId).set(initialTicket.toMap(isNew: true));
      final msgId = const Uuid().v4();
      await _ticketsRef.doc(ticketId).collection('messages').doc(msgId).set(
            SupportMessage(
              id: msgId,
              senderRole: 'customer',
              senderName: customerName.trim(),
              senderEmail: customerEmail.trim(),
              body: description.trim(),
              emailDelivered: false,
            ).toMap(isNew: true),
          );
    }

    var emailSent = false;
    var ackSent = false;
    String? errorMsg;

    try {
      final resp = await http
          .post(
            Uri.parse('${AppConstants.supportApiBaseUrl}/api/support/submit'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'ticketId': ticketId,
              'customerName': customerName.trim(),
              'customerEmail': customerEmail.trim(),
              'category': category,
              'subject': subject.trim(),
              'description': description.trim(),
              'source': source,
              if (screenshotBase64 != null) 'screenshotBase64': screenshotBase64,
            }),
          )
          .timeout(const Duration(seconds: 25));

      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      emailSent = (body['emailSent'] as bool?) ?? false;
      ackSent = (body['ackSent'] as bool?) ?? false;
      if (resp.statusCode != 200 || !emailSent) {
        errorMsg = (body['error'] as String?) ??
            'Support email delivery failed (HTTP ${resp.statusCode}).';
      } else if (body['warning'] is String) {
        errorMsg = body['warning'] as String;
      }
    } catch (e) {
      errorMsg = 'Could not reach support email server: $e';
    }

    if (user != null) {
      try {
        await _ticketsRef.doc(ticketId).update({
          'emailDelivered': emailSent,
          'ackEmailDelivered': ackSent,
          'emailError': errorMsg == null
              ? null
              : (errorMsg.length > 500 ? errorMsg.substring(0, 500) : errorMsg),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }

    return SupportSubmissionResult(
      ticket: initialTicket,
      emailDelivered: emailSent,
      ackEmailDelivered: ackSent,
      errorMessage: errorMsg,
    );
  }

  Future<void> updateTicketStatusAndNotes({
    required String ticketId,
    required String status,
    String? internalNotes,
  }) async {
    await _ticketsRef.doc(ticketId).update({
      'status': status,
      'internalNotes': internalNotes?.trim().isEmpty ?? true
          ? null
          : internalNotes!.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<SupportReplyResult> sendAdminReply({
    required SupportTicket ticket,
    required String replyBody,
    String? nextStatus,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      return const SupportReplyResult(
        emailDelivered: false,
        errorMessage: 'You must be signed in as an administrator.',
      );
    }

    final trimmed = replyBody.trim();
    if (trimmed.isEmpty) {
      return const SupportReplyResult(
        emailDelivered: false,
        errorMessage: 'Reply message cannot be empty.',
      );
    }

    var emailSent = false;
    String? errMsg;
    try {
      final idToken = await user.getIdToken();
      final resp = await http
          .post(
            Uri.parse('${AppConstants.supportApiBaseUrl}/api/support/reply'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'ticketId': ticket.ticketId,
              'customerEmail': ticket.customerEmail,
              'customerName': ticket.customerName,
              'subject': ticket.subject,
              'replyBody': trimmed,
            }),
          )
          .timeout(const Duration(seconds: 25));

      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      emailSent = (body['emailSent'] as bool?) ?? false;
      if (resp.statusCode != 200 || !emailSent) {
        errMsg = (body['error'] as String?) ??
            'Reply email delivery failed (HTTP ${resp.statusCode}).';
      }
    } catch (e) {
      errMsg = 'Could not send reply email: $e';
    }

    final msgId = const Uuid().v4();
    await _ticketsRef.doc(ticket.ticketId).collection('messages').doc(msgId).set(
          SupportMessage(
            id: msgId,
            senderRole: 'admin',
            senderName: user.displayName?.isNotEmpty == true
                ? user.displayName!
                : 'MediCare Customer Support',
            senderEmail: AppConstants.supportEmail,
            body: trimmed,
            emailDelivered: emailSent,
          ).toMap(isNew: true),
        );

    final effectiveStatus = nextStatus ??
        (ticket.status == SupportTicketStatus.newTicket
            ? SupportTicketStatus.open
            : ticket.status);
    await _ticketsRef.doc(ticket.ticketId).update({
      'status': effectiveStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return SupportReplyResult(
      emailDelivered: emailSent,
      errorMessage: errMsg,
    );
  }
}
