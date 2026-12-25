import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../constants/app_constants.dart';
import '../utils/web_opener.dart';

class ResponsiveShell extends ConsumerWidget {
  final Widget child;
  final String currentLocation;

  const ResponsiveShell({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  int get _selectedIndex {
    if (currentLocation.startsWith('/medicines')) return 1;
    if (currentLocation.startsWith('/history')) return 2;
    if (currentLocation.startsWith('/family')) return 3;
    if (currentLocation.startsWith('/settings')) return 4;
    return 0;
  }

  void _onNavigate(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/dashboard');
        break;
      case 1:
        context.go('/medicines');
        break;
      case 2:
        context.go('/history');
        break;
      case 3:
        context.go('/family');
        break;
      case 4:
        context.go('/settings');
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 960;
    final showRightPanel = width >= 1220;
    final isTablet = width >= 600 && width < 960;

    if (!isDesktop && !isTablet) {
      return Scaffold(
        body: SafeArea(child: child),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (i) => _onNavigate(context, i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.medication_outlined),
              selectedIcon: Icon(Icons.medication_rounded),
              label: 'Medicines',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history_rounded),
              label: 'History',
            ),
            NavigationDestination(
              icon: Icon(Icons.family_restroom_outlined),
              selectedIcon: Icon(Icons.family_restroom_rounded),
              label: 'Family',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings',
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          if (isDesktop)
            _DesktopSidebar(
              selectedIndex: _selectedIndex,
              onSelect: (i) => _onNavigate(context, i),
              onQuickAdd: () => context.push('/medicines/add'),
            )
          else
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => _onNavigate(context, i),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: FloatingActionButton.small(
                  onPressed: () => context.push('/medicines/add'),
                  tooltip: 'Add Medicine',
                  child: const Icon(Icons.add),
                ),
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.medication_outlined),
                  selectedIcon: Icon(Icons.medication_rounded),
                  label: Text('Medicines'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history_rounded),
                  label: Text('History'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.family_restroom_outlined),
                  selectedIcon: Icon(Icons.family_restroom_rounded),
                  label: Text('Family'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: Text('Settings'),
                ),
              ],
            ),
          const VerticalDivider(width: 1),
          Expanded(child: SafeArea(child: child)),
          if (showRightPanel) ...[
            const VerticalDivider(width: 1),
            const SizedBox(
              width: 320,
              child: _UpcomingRemindersPanel(),
            ),
          ],
        ],
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onQuickAdd;

  const _DesktopSidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onQuickAdd,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.dashboard_rounded, 'Dashboard'),
      (Icons.medication_rounded, 'Medicines'),
      (Icons.history_rounded, 'History'),
      (Icons.family_restroom_rounded, 'Family Care'),
      (Icons.settings_rounded, 'Settings'),
    ];

    return Container(
      width: 248,
      color: Theme.of(context).cardTheme.color,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.primaryTeal.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.medical_services_rounded,
                  color: AppTheme.primaryTeal,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppConstants.appName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'Smart Reminder',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onQuickAdd,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Medicine'),
          ),
          const SizedBox(height: 24),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                selected: selectedIndex == i,
                selectedTileColor: AppTheme.primaryTeal.withValues(alpha: 0.12),
                selectedColor: AppTheme.primaryTeal,
                leading: Icon(items[i].$1),
                title: Text(
                  items[i].$2,
                  style: TextStyle(
                    fontWeight:
                        selectedIndex == i ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                onTap: () => onSelect(i),
              ),
            ),
          const Spacer(),
          if (kIsWeb) ...[
            OutlinedButton.icon(
              onPressed: () => openUrlInNewTab('/download.html'),
              icon: const Icon(Icons.android_rounded, size: 18),
              label: const Text('Download Android'),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            AppConstants.tagline,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey,
                ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingRemindersPanel extends ConsumerWidget {
  const _UpcomingRemindersPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayItems = ref.watch(todayRemindersProvider);
    final pending = todayItems.where((e) => e.status == 'pending').toList();

    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active_outlined,
                  color: AppTheme.primaryTeal),
              const SizedBox(width: 8),
              Text(
                'Upcoming Today',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (pending.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  'All caught up for today.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey,
                      ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: pending.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = pending[index];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryTeal.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              DateFormat.jm().format(item.scheduledTime),
                              style: const TextStyle(
                                color: AppTheme.primaryTeal,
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
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (item.strength != null &&
                                    item.strength!.isNotEmpty)
                                  Text(
                                    item.strength!,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
