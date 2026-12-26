import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/notification_service.dart';
import '../../auth/domain/user_profile.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<void> _updateProfile(UserProfile updated) async {
    await ref.read(authRepositoryProvider).saveProfile(updated);
  }

  Future<void> _editName(UserProfile profile) async {
    final ctrl = TextEditingController(text: profile.displayName);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved != null && saved.isNotEmpty) {
      await _updateProfile(profile.copyWith(displayName: saved));
    }
  }

  Future<void> _pickLanguage(UserProfile profile) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Text(
                'Language',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final lang in AppConstants.supportedLanguages)
              ListTile(
                title: Text(lang),
                trailing: profile.language == lang
                    ? const Icon(Icons.check_rounded,
                        color: AppTheme.primaryTeal)
                    : null,
                onTap: () => Navigator.pop(ctx, lang),
              ),
          ],
        ),
      ),
    );
    if (selected != null && selected != profile.language) {
      await _updateProfile(profile.copyWith(language: selected));
    }
  }

  Future<void> _pickAppearance(UserProfile profile) async {
    const options = {
      'system': 'System',
      'light': 'Light',
      'dark': 'Dark',
    };
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text(
                  'Appearance',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
              ),
              for (final entry in options.entries)
                ListTile(
                  title: Text(entry.value),
                  trailing: profile.themeMode == entry.key
                      ? const Icon(Icons.check_rounded,
                          color: AppTheme.primaryTeal)
                      : null,
                  onTap: () => Navigator.pop(ctx, entry.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && selected != profile.themeMode) {
      await _updateProfile(profile.copyWith(themeMode: selected));
    }
  }

  void _showInfo(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You can sign back in anytime to access your synced medicine schedules.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await NotificationService.instance.cancelAll();
    await ref.read(authRepositoryProvider).signOut();
  }

  String _appearanceLabel(String mode) {
    switch (mode) {
      case 'light':
        return 'Light';
      case 'dark':
        return 'Dark';
      default:
        return 'System';
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).value;
    final user = ref.watch(authStateProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groupBg = isDark ? AppTheme.darkSurface : Colors.white;
    final dividerColor =
        isDark ? AppTheme.darkBorder : const Color(0xFFEAF0F4);
    final bgColor = isDark ? AppTheme.darkBackground : const Color(0xFFF6F9FB);

    final displayName = (profile?.displayName.isNotEmpty ?? false)
        ? profile!.displayName
        : 'MediCare User';
    final email = user?.email ?? profile?.email ?? '';

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: profile == null
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Minimalist Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Profile',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                            ),
                            IconButton(
                              tooltip: 'Settings',
                              onPressed: () => context.push('/settings'),
                              icon: Icon(
                                Icons.settings_outlined,
                                color: isDark
                                    ? Colors.white70
                                    : AppTheme.textNavy,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 2. Compact User Profile Section
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor:
                                  AppTheme.primaryTeal.withValues(alpha: 0.12),
                              backgroundImage:
                                  (user?.photoURL?.isNotEmpty ?? false)
                                      ? NetworkImage(user!.photoURL!)
                                      : null,
                              child: (user?.photoURL?.isEmpty ?? true)
                                  ? Text(
                                      displayName.characters.first
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        color: AppTheme.primaryTeal,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (email.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      email,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () => _editName(profile),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.primaryTeal,
                                backgroundColor: AppTheme.primaryTeal
                                    .withValues(alpha: 0.08),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              child: const Text(
                                'Edit Profile',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),

                        // 3. Preferences (Single clean grouped section)
                        _SectionLabel('PREFERENCES'),
                        const SizedBox(height: 8),
                        _GroupedContainer(
                          color: groupBg,
                          children: [
                            _CompactRow(
                              icon: Icons.language_rounded,
                              title: 'Language',
                              value: AppConstants.supportedLanguages
                                      .contains(profile.language)
                                  ? profile.language
                                  : 'English',
                              onTap: () => _pickLanguage(profile),
                            ),
                            _Hairline(color: dividerColor),
                            _CompactRow(
                              icon: Icons.brightness_6_outlined,
                              title: 'Appearance',
                              value: _appearanceLabel(profile.themeMode),
                              onTap: () => _pickAppearance(profile),
                            ),
                            _Hairline(color: dividerColor),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 4),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.notifications_none_rounded,
                                    size: 21,
                                    color: AppTheme.primaryTeal,
                                  ),
                                  const SizedBox(width: 14),
                                  const Expanded(
                                    child: Text(
                                      'Notifications',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: profile.notificationsEnabled,
                                    activeTrackColor: AppTheme.primaryTeal,
                                    onChanged: (v) async {
                                      if (v && !kIsWeb) {
                                        await NotificationService.instance
                                            .requestPermission();
                                      } else if (!v) {
                                        await NotificationService.instance
                                            .cancelAll();
                                      }
                                      await _updateProfile(
                                        profile.copyWith(
                                            notificationsEnabled: v),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // 4. Family (Single minimal row)
                        _GroupedContainer(
                          color: groupBg,
                          children: [
                            _CompactRow(
                              icon: Icons.group_outlined,
                              iconColor: AppTheme.secondaryEmerald,
                              title: 'Family & Caregivers',
                              onTap: () => context.push('/family'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // 5. Support & Legal (Compact grouped section)
                        _SectionLabel('SUPPORT & LEGAL'),
                        const SizedBox(height: 8),
                        _GroupedContainer(
                          color: groupBg,
                          children: [
                            _CompactRow(
                              icon: Icons.help_outline_rounded,
                              title: 'Help & Support',
                              onTap: () => _showInfo(
                                'Help & Support',
                                'Need help with MediCare?\n\n'
                                    '• Reminders: Ensure notifications are enabled in Android Settings.\n'
                                    '• Scanning: Place the medicine strip in good lighting and verify every extracted field.\n'
                                    '• Website: https://medicare-app.cloud.run/contact.html',
                              ),
                            ),
                            _Hairline(color: dividerColor),
                            _CompactRow(
                              icon: Icons.privacy_tip_outlined,
                              title: 'Privacy Policy',
                              onTap: () => _showInfo(
                                'Privacy Policy',
                                AppConstants.privacyPolicyText,
                              ),
                            ),
                            _Hairline(color: dividerColor),
                            _CompactRow(
                              icon: Icons.description_outlined,
                              title: 'Terms & Conditions',
                              onTap: () => _showInfo(
                                'Terms & Conditions',
                                AppConstants.termsAndConditionsText,
                              ),
                            ),
                            _Hairline(color: dividerColor),
                            _CompactRow(
                              icon: Icons.health_and_safety_outlined,
                              title: 'Medical Disclaimer',
                              onTap: () => _showInfo(
                                'Medical Disclaimer',
                                AppConstants.medicalDisclaimer,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // 6. Simple Logout near the bottom
                        Center(
                          child: TextButton.icon(
                            onPressed: _confirmLogout,
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.dangerRed,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 19),
                            label: const Text(
                              'Logout',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
              letterSpacing: 0.7,
            ),
      ),
    );
  }
}

class _GroupedContainer extends StatelessWidget {
  final Color color;
  final List<Widget> children;

  const _GroupedContainer({
    required this.color,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  final Color color;
  const _Hairline({required this.color});

  @override
  Widget build(BuildContext context) {
    return Divider(height: 1, thickness: 1, indent: 51, color: color);
  }
}

class _CompactRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? value;
  final VoidCallback onTap;

  const _CompactRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.iconColor,
    this.value,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              size: 21,
              color: iconColor ?? AppTheme.primaryTeal,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (value != null) ...[
              Text(
                value!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                    ),
              ),
              const SizedBox(width: 4),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
