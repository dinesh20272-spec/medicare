import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/web_opener.dart';
import '../../reminders/domain/reminder_log.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).value;
    final user = ref.watch(authStateProvider).value;
    final todayItems = ref.watch(todayRemindersProvider);
    final medsAsync = ref.watch(medicinesProvider);

    final pending = todayItems.where((i) => i.status == 'pending').toList();
    final completed = todayItems.where((i) => i.status == 'completed').toList();
    final nextReminder = pending.isNotEmpty ? pending.first : null;

    final displayName = (profile?.displayName.isNotEmpty ?? false)
        ? profile!.displayName
        : (user?.displayName?.isNotEmpty ?? false)
            ? user!.displayName!
            : 'there';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_greeting()}, $displayName',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('EEEE, MMMM d, y').format(DateTime.now()),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.grey[600],
                              ),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final verified = await context
                              .push<dynamic>('/medicines/scan');
                          if (verified != null && context.mounted) {
                            context.push('/medicines/add', extra: verified);
                          }
                        },
                        icon: const Icon(Icons.document_scanner_outlined),
                        label: const Text('Scan Medicine'),
                      ),
                      FilledButton.icon(
                        onPressed: () => context.push('/medicines/add'),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Quick Add'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (kIsWeb) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryBlue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.secondaryBlue.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline,
                          color: AppTheme.secondaryBlue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConstants.webNotificationNotice,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () =>
                                  openUrlInNewTab('/download.html'),
                              icon: const Icon(Icons.android_rounded, size: 18),
                              label: const Text('⬇ Download MediCare for Android'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (nextReminder != null)
                _NextReminderCard(
                  item: nextReminder,
                  onComplete: () => _markReminder(
                    context,
                    ref,
                    nextReminder,
                    'completed',
                  ),
                  onSkip: () => _markReminder(
                    context,
                    ref,
                    nextReminder,
                    'skipped',
                  ),
                ),
              if (nextReminder != null) const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 520;
                  final stats = [
                    _StatCard(
                      label: 'Pending',
                      value: '${pending.length}',
                      icon: Icons.schedule_rounded,
                      color: AppTheme.warningAmber,
                    ),
                    _StatCard(
                      label: 'Completed',
                      value: '${completed.length}',
                      icon: Icons.check_circle_outline_rounded,
                      color: AppTheme.successGreen,
                    ),
                    _StatCard(
                      label: 'Today Total',
                      value: '${todayItems.length}',
                      icon: Icons.medication_rounded,
                      color: AppTheme.primaryTeal,
                    ),
                  ];
                  if (wide) {
                    return Row(
                      children: [
                        for (var i = 0; i < stats.length; i++) ...[
                          Expanded(child: stats[i]),
                          if (i < stats.length - 1) const SizedBox(width: 12),
                        ],
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < stats.length; i++) ...[
                        stats[i],
                        if (i < stats.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Today's Medicine Reminders",
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton.icon(
                    onPressed: () => context.go('/history'),
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: const Text('History'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              medsAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('Could not load medicines: $err'),
                  ),
                ),
                data: (meds) {
                  if (todayItems.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.medication_liquid_rounded,
                              size: 48,
                              color: AppTheme.primaryTeal,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              meds.isEmpty
                                  ? 'No medicines added yet'
                                  : 'No reminders scheduled for today',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Add a medicine manually, scan a label with your camera, or use voice entry.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () => context.push('/medicines/add'),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add Your First Medicine'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final item in todayItems) ...[
                        _ReminderRowCard(
                          item: item,
                          onComplete: () =>
                              _markReminder(context, ref, item, 'completed'),
                          onSkip: () =>
                              _markReminder(context, ref, item, 'skipped'),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.health_and_safety_outlined,
                          color: AppTheme.primaryTeal),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          AppConstants.medicalDisclaimer,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _markReminder(
    BuildContext context,
    WidgetRef ref,
    TodayReminderItem item,
    String status,
  ) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    try {
      await ref.read(medicineRepositoryProvider).logReminderAction(
            uid: user.uid,
            item: item,
            status: status,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'completed'
                  ? 'Marked ${item.medicineName} as completed.'
                  : 'Skipped ${item.medicineName}.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update reminder: $e')),
        );
      }
    }
  }
}

class _NextReminderCard extends StatelessWidget {
  final TodayReminderItem item;
  final VoidCallback onComplete;
  final VoidCallback onSkip;

  const _NextReminderCard({
    required this.item,
    required this.onComplete,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primaryTeal, AppTheme.secondaryBlue],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active_rounded,
                  color: Colors.white),
              const SizedBox(width: 8),
              const Text(
                'NEXT UPCOMING REMINDER',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  DateFormat.jm().format(item.scheduledTime),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.medicineName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (item.strength != null && item.strength!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.strength!,
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ],
          if (item.instructions != null && item.instructions!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.instructions!,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onComplete,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.primaryTeal,
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Mark Completed'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: onSkip,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                  minimumSize: const Size(88, 48),
                ),
                child: const Text('Skip'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderRowCard extends StatelessWidget {
  final TodayReminderItem item;
  final VoidCallback onComplete;
  final VoidCallback onSkip;

  const _ReminderRowCard({
    required this.item,
    required this.onComplete,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = item.status == 'completed';
    final isSkipped = item.status == 'skipped';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                DateFormat.jm().format(item.scheduledTime),
                style: const TextStyle(
                  color: AppTheme.primaryTeal,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.medicineName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          decoration: isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                  ),
                  if (item.strength != null && item.strength!.isNotEmpty)
                    Text(
                      item.strength!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            if (isDone)
              const Chip(
                avatar: Icon(Icons.check_circle,
                    color: AppTheme.successGreen, size: 18),
                label: Text('Completed'),
              )
            else if (isSkipped)
              const Chip(
                avatar: Icon(Icons.skip_next,
                    color: AppTheme.warningAmber, size: 18),
                label: Text('Skipped'),
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filled(
                    onPressed: onComplete,
                    tooltip: 'Mark completed',
                    icon: const Icon(Icons.check_rounded),
                  ),
                  const SizedBox(width: 4),
                  IconButton.outlined(
                    onPressed: onSkip,
                    tooltip: 'Skip reminder',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
