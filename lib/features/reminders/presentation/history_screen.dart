import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _filter = 'all'; // all | taken | missed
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                            label: 'Missed',
                            selected: _filter == 'missed',
                            selectedColor: AppTheme.dangerRed,
                            onTap: () => setState(() => _filter = 'missed'),
                          ),
                        ),
                      ],
                    ),
                    if (_selectedDate != null) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: InputChip(
                          avatar: const Icon(Icons.event_rounded, size: 16),
                          label: Text(
                            DateFormat('EEE, MMM d, y').format(_selectedDate!),
                          ),
                          onDeleted: () => setState(() => _selectedDate = null),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: logsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) =>
                  Center(child: Text('Error loading history: $err')),
              data: (logs) {
                final filtered = logs.where((l) {
                  if (_filter == 'taken' && l.status != 'completed') {
                    return false;
                  }
                  if (_filter == 'missed' && l.status == 'completed') {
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

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.history_rounded,
                            size: 52,
                            color: AppTheme.textSlate.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _selectedDate != null
                                ? 'No records for ${DateFormat.MMMd().format(_selectedDate!)}.'
                                : 'No reminder history recorded yet.',
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final log = filtered[index];
                    final isDone = log.status == 'completed';
                    final statusColor =
                        isDone ? AppTheme.successGreen : AppTheme.dangerRed;
                    final statusLabel = isDone ? 'Taken' : 'Missed';

                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    Icons.medication_rounded,
                                    color: statusColor,
                                    size: 24,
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
                                        DateFormat('MMM d, y • h:mm a')
                                            .format(log.scheduledTime),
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
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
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
                );
              },
            ),
          ),
        ],
      ),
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
