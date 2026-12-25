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
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(reminderLogsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicine History'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _filter == 'all',
                      onSelected: (_) => setState(() => _filter = 'all'),
                    ),
                    ChoiceChip(
                      label: const Text('Completed'),
                      selected: _filter == 'completed',
                      onSelected: (_) => setState(() => _filter = 'completed'),
                    ),
                    ChoiceChip(
                      label: const Text('Skipped'),
                      selected: _filter == 'skipped',
                      onSelected: (_) => setState(() => _filter = 'skipped'),
                    ),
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
                final filtered = _filter == 'all'
                    ? logs
                    : logs.where((l) => l.status == _filter).toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text('No reminder history recorded yet.'),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final log = filtered[index];
                    final isDone = log.status == 'completed';
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 880),
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              isDone
                                  ? Icons.check_circle_rounded
                                  : Icons.skip_next_rounded,
                              color: isDone
                                  ? AppTheme.successGreen
                                  : AppTheme.warningAmber,
                            ),
                            title: Text(
                              log.medicineName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              'Scheduled: ${DateFormat('MMM d, y • h:mm a').format(log.scheduledTime)}',
                            ),
                            trailing: Text(
                              log.status.toUpperCase(),
                              style: TextStyle(
                                color: isDone
                                    ? AppTheme.successGreen
                                    : AppTheme.warningAmber,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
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
