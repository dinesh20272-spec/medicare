import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/firestore_error_info.dart';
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

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account?'),
        content: const Text(
          'This permanently deletes your profile, all medicines, reminder history, and caregiver links. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await NotificationService.instance.cancelAll();
      await ref.read(authRepositoryProvider).deleteAccount();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyAuthError(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined,
                            color: AppTheme.primaryTeal),
                        title: const Text('Privacy Policy'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfo(
                          'Privacy Policy',
                          AppConstants.privacyPolicyText,
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.gavel_outlined,
                            color: AppTheme.primaryTeal),
                        title: const Text('Terms & Conditions'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfo(
                          'Terms & Conditions',
                          AppConstants.termsAndConditionsText,
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.info_outline_rounded,
                            color: AppTheme.primaryTeal),
                        title: const Text('About MediCare'),
                        subtitle: const Text('Version 1.0.4'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfo(
                          'About MediCare',
                          'MediCare – Smart Medicine Reminder (v1.0.4)\n\n'
                              'Manage your daily medicine schedules, scan labels locally with OCR, and share care schedules securely with family members.\n\n'
                              '${AppConstants.medicalDisclaimer}',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.help_outline_rounded,
                            color: AppTheme.accentCyan),
                        title: const Text('Help & Support'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfo(
                          'Help & Support',
                          'Need help with MediCare?\n\n'
                              '• Reminders: Ensure notifications are enabled in Android Settings.\n'
                              '• Scanning: Place the medicine strip in good lighting and verify every extracted field.\n'
                              '• Account & Data: Use the Delete Account option below to remove your data at any time.\n\n'
                              'Visit: https://medicare-app.cloud.run/contact.html',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.share_outlined,
                            color: AppTheme.accentCyan),
                        title: const Text('Share App'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _shareApp,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.star_outline_rounded,
                            color: AppTheme.warningAmber),
                        title: const Text('Rate Us'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfo(
                          'Rate MediCare',
                          'Thank you for using MediCare! Feedback and issue reports can be submitted on our GitHub repository or website contact page.',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: () async {
                    await NotificationService.instance.cancelAll();
                    await ref.read(authRepositoryProvider).signOut();
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Logout'),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: _deleteAccount,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.dangerRed,
                  ),
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Delete Account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
