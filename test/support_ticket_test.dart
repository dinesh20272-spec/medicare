import 'package:flutter_test/flutter_test.dart';
import 'package:medicare/core/constants/app_constants.dart';
import 'package:medicare/features/support/domain/support_ticket.dart';

void main() {
  test('Official support email matches exact specification', () {
    expect(AppConstants.supportEmail, 'medicare.customercaree@gmail.com');
  });

  test('SupportTicket.generateTicketId produces valid MC-YYYYMMDD-XXXXXX format', () {
    final id = SupportTicket.generateTicketId(now: DateTime.utc(2026, 12, 26));
    expect(id, matches(RegExp(r'^MC-20261226-[A-Z2-9]{6}$')));
  });

  test('SupportCategories includes all required issue categories', () {
    expect(
      SupportCategories.all,
      containsAll([
        'Account/Login Issues',
        'Medicine Reminder Issues',
        'Notification and Alarm Issues',
        'Medicine Scanner Issues',
        'Report a Problem',
        'Report a Bug',
        'Send Feedback',
        'Other Issues',
      ]),
    );
  });

  test('SupportTicketStatus labels map cleanly', () {
    expect(SupportTicketStatus.label(SupportTicketStatus.newTicket), 'New');
    expect(SupportTicketStatus.label(SupportTicketStatus.open), 'Open');
    expect(
      SupportTicketStatus.label(SupportTicketStatus.inProgress),
      'In Progress',
    );
    expect(
      SupportTicketStatus.label(SupportTicketStatus.resolved),
      'Resolved',
    );
  });
}
