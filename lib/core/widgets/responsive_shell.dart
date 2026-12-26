import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';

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
    if (currentLocation.startsWith('/history')) return 3;
    if (currentLocation.startsWith('/profile') ||
        currentLocation.startsWith('/settings') ||
        currentLocation.startsWith('/account-management') ||
        currentLocation.startsWith('/notification-settings') ||
        currentLocation.startsWith('/family')) {
      return 4;
    }
    return 0;
  }

  Future<void> _openScanner(BuildContext context) async {
    final verified = await context.push<dynamic>('/medicines/scan');
    if (verified != null && context.mounted) {
      context.push('/medicines/add', extra: verified);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? AppTheme.darkSurface : Colors.white;

    return Scaffold(
      body: SafeArea(child: child),
      floatingActionButton: GestureDetector(
        onTap: () => _openScanner(context),
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppTheme.brandGradient,
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryTeal.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
            border: Border.all(
              color: barBg,
              width: 3.5,
            ),
          ),
          child: const Icon(
            Icons.document_scanner_rounded,
            color: Colors.white,
            size: 28,
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: barBg,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        notchMargin: 8,
        shape: const CircularNotchedRectangle(),
        padding: EdgeInsets.zero,
        height: 68,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Home',
              selected: _selectedIndex == 0,
              onTap: () => context.go('/dashboard'),
            ),
            _NavItem(
              icon: Icons.medication_outlined,
              activeIcon: Icons.medication_rounded,
              label: 'My Meds',
              selected: _selectedIndex == 1,
              onTap: () => context.go('/medicines'),
            ),
            const SizedBox(width: 64), // Space for center gradient Scan button
            _NavItem(
              icon: Icons.history_outlined,
              activeIcon: Icons.history_rounded,
              label: 'History',
              selected: _selectedIndex == 3,
              onTap: () => context.go('/history'),
            ),
            _NavItem(
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: 'Profile',
              selected: _selectedIndex == 4,
              onTap: () => context.go('/profile'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppTheme.primaryTeal
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.1 : 1.0,
                duration: const Duration(milliseconds: 160),
                child: Icon(selected ? activeIcon : icon, color: color, size: 24),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
