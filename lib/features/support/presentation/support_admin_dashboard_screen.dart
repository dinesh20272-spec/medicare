import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/medicare_ui.dart';
import '../domain/support_ticket.dart';

class SupportAdminDashboardScreen extends ConsumerStatefulWidget {
  const SupportAdminDashboardScreen({super.key});

  @override
  ConsumerState<SupportAdminDashboardScreen> createState() =>
      _SupportAdminDashboardScreenState();
}

class _SupportAdminDashboardScreenState
    extends ConsumerState<SupportAdminDashboardScreen> {
  String _searchQuery = '';
  String _statusFilter = 'all';
  String _categoryFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final isAdminAsync = ref.watch(isSupportAdminProvider);
    final ticketsAsync = ref.watch(allSupportTicketsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Support Admin Dashboard'),
      ),
      body: isAdminAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error checking access: $e')),
        data: (isAdmin) {
          if (!isAdmin) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 56,
                      color: AppTheme.dangerRed,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Administrator Access Required',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Only authorized MediCare support administrators can view customer support tickets.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ticketsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(20),
              child: MediCareSkeletonList(count: 4, itemHeight: 84),
            ),
            error: (e, _) => Center(child: Text('Failed to load tickets: $e')),
            data: (tickets) {
              final total = tickets.length;
              final newCount = tickets
                  .where((t) => t.status == SupportTicketStatus.newTicket)
                  .length;
              final openCount = tickets
                  .where((t) => t.status == SupportTicketStatus.open)
                  .length;
              final inProgressCount = tickets
                  .where((t) => t.status == SupportTicketStatus.inProgress)
                  .length;
              final resolvedCount = tickets
                  .where((t) => t.status == SupportTicketStatus.resolved)
                  .length;
              final bugCount = tickets
                  .where((t) => t.category == SupportCategories.reportBug)
                  .length;
              final feedbackCount = tickets
                  .where((t) => t.category == SupportCategories.sendFeedback)
                  .length;
              final customerMsgCount = tickets
                  .where(
                    (t) =>
                        t.category != SupportCategories.reportBug &&
                        t.category != SupportCategories.sendFeedback,
                  )
                  .length;

              final filtered = tickets.where((t) {
                if (_statusFilter != 'all' && t.status != _statusFilter) {
                  return false;
                }
                if (_categoryFilter != 'all' && t.category != _categoryFilter) {
                  return false;
                }
                if (_searchQuery.isNotEmpty) {
                  final q = _searchQuery.toLowerCase();
                  final match = t.ticketId.toLowerCase().contains(q) ||
                      t.customerName.toLowerCase().contains(q) ||
                      t.customerEmail.toLowerCase().contains(q) ||
                      t.subject.toLowerCase().contains(q) ||
                      t.description.toLowerCase().contains(q);
                  if (!match) return false;
                }
                return true;
              }).toList();

              return SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _MetricChip('Total', total, AppTheme.primaryTeal),
                              _MetricChip('New', newCount, AppTheme.accentCyan),
                              _MetricChip(
                                  'Open', openCount, AppTheme.warningAmber),
                              _MetricChip('In Progress', inProgressCount,
                                  Colors.deepPurple),
                              _MetricChip('Resolved', resolvedCount,
                                  AppTheme.successGreen),
                              _MetricChip('Customer Messages', customerMsgCount,
                                  AppTheme.secondaryEmerald),
                              _MetricChip('Bug Reports', bugCount,
                                  AppTheme.dangerRed),
                              _MetricChip(
                                  'Feedback', feedbackCount, Colors.blueGrey),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            decoration: const InputDecoration(
                              hintText:
                                  'Search by Ticket ID, name, email, or subject...',
                              prefixIcon: Icon(Icons.search_rounded),
                            ),
                            onChanged: (v) =>
                                setState(() => _searchQuery = v.trim()),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final entry in [
                                  ('all', 'All'),
                                  (SupportTicketStatus.newTicket, 'New'),
                                  (SupportTicketStatus.open, 'Open'),
                                  (
                                    SupportTicketStatus.inProgress,
                                    'In Progress'
                                  ),
                                  (SupportTicketStatus.resolved, 'Resolved'),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(entry.$2),
                                      selected: _statusFilter == entry.$1,
                                      onSelected: (_) => setState(
                                          () => _statusFilter = entry.$1),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _categoryFilter,
                            decoration: const InputDecoration(
                              labelText: 'Filter by Category',
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: 'all',
                                child: Text('All Categories'),
                              ),
                              for (final cat in SupportCategories.all)
                                DropdownMenuItem(value: cat, child: Text(cat)),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _categoryFilter = v);
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          if (filtered.isEmpty)
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'No tickets match your current filters.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          else
                            for (final t in filtered)
                              Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => _openTicketSheet(t),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              t.ticketId,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.primaryTeal,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Chip(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              label: Text(
                                                SupportTicketStatus.label(
                                                  t.status,
                                                ),
                                              ),
                                            ),
                                            const Spacer(),
                                            if (t.createdAt != null)
                                              Text(
                                                DateFormat.MMMd()
                                                    .add_jm()
                                                    .format(t.createdAt!),
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          t.subject,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${t.customerName} (${t.customerEmail}) • ${t.category}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          t.description,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _openTicketSheet(SupportTicket ticket) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _AdminTicketManageSheet(ticket: ticket),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _MetricChip(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: color,
              fontSize: 16,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _AdminTicketManageSheet extends ConsumerStatefulWidget {
  final SupportTicket ticket;

  const _AdminTicketManageSheet({required this.ticket});

  @override
  ConsumerState<_AdminTicketManageSheet> createState() =>
      _AdminTicketManageSheetState();
}

class _AdminTicketManageSheetState
    extends ConsumerState<_AdminTicketManageSheet> {
  late String _status;
  late TextEditingController _notesCtrl;
  final _replyCtrl = TextEditingController();
  bool _savingStatus = false;
  bool _sendingReply = false;

  @override
  void initState() {
    super.initState();
    _status = widget.ticket.status;
    _notesCtrl = TextEditingController(text: widget.ticket.internalNotes ?? '');
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveStatusAndNotes() async {
    setState(() => _savingStatus = true);
    try {
      await ref.read(supportRepositoryProvider).updateTicketStatusAndNotes(
            ticketId: widget.ticket.ticketId,
            status: _status,
            internalNotes: _notesCtrl.text,
          );
      if (mounted) {
        showMediCareSuccessSnackBar(context, 'Ticket updated.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update ticket: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingStatus = false);
    }
  }

  Future<void> _sendReply() async {
    if (_replyCtrl.text.trim().isEmpty) return;
    setState(() => _sendingReply = true);
    try {
      final result = await ref.read(supportRepositoryProvider).sendAdminReply(
            ticket: widget.ticket,
            replyBody: _replyCtrl.text.trim(),
            nextStatus: _status == SupportTicketStatus.newTicket
                ? SupportTicketStatus.open
                : _status,
          );
      if (!mounted) return;
      if (result.emailDelivered) {
        _replyCtrl.clear();
        showMediCareSuccessSnackBar(
          context,
          'Reply saved and emailed to ${widget.ticket.customerEmail}.',
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Reply saved in ticket history, but email failed: ${result.errorMessage ?? 'Unknown error'}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingReply = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final messagesAsync = ref.watch(supportMessagesProvider(t.ticketId));
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 28,
        ),
        children: [
          Text(
            '${t.ticketId} • ${t.category}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppTheme.primaryTeal,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t.subject,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${t.customerName} (${t.customerEmail}) • Source: ${t.source}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Text(t.description),
          if (t.screenshotBase64 != null && t.screenshotBase64!.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                base64Decode(t.screenshotBase64!),
                height: 180,
                fit: BoxFit.cover,
              ),
            ),
          ],
          const Divider(height: 28),
          DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Ticket Status'),
            items: SupportTicketStatus.all
                .map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(SupportTicketStatus.label(s)),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _status = v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Internal Admin Notes (Private)',
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              onPressed: _savingStatus ? null : _saveStatusAndNotes,
              child: Text(_savingStatus ? 'Saving...' : 'Save Status & Notes'),
            ),
          ),
          const Divider(height: 28),
          Text(
            'Conversation History',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          messagesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (msgs) => Column(
              children: [
                for (final m in msgs)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: m.senderRole == 'admin'
                          ? AppTheme.primaryTeal.withValues(alpha: 0.1)
                          : theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${m.senderRole == 'admin' ? 'Admin' : m.senderName} • ${m.emailDelivered ? 'Emailed' : 'Saved'}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(m.body),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _replyCtrl,
            decoration: InputDecoration(
              labelText: 'Reply to ${t.customerEmail}',
              hintText: 'Write your reply (sent via email with Ticket ID)...',
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _sendingReply ? null : _sendReply,
              icon: _sendingReply
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: const Text('Send Email Reply'),
            ),
          ),
        ],
      ),
    );
  }
}
