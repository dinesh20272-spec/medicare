import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/medicare_ui.dart';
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
        .where((i) =>
            i.scheduledTime.isBefore(now.subtract(const Duration(minutes: 30))))
        .toList();
    final upcoming = pending
        .where((i) =>
            !i.scheduledTime.isBefore(now.subtract(const Duration(minutes: 30))))
        .toList();
    final nextReminder = upcoming.isNotEmpty
        ? upcoming.first
        : (pending.isNotEmpty ? pending.first : null);

    final activeMedsCount = (medsAsync.value ?? const [])
        .where((m) => m.status == 'active')
        .length;
    final totalToday = todayItems.length;
    final progress = totalToday > 0 ? completed.length / totalToday : 0.0;

    final morning =
        todayItems.where((i) => i.scheduledTime.hour < 12).toList();
    final afternoon = todayItems
        .where((i) => i.scheduledTime.hour >= 12 && i.scheduledTime.hour < 17)
        .toList();
    final night =
        todayItems.where((i) => i.scheduledTime.hour >= 17).toList();

    final displayName = (profile?.displayName.isNotEmpty ?? false)
        ? profile!.displayName
        : (user?.displayName?.isNotEmpty ?? false)
            ? user!.displayName!
            : 'there';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar: Logo + Notifications
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: AppTheme.brandGradient,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.medical_services_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AppConstants.appName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const Spacer(),
                  IconButton.filledTonal(
                    onPressed: () => context.go('/history'),
                    tooltip: 'Reminder Activity',
                    icon: const Icon(Icons.notifications_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Greeting + Today's Progress Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppTheme.headerGradient,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: AppTheme.softShadow,
                ),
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
                                _greeting(),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                displayName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('EEEE, MMMM d').format(now),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$activeMedsCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Active Meds',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (totalToday > 0) ...[
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Today's Progress",
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${completed.length} of $totalToday taken',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.24),
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Next Medicine Card
              if (nextReminder != null) ...[
                _NextReminderCard(
                  item: nextReminder,
                  onViewDetails: () =>
                      _showReminderDetails(context, ref, nextReminder),
                  onComplete: () =>
                      _markReminder(context, ref, nextReminder, 'completed'),
                  onSkip: () =>
                      _markReminder(context, ref, nextReminder, 'skipped'),
                ),
                const SizedBox(height: 14),
              ],

              // Statistics row: Taken / Upcoming / Missed
              Row(
                children: [
                  Expanded(
                    child: _StatPill(
                      label: 'Taken',
                      value: '${completed.length}',
                      icon: Icons.check_circle_rounded,
                      color: AppTheme.successGreen,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatPill(
                      label: 'Upcoming',
                      value: '${upcoming.length}',
                      icon: Icons.schedule_rounded,
                      color: AppTheme.primaryTeal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatPill(
                      label: 'Missed',
                      value: '${missed.length}',
                      icon: Icons.warning_amber_rounded,
                      color: AppTheme.dangerRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Quick actions
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push('/medicines/add'),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add Medicine'),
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
                    child: const Text('All Meds'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              medsAsync.when(
                loading: () =>
                    const MediCareSkeletonList(count: 3, itemHeight: 72),
                error: (err, _) => MediCareErrorState(
                  message: 'Could not load medicines: $err',
                ),
                data: (meds) {
                  if (todayItems.isEmpty) {
                    return Card(
                      child: MediCareEmptyState(
                        icon: Icons.medication_liquid_rounded,
                        title: meds.isEmpty
                            ? 'No medicines added yet'
                            : 'No reminders scheduled today',
                        subtitle:
                            'Tap Add Medicine or the center Scan button to set up your first reminder.',
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (morning.isNotEmpty)
                        _ScheduleGroup(
                          title: 'Morning',
                          icon: Icons.wb_sunny_outlined,
                          items: morning,
                          now: now,
                          onComplete: (item) =>
                              _markReminder(context, ref, item, 'completed'),
                          onSkip: (item) =>
                              _markReminder(context, ref, item, 'skipped'),
                        ),
                      if (afternoon.isNotEmpty)
                        _ScheduleGroup(
                          title: 'Afternoon',
                          icon: Icons.light_mode_outlined,
                          items: afternoon,
                          now: now,
                          onComplete: (item) =>
                              _markReminder(context, ref, item, 'completed'),
                          onSkip: (item) =>
                              _markReminder(context, ref, item, 'skipped'),
                        ),
                      if (night.isNotEmpty)
                        _ScheduleGroup(
                          title: 'Night',
                          icon: Icons.nights_stay_outlined,
                          items: night,
                          now: now,
                          onComplete: (item) =>
                              _markReminder(context, ref, item, 'completed'),
                          onSkip: (item) =>
                              _markReminder(context, ref, item, 'skipped'),
                        ),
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

  void _showReminderDetails(
    BuildContext context,
    WidgetRef ref,
    TodayReminderItem item,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.medication_rounded,
                      color: AppTheme.primaryTeal, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.medicineName,
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      Text(
                        'Scheduled at ${DateFormat.jm().format(item.scheduledTime)}',
                        style: Theme.of(ctx).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (item.strength != null && item.strength!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Strength: ${item.strength}'),
              ),
            if (item.instructions != null && item.instructions!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Instructions: ${item.instructions}'),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _markReminder(context, ref, item, 'completed');
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Mark Taken'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _markReminder(context, ref, item, 'skipped');
                  },
                  child: const Text('Skip'),
                ),
              ],
            ),
          ],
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
        showMediCareSuccessSnackBar(
          context,
          status == 'completed'
              ? 'Marked ${item.medicineName} as taken.'
              : 'Skipped ${item.medicineName}.',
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
  final VoidCallback onViewDetails;
  final VoidCallback onComplete;
  final VoidCallback onSkip;

  const _NextReminderCard({
    required this.item,
    required this.onViewDetails,
    required this.onComplete,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.notifications_active_rounded,
                          color: AppTheme.primaryTeal, size: 15),
                      SizedBox(width: 5),
                      Text(
                        'NEXT MEDICINE',
                        style: TextStyle(
                          color: AppTheme.primaryTeal,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  DateFormat.jm().format(item.scheduledTime),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppTheme.primaryTeal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark ? AppTheme.darkBackground : AppTheme.softWhite,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.medication_rounded,
                    color: AppTheme.primaryTeal,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.medicineName,
                        style: Theme.of(context).textTheme.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (item.strength != null && item.strength!.isNotEmpty)
                        Text(
                          item.strength!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onComplete,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Take Now'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onViewDetails,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                  ),
                  child: const Text('View Details'),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: onSkip,
                  tooltip: 'Skip',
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

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatPill({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleGroup extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<TodayReminderItem> items;
  final DateTime now;
  final ValueChanged<TodayReminderItem> onComplete;
  final ValueChanged<TodayReminderItem> onSkip;

  const _ScheduleGroup({
    required this.title,
    required this.icon,
    required this.items,
    required this.now,
    required this.onComplete,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.primaryTeal),
              const SizedBox(width: 6),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(width: 6),
              Text(
                '(${items.length})',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in items) ...[
            _ReminderRowCard(
              item: item,
              isMissed: item.status == 'pending' &&
                  item.scheduledTime
                      .isBefore(now.subtract(const Duration(minutes: 30))),
              onComplete: () => onComplete(item),
              onSkip: () => onSkip(item),
            ),
            const SizedBox(height: 8),
          ],
        ],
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
        padding: const EdgeInsets.all(12),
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
                  fontSize: 12.5,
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
                    color: AppTheme.successGreen, size: 17),
                label: Text('Taken'),
              )
            else if (isSkipped)
              const Chip(
                avatar: Icon(Icons.skip_next,
                    color: AppTheme.warningAmber, size: 17),
                label: Text('Skipped'),
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filled(
                    onPressed: onComplete,
                    tooltip: 'Mark taken',
                    icon: const Icon(Icons.check_rounded, size: 20),
                  ),
                  const SizedBox(width: 4),
                  IconButton.outlined(
                    onPressed: onSkip,
                    tooltip: 'Skip reminder',
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
