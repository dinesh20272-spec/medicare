import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/medicare_ui.dart';
import '../domain/medicine.dart';

class MedicineListScreen extends ConsumerStatefulWidget {
  const MedicineListScreen({super.key});

  @override
  ConsumerState<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends ConsumerState<MedicineListScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'all'; // all | active | paused | archived

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showMedicineDetails(BuildContext context, Medicine med) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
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
                        color: AppTheme.primaryTeal, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(med.name, style: Theme.of(ctx).textTheme.titleLarge),
                        if (med.strength != null && med.strength!.isNotEmpty)
                          Text(med.strength!,
                              style: Theme.of(ctx).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Schedule: ${med.scheduleSummary}'),
              const SizedBox(height: 6),
              Text(
                med.isOngoing || med.endDate == null
                    ? 'Duration: Started ${DateFormat.yMMMd().format(med.startDate)} • Ongoing'
                    : 'Duration: ${DateFormat.yMMMd().format(med.startDate)} – ${DateFormat.yMMMd().format(med.endDate!)}',
              ),
              if (med.prescribedInstructions != null &&
                  med.prescribedInstructions!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('Instructions: ${med.prescribedInstructions}'),
              ],
              if (med.notes != null && med.notes!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('Notes: ${med.notes}'),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.push('/medicines/edit', extra: med);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.go('/history');
                    },
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: const Text('History'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      body: medsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: MediCareSkeletonList(count: 4, itemHeight: 110),
        ),
        error: (err, _) =>
            MediCareErrorState(message: 'Error loading medicines: $err'),
        data: (medicines) {
          if (medicines.isEmpty) {
            return MediCareEmptyState(
              icon: Icons.medication_outlined,
              title: 'No medicines yet',
              subtitle: 'Tap Add to set up your first medicine schedule.',
              action: FilledButton.icon(
                onPressed: () => context.push('/medicines/add'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Medicine'),
              ),
            );
          }

          final activeCount =
              medicines.where((m) => m.status == 'active').length;
          final pausedCount =
              medicines.where((m) => m.status == 'paused').length;
          final archivedCount =
              medicines.where((m) => m.status == 'completed').length;

          final filtered = medicines.where((m) {
            if (_statusFilter == 'active' && m.status != 'active') return false;
            if (_statusFilter == 'paused' && m.status != 'paused') return false;
            if (_statusFilter == 'archived' && m.status != 'completed') {
              return false;
            }
            if (_query.isNotEmpty) {
              final q = _query.toLowerCase();
              final matchName = m.name.toLowerCase().contains(q);
              final matchStrength =
                  (m.strength ?? '').toLowerCase().contains(q);
              if (!matchName && !matchStrength) return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      children: [
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (v) =>
                              setState(() => _query = v.trim()),
                          decoration: InputDecoration(
                            hintText: 'Search medicines...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _query = '');
                                    },
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ChoiceChip(
                                label: Text('All (${medicines.length})'),
                                selected: _statusFilter == 'all',
                                onSelected: (_) =>
                                    setState(() => _statusFilter = 'all'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: Text('Active ($activeCount)'),
                                selected: _statusFilter == 'active',
                                onSelected: (_) =>
                                    setState(() => _statusFilter = 'active'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: Text('Paused ($pausedCount)'),
                                selected: _statusFilter == 'paused',
                                onSelected: (_) =>
                                    setState(() => _statusFilter = 'paused'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: Text('Archived ($archivedCount)'),
                                selected: _statusFilter == 'archived',
                                onSelected: (_) =>
                                    setState(() => _statusFilter = 'archived'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const MediCareEmptyState(
                        icon: Icons.filter_list_off_rounded,
                        title: 'No matching medicines',
                        subtitle:
                            'Try clearing your search or switching status filters.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final med = filtered[index];
                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 680),
                              child: _MedicineCard(
                                medicine: med,
                                onTap: () =>
                                    _showMedicineDetails(context, med),
                                onEdit: () => context.push('/medicines/edit',
                                    extra: med),
                                onTogglePause: () async {
                                  if (user == null) return;
                                  final next = med.status == 'paused'
                                      ? 'active'
                                      : 'paused';
                                  await ref
                                      .read(medicineRepositoryProvider)
                                      .updateStatus(user.uid, med.id, next);
                                  final updated = medicines
                                      .map((m) => m.id == med.id
                                          ? m.copyWith(status: next)
                                          : m)
                                      .toList();
                                  await NotificationService.instance
                                      .syncForProfile(
                                    medicines: updated,
                                    logs: ref.read(reminderLogsProvider).value ??
                                        const [],
                                    profile: ref.read(userProfileProvider).value,
                                  );
                                },
                                onDelete: () async {
                                  if (user == null) return;
                                  final confirm =
                                      await showMediCareConfirmDialog(
                                    context: context,
                                    title: 'Delete Medicine?',
                                    message:
                                        'Are you sure you want to delete "${med.name}"? Scheduled reminders for it will stop.',
                                    confirmLabel: 'Delete',
                                    destructive: true,
                                  );
                                  if (confirm) {
                                    await ref
                                        .read(medicineRepositoryProvider)
                                        .deleteMedicine(user.uid, med.id);
                                    final remaining = medicines
                                        .where((m) => m.id != med.id)
                                        .toList();
                                    await NotificationService.instance
                                        .syncForProfile(
                                      medicines: remaining,
                                      logs:
                                          ref.read(reminderLogsProvider).value ??
                                              const [],
                                      profile:
                                          ref.read(userProfileProvider).value,
                                    );
                                  }
                                },
                                onViewHistory: () => context.go('/history'),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onTogglePause;
  final VoidCallback onDelete;
  final VoidCallback onViewHistory;

  const _MedicineCard({
    required this.medicine,
    required this.onTap,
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                      (isCompleted ? 'ARCHIVED' : medicine.status)
                          .toUpperCase(),
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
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
                      size: 17, color: AppTheme.textSlate),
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
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onTogglePause,
                    icon: Icon(
                      isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                      size: 17,
                    ),
                    label: Text(isPaused ? 'Resume' : 'Pause'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onViewHistory,
                    icon: const Icon(Icons.history_rounded, size: 17),
                    label: const Text('History'),
                  ),
                  TextButton.icon(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.dangerRed,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 17),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
