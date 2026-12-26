import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/notification_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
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

  Future<void> _shareApp() async {
    const shareText =
        'MediCare – Smart Medicine Reminder: https://medicare-app.cloud.run/download.html';
    await Clipboard.setData(const ClipboardData(text: shareText));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Download link copied to clipboard!'),
        ),
      );
    }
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groupBg = isDark ? AppTheme.darkSurface : Colors.white;
    final dividerColor =
        isDark ? AppTheme.darkBorder : const Color(0xFFEAF0F4);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: groupBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.notifications_active_outlined,
                            color: AppTheme.primaryTeal,
                          ),
                          title: const Text('Notifications & Alarms'),
                          subtitle: const Text(
                            'Mandatory reminders, alarm sound & snooze',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push('/notification-settings'),
                        ),
                        Divider(height: 1, indent: 56, color: dividerColor),
                        ListTile(
                          leading: const Icon(Icons.manage_accounts_outlined,
                              color: AppTheme.primaryTeal),
                          title: const Text('Account Management'),
                          subtitle: const Text(
                            'Connected accounts, accessibility & delete account',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push('/account-management'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: groupBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.privacy_tip_outlined,
                              color: AppTheme.primaryTeal),
                          title: const Text('Privacy Policy'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _showInfo(
                            'Privacy Policy',
                            AppConstants.privacyPolicyText,
                          ),
                        ),
                        Divider(height: 1, indent: 56, color: dividerColor),
                        ListTile(
                          leading: const Icon(Icons.gavel_outlined,
                              color: AppTheme.primaryTeal),
                          title: const Text('Terms & Conditions'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _showInfo(
                            'Terms & Conditions',
                            AppConstants.termsAndConditionsText,
                          ),
                        ),
                        Divider(height: 1, indent: 56, color: dividerColor),
                        ListTile(
                          leading: const Icon(Icons.info_outline_rounded,
                              color: AppTheme.primaryTeal),
                          title: const Text('About MediCare'),
                          trailing: const Text('v1.0.12'),
                          onTap: () => _showInfo(
                            'About MediCare',
                            'MediCare – Smart Medicine Reminder (v1.0.12)\n\n'
                                'Manage your daily medicine schedules, scan labels locally with OCR, and share care schedules securely with family members.\n\n'
                                '${AppConstants.medicalDisclaimer}',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: groupBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.help_outline_rounded,
                              color: AppTheme.accentCyan),
                          title: const Text('Help & Support'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _showInfo(
                            'Help & Support',
                            'Need help with MediCare?\n\n'
                                '• Reminders: Ensure notifications are enabled in Android Settings.\n'
                                '• Scanning: Place the medicine strip in good lighting and verify every extracted field.\n'
                                '• Visit: https://medicare-app.cloud.run/contact.html',
                          ),
                        ),
                        Divider(height: 1, indent: 56, color: dividerColor),
                        ListTile(
                          leading: const Icon(Icons.share_outlined,
                              color: AppTheme.accentCyan),
                          title: const Text('Share App'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _shareApp,
                        ),
                        Divider(height: 1, indent: 56, color: dividerColor),
                        ListTile(
                          leading: const Icon(Icons.star_outline_rounded,
                              color: AppTheme.warningAmber),
                          title: const Text('Rate Us'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _showInfo(
                            'Rate MediCare',
                            'Thank you for using MediCare! Feedback and issue reports can be submitted on our GitHub repository or website contact page.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: TextButton.icon(
                      onPressed: _confirmLogout,
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.dangerRed,
                      ),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Logout'),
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
