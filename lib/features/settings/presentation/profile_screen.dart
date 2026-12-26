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
    if (saved != null && saved.isNotEmpty) {
      await _updateProfile(profile.copyWith(displayName: saved));
    }
  }

  Future<void> _sendVerification() async {
    try {
      await ref.read(authRepositoryProvider).sendEmailVerification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verification email sent. Please check your inbox.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyAuthError(e))),
        );
      }
    }
  }

  Future<void> _linkGoogle() async {
    try {
      await ref.read(authRepositoryProvider).linkWithGoogle();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google account linked successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyAuthError(e))),
        );
      }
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

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).value;
    final user = ref.watch(authStateProvider).value;
    final authRepo = ref.read(authRepositoryProvider);
    final providers = authRepo.linkedProviderIds;
    final googleLinked = providers.contains('google.com');
    final appleLinked = providers.contains('apple.com');
    final emailVerified = user?.emailVerified ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: profile == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Profile Hero Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: AppTheme.headerGradient,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: AppTheme.softShadow,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.22),
                              backgroundImage:
                                  (user?.photoURL?.isNotEmpty ?? false)
                                      ? NetworkImage(user!.photoURL!)
                                      : null,
                              child: (user?.photoURL?.isEmpty ?? true)
                                  ? const Icon(Icons.person_rounded,
                                      size: 36, color: Colors.white)
                                  : null,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile.displayName.isEmpty
                                        ? 'MediCare User'
                                        : profile.displayName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    user?.email ?? profile.email,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.88),
                                      fontSize: 13.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => _editName(profile),
                              tooltip: 'Edit Name',
                              icon: const Icon(Icons.edit_outlined,
                                  color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Email verification banner
                      if (user != null &&
                          providers.contains('password') &&
                          !emailVerified) ...[
                        Card(
                          color: AppTheme.warningAmber.withValues(alpha: 0.1),
                          child: ListTile(
                            leading: const Icon(Icons.mark_email_unread_outlined,
                                color: AppTheme.warningAmber),
                            title: const Text(
                              'Verify your email address',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: const Text(
                                'Keep your account secure with email verification.'),
                            trailing: TextButton(
                              onPressed: _sendVerification,
                              child: const Text('Send'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Connected accounts & security
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.g_mobiledata_rounded,
                                  size: 28, color: AppTheme.primaryTeal),
                              title: const Text('Google Account'),
                              subtitle: Text(
                                googleLinked ? 'Connected' : 'Not connected',
                              ),
                              trailing: googleLinked
                                  ? const Icon(Icons.verified_rounded,
                                      color: AppTheme.successGreen)
                                  : TextButton(
                                      onPressed: _linkGoogle,
                                      child: const Text('Link'),
                                    ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.apple_rounded, size: 22),
                              title: const Text('Apple Account'),
                              subtitle: Text(
                                appleLinked
                                    ? 'Connected'
                                    : 'Requires Apple Developer setup in Firebase',
                              ),
                              trailing: appleLinked
                                  ? const Icon(Icons.verified_rounded,
                                      color: AppTheme.successGreen)
                                  : null,
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(
                                Icons.family_restroom_rounded,
                                color: AppTheme.accentCyan,
                              ),
                              title: const Text('Family Care & Caregivers'),
                              subtitle: const Text(
                                  'Share schedules or view family medicines'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/family'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Preferences
                      Card(
                        child: Column(
                          children: [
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
                                      value: 'system', child: Text('System')),
                                  DropdownMenuItem(
                                      value: 'light', child: Text('Light')),
                                  DropdownMenuItem(
                                      value: 'dark', child: Text('Dark')),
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
                                  ? 'Browser alerts depend on permissions while open.'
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
                      const SizedBox(height: 14),
                      // Support & Legal
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading:
                                  const Icon(Icons.health_and_safety_outlined),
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
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.settings_outlined),
                              title: const Text('App Settings & Account'),
                              subtitle: const Text(
                                  'About, Support, Share, Logout, Delete'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/settings'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
