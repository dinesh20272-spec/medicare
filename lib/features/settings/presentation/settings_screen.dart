import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/firestore_error_info.dart';
import '../../../core/services/notification_service.dart';
import '../../auth/domain/user_profile.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Future<void> _updateProfile(UserProfile updated) async {
    await ref.read(authRepositoryProvider).saveProfile(updated);
  }

  Future<void> _editName(UserProfile profile) async {
    final ctrl = TextEditingController(text: profile.displayName);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Name'),
        content: TextField(
          controller: ctrl,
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
    if (saved != null) {
      await _updateProfile(profile.copyWith(displayName: saved));
    }
  }

  void _showLegal(String title, String body) {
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
    final profile = ref.watch(userProfileProvider).value;
    final user = ref.watch(authStateProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profile == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppTheme.secondaryBlue,
                            foregroundColor: Colors.white,
                            child: Icon(Icons.family_restroom_rounded),
                          ),
                          title: const Text('Family Care & Caregivers'),
                          subtitle: const Text(
                              'Share schedules or view family medicines'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/family'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: AppTheme.primaryTeal,
                                foregroundColor: Colors.white,
                                child: Icon(Icons.person),
                              ),
                              title: Text(
                                profile.displayName.isEmpty
                                    ? 'MediCare User'
                                    : profile.displayName,
                              ),
                              subtitle: Text(user?.email ?? profile.email),
                              trailing: IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _editName(profile),
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.language_rounded),
                              title: const Text('Language'),
                              trailing: DropdownButton<String>(
                                value: AppConstants.supportedLanguages
                                        .contains(profile.language)
                                    ? profile.language
                                    : 'English',
                                underline: const SizedBox(),
                                items: AppConstants.supportedLanguages
                                    .map((l) => DropdownMenuItem(
                                          value: l,
                                          child: Text(l),
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    _updateProfile(
                                        profile.copyWith(language: v));
                                  }
                                },
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.brightness_6_outlined),
                              title: const Text('Theme'),
                              trailing: DropdownButton<String>(
                                value: profile.themeMode,
                                underline: const SizedBox(),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'system',
                                    child: Text('System'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'light',
                                    child: Text('Light'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'dark',
                                    child: Text('Dark'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    _updateProfile(
                                        profile.copyWith(themeMode: v));
                                  }
                                },
                              ),
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              secondary: const Icon(Icons.text_fields_rounded),
                              title: const Text('Large Readable Text'),
                              subtitle: const Text(
                                  'Increases text size for easier reading'),
                              value: profile.largeTextMode,
                              onChanged: (v) => _updateProfile(
                                profile.copyWith(largeTextMode: v),
                              ),
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              secondary:
                                  const Icon(Icons.notifications_outlined),
                              title: const Text('Reminder Notifications'),
                              subtitle: Text(kIsWeb
                                  ? 'Browser notifications depend on browser permissions while open.'
                                  : 'Local Android alerts at scheduled times'),
                              value: profile.notificationsEnabled,
                              onChanged: (v) async {
                                if (v && !kIsWeb) {
                                  await NotificationService.instance
                                      .requestPermission();
                                } else if (!v) {
                                  await NotificationService.instance.cancelAll();
                                }
                                await _updateProfile(
                                  profile.copyWith(notificationsEnabled: v),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.health_and_safety_outlined),
                              title: const Text('Medical Disclaimer'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _showLegal(
                                'Medical Disclaimer',
                                AppConstants.medicalDisclaimer,
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.privacy_tip_outlined),
                              title: const Text('Privacy Policy'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _showLegal(
                                'Privacy Policy',
                                AppConstants.privacyPolicyText,
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.gavel_outlined),
                              title: const Text('Terms & Conditions'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _showLegal(
                                'Terms & Conditions',
                                AppConstants.termsAndConditionsText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await NotificationService.instance.cancelAll();
                          await ref.read(authRepositoryProvider).signOut();
                        },
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Log Out'),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _deleteAccount,
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.dangerRed,
                        ),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Delete Account & All Data'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
