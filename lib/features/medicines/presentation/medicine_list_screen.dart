import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/medicine.dart';

class MedicineListScreen extends ConsumerWidget {
  const MedicineListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medsAsync = ref.watch(medicinesProvider);
    final user = ref.watch(authStateProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Medicines'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => context.push('/medicines/add'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      body: medsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading medicines: $err')),
        data: (medicines) {
          if (medicines.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.medication_outlined,
                        size: 56, color: AppTheme.primaryTeal),
                    const SizedBox(height: 12),
                    Text(
                      'No medicines yet',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Tap Add to set up your first medicine schedule.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: medicines.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final med = medicines[index];
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: _MedicineCard(
                    medicine: med,
                    onEdit: () => context.push('/medicines/edit', extra: med),
                    onTogglePause: () async {
                      if (user == null) return;
                      final next = med.status == 'paused' ? 'active' : 'paused';
                      await ref
                          .read(medicineRepositoryProvider)
                          .updateStatus(user.uid, med.id, next);
                    },
                    onDelete: () async {
                      if (user == null) return;
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete Medicine?'),
                          content: Text(
                            'Are you sure you want to delete "${med.name}"? Scheduled reminders for it will stop.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.dangerRed,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await ref
                            .read(medicineRepositoryProvider)
                            .deleteMedicine(user.uid, med.id);
                      }
                    },
                    onViewHistory: () => context.go('/history'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback onEdit;
  final VoidCallback onTogglePause;
  final VoidCallback onDelete;
  final VoidCallback onViewHistory;

  const _MedicineCard({
    required this.medicine,
    required this.onEdit,
    required this.onTogglePause,
    required this.onDelete,
    required this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final isPaused = medicine.status == 'paused';
    final isCompleted = medicine.status == 'completed';
    final statusColor = isCompleted
        ? AppTheme.secondaryBlue
        : isPaused
            ? AppTheme.warningAmber
            : AppTheme.successGreen;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (medicine.strength != null &&
                          medicine.strength!.isNotEmpty)
                        Text(
                          medicine.strength!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
                Chip(
                  label: Text(
                    medicine.status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  side: BorderSide(color: statusColor.withValues(alpha: 0.4)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.alarm_rounded,
                    size: 18, color: AppTheme.primaryTeal),
                const SizedBox(width: 6),
                Expanded(child: Text(medicine.scheduleSummary)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined,
                    size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  medicine.isOngoing || medicine.endDate == null
                      ? 'Started ${DateFormat.yMMMd().format(medicine.startDate)} • Ongoing'
                      : '${DateFormat.yMMMd().format(medicine.startDate)} – ${DateFormat.yMMMd().format(medicine.endDate!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: onTogglePause,
                  icon: Icon(
                    isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    size: 18,
                  ),
                  label: Text(isPaused ? 'Resume' : 'Pause'),
                ),
                OutlinedButton.icon(
                  onPressed: onViewHistory,
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('History'),
                ),
                TextButton.icon(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.dangerRed,
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
