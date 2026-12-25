import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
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
    final now = DateTime.now();

    final pending = todayItems.where((i) => i.status == 'pending').toList();
    final completed = todayItems.where((i) => i.status == 'completed').toList();
    final missed = pending
        .where((i) => i.scheduledTime.isBefore(now.subtract(const Duration(minutes: 30))))
        .toList();
    final upcoming = pending
        .where((i) => !i.scheduledTime.isBefore(now.subtract(const Duration(minutes: 30))))
        .toList();
    final nextReminder = upcoming.isNotEmpty
        ? upcoming.first
        : (pending.isNotEmpty ? pending.first : null);

    final displayName = (profile?.displayName.isNotEmpty ?? false)
        ? profile!.displayName
        : (user?.displayName?.isNotEmpty ?? false)
            ? user!.displayName!
            : 'there';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_greeting()}, $displayName',
                          style: Theme.of(context).textTheme.headlineMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('EEEE, MMM d').format(now),
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.grey[600],
                                  ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => context.go('/settings'),
                    tooltip: 'Profile & Settings',
                    icon: const Icon(Icons.person_outline_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (nextReminder != null) ...[
                _NextReminderCard(
                  item: nextReminder,
                  onComplete: () =>
                      _markReminder(context, ref, nextReminder, 'completed'),
                  onSkip: () =>
                      _markReminder(context, ref, nextReminder, 'skipped'),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push('/medicines/add'),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Quick Add'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final verified =
                            await context.push<dynamic>('/medicines/scan');
                        if (verified != null && context.mounted) {
                          context.push('/medicines/add', extra: verified);
                        }
                      },
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Scan Strip'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.05,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _StatCard(
                    label: 'Upcoming',
                    value: '${upcoming.length}',
                    icon: Icons.schedule_rounded,
                    color: AppTheme.primaryTeal,
                  ),
                  _StatCard(
                    label: 'Completed',
                    value: '${completed.length}',
                    icon: Icons.check_circle_outline_rounded,
                    color: AppTheme.successGreen,
                  ),
                  _StatCard(
                    label: 'Missed',
                    value: '${missed.length}',
                    icon: Icons.warning_amber_rounded,
                    color: AppTheme.dangerRed,
                  ),
                  _StatCard(
                    label: 'History',
                    value: 'View Log',
                    icon: Icons.history_rounded,
                    color: AppTheme.secondaryBlue,
                    onTap: () => context.go('/history'),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Today's Schedule",
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton(
                    onPressed: () => context.go('/medicines'),
                    child: const Text('All Medicines'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              medsAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('Could not load medicines: $err'),
                  ),
                ),
                data: (meds) {
                  if (todayItems.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.medication_liquid_rounded,
                              size: 46,
                              color: AppTheme.primaryTeal,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              meds.isEmpty
                                  ? 'No medicines added yet'
                                  : 'No reminders scheduled today',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tap Quick Add or the center Scan button to add your first medicine.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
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
                          isMissed: item.status == 'pending' &&
                              item.scheduledTime.isBefore(
                                  now.subtract(const Duration(minutes: 30))),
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
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.health_and_safety_outlined,
                          size: 20, color: AppTheme.primaryTeal),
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
      padding: const EdgeInsets.all(18),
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
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              const Text(
                'NEXT REMINDER',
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
          const SizedBox(height: 10),
          Text(
            item.medicineName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (item.strength != null && item.strength!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              item.strength!,
              style: const TextStyle(color: Colors.white70, fontSize: 14.5),
            ),
          ],
          if (item.instructions != null && item.instructions!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.instructions!,
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onComplete,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.primaryTeal,
                    minimumSize: const Size(0, 46),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Take Now'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: onSkip,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                  minimumSize: const Size(82, 46),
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
  final VoidCallback? onTap;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReminderRowCard extends StatelessWidget {
  final TodayReminderItem item;
  final bool isMissed;
  final VoidCallback onComplete;
  final VoidCallback onSkip;

  const _ReminderRowCard({
    required this.item,
    required this.isMissed,
    required this.onComplete,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = item.status == 'completed';
    final isSkipped = item.status == 'skipped';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: (isMissed ? AppTheme.dangerRed : AppTheme.primaryTeal)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                DateFormat.jm().format(item.scheduledTime),
                style: TextStyle(
                  color: isMissed ? AppTheme.dangerRed : AppTheme.primaryTeal,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 12),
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
                  if (isMissed)
                    const Text(
                      'Missed',
                      style: TextStyle(
                        color: AppTheme.dangerRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            if (isDone)
              const Chip(
                avatar: Icon(Icons.check_circle,
                    color: AppTheme.successGreen, size: 18),
                label: Text('Done'),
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
