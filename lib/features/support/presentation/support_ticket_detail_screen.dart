import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/support_ticket.dart';

class SupportTicketDetailScreen extends ConsumerWidget {
  final SupportTicket ticket;

  const SupportTicketDetailScreen({super.key, required this.ticket});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messagesAsync = ref.watch(supportMessagesProvider(ticket.ticketId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(ticket.ticketId)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Chip(
                                label: Text(
                                  SupportTicketStatus.label(ticket.status),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  ticket.category,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppTheme.primaryTeal,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            ticket.subject,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(ticket.description),
                          if (ticket.screenshotBase64 != null &&
                              ticket.screenshotBase64!.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                base64Decode(ticket.screenshotBase64!),
                                height: 180,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Text(
                            ticket.emailDelivered
                                ? 'Email delivered to Support${ticket.ackEmailDelivered ? ' • Acknowledgement sent' : ''}'
                                : 'Email delivery pending${ticket.emailError != null ? ': ${ticket.emailError}' : ''}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: ticket.emailDelivered
                                  ? AppTheme.successGreen
                                  : AppTheme.warningAmber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Conversation',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  messagesAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Text('Failed to load messages: $e'),
                    data: (messages) {
                      if (messages.isEmpty) {
                        return const Text('No replies yet.');
                      }
                      return Column(
                        children: [
                          for (final m in messages)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: m.senderRole == 'admin'
                                    ? AppTheme.primaryTeal
                                        .withValues(alpha: 0.09)
                                    : theme.colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: m.senderRole == 'admin'
                                      ? AppTheme.primaryTeal
                                          .withValues(alpha: 0.25)
                                      : Colors.transparent,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        m.senderRole == 'admin'
                                            ? 'MediCare Support'
                                            : m.senderName,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: m.senderRole == 'admin'
                                              ? AppTheme.primaryTeal
                                              : null,
                                        ),
                                      ),
                                      if (m.createdAt != null)
                                        Text(
                                          DateFormat.MMMd()
                                              .add_jm()
                                              .format(m.createdAt!),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(m.body),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
