import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/medicare_ui.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _filter = 'all'; // all | taken | skipped
  String _period = 'weekly'; // weekly | monthly
  DateTime? _selectedDate;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(reminderLogsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicine History'),
        actions: [
          if (_selectedDate != null)
            IconButton(
              tooltip: 'Clear Date Filter',
              icon: const Icon(Icons.filter_alt_off_outlined),
              onPressed: () => setState(() => _selectedDate = null),
            ),
          IconButton(
            tooltip: 'Filter by Date',
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: _pickDate,
          ),
        ],
      ),
      body: logsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: MediCareSkeletonList(count: 5, itemHeight: 74),
        ),
        error: (err, _) =>
            MediCareErrorState(message: 'Error loading history: $err'),
        data: (logs) {
          final now = DateTime.now();
          final cutoff = _period == 'weekly'
              ? now.subtract(const Duration(days: 7))
              : now.subtract(const Duration(days: 30));
          final periodLogs = logs
              .where((l) => !l.scheduledTime.isBefore(cutoff))
              .toList();
          final periodTaken =
              periodLogs.where((l) => l.status == 'completed').length;
          final periodSkipped =
              periodLogs.where((l) => l.status != 'completed').length;
          final adherencePct = periodLogs.isEmpty
              ? null
              : ((periodTaken / periodLogs.length) * 100).round();

          final filtered = logs.where((l) {
            if (_filter == 'taken' && l.status != 'completed') {
              return false;
            }
            if (_filter == 'skipped' && l.status == 'completed') {
              return false;
            }
            if (_selectedDate != null) {
              final d = l.scheduledTime;
              if (d.year != _selectedDate!.year ||
                  d.month != _selectedDate!.month ||
                  d.day != _selectedDate!.day) {
                return false;
              }
            }
            return true;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Weekly / Monthly real summary
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _period == 'weekly'
                                          ? 'Last 7 Days Summary'
                                          : 'Last 30 Days Summary',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    SegmentedButton<String>(
                                      showSelectedIcon: false,
                                      segments: const [
                                        ButtonSegment(
                                          value: 'weekly',
                                          label: Text('7D'),
                                        ),
                                        ButtonSegment(
                                          value: 'monthly',
                                          label: Text('30D'),
                                        ),
                                      ],
                                      selected: {_period},
                                      onSelectionChanged: (s) =>
                                          setState(() => _period = s.first),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _SummaryMetric(
                                        label: 'Taken',
                                        value: '$periodTaken',
                                        color: AppTheme.successGreen,
                                      ),
                                    ),
                                    Expanded(
                                      child: _SummaryMetric(
                                        label: 'Skipped',
                                        value: '$periodSkipped',
                                        color: AppTheme.warningAmber,
                                      ),
                                    ),
                                    Expanded(
                                      child: _SummaryMetric(
                                        label: 'Adherence',
                                        value: adherencePct == null
                                            ? '--'
                                            : '$adherencePct%',
                                        color: AppTheme.primaryTeal,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _FilterChipButton(
                                label: 'All',
                                selected: _filter == 'all',
                                onTap: () => setState(() => _filter = 'all'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _FilterChipButton(
                                label: 'Taken',
                                selected: _filter == 'taken',
                                selectedColor: AppTheme.successGreen,
                                onTap: () => setState(() => _filter = 'taken'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _FilterChipButton(
                                label: 'Skipped',
                                selected: _filter == 'skipped',
                                selectedColor: AppTheme.warningAmber,
                                onTap: () =>
                                    setState(() => _filter = 'skipped'),
                              ),
                            ),
                          ],
                        ),
                        if (_selectedDate != null) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: InputChip(
                              avatar:
                                  const Icon(Icons.event_rounded, size: 16),
                              label: Text(
                                DateFormat('EEE, MMM d, y')
                                    .format(_selectedDate!),
                              ),
                              onDeleted: () =>
                                  setState(() => _selectedDate = null),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? MediCareEmptyState(
                        icon: Icons.history_rounded,
                        title: _selectedDate != null
                            ? 'No records for ${DateFormat.MMMd().format(_selectedDate!)}'
                            : 'No reminder history yet',
                        subtitle:
                            'Logged reminders appear here as you mark them taken or skipped.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final log = filtered[index];
                          final isDone = log.isTaken;
                          final isMissed = log.status == 'missed';
                          final statusColor = isDone
                              ? AppTheme.successGreen
                              : (isMissed
                                  ? AppTheme.dangerRed
                                  : AppTheme.warningAmber);
                          final statusLabel = isDone
                              ? 'Taken'
                              : (isMissed ? 'Missed' : 'Skipped');

                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 640),
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                              alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(13),
                                        ),
                                        child: Icon(
                                          Icons.medication_rounded,
                                          color: statusColor,
                                          size: 23,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              log.medicineName,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${log.resolvedSlotLabel} • ${DateFormat('MMM d, y • h:mm a').format(log.scheduledTime)}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                              alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          statusLabel,
                                          style: TextStyle(
                                            color: statusColor,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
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
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? selectedColor;
  final VoidCallback onTap;

  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = selectedColor ?? AppTheme.primaryTeal;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? activeColor
          : (isDark ? AppTheme.darkSurface : AppTheme.cardWhite),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? activeColor
                  : (isDark ? AppTheme.darkBorder : AppTheme.borderLight),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : null,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              fontSize: 13.5,
            ),
          ),
        ),
      ),
    );
  }
}
