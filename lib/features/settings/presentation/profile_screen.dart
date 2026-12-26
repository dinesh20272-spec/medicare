import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/firestore_error_info.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/medicare_ui.dart';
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
      if (mounted) {
        showMediCareSuccessSnackBar(context, 'Profile name updated.');
      }
    }
  }

  Future<void> _sendVerification() async {
    try {
      await ref.read(authRepositoryProvider).sendEmailVerification();
      if (mounted) {
        showMediCareSuccessSnackBar(
          context,
          'Verification email sent. Check your inbox.',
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

  Future<void> _pickLanguage(UserProfile profile) async {
    final current = AppConstants.supportedLanguages.contains(profile.language)
        ? profile.language
        : 'English';
    final selected = await showMediCareSelectionSheet<String>(
      context: context,
      title: 'Language',
      currentValue: current,
      options: [
        for (final lang in AppConstants.supportedLanguages)
          (value: lang, label: lang),
      ],
    );
    if (selected != null && selected != current) {
      await _updateProfile(profile.copyWith(language: selected));
      if (mounted) {
        showMediCareSuccessSnackBar(context, 'Language set to $selected.');
      }
    }
  }

  Future<void> _pickAppearance(UserProfile profile) async {
    final selected = await showMediCareSelectionSheet<String>(
      context: context,
      title: 'Appearance',
      currentValue: profile.themeMode,
      options: const [
        (value: 'system', label: 'System'),
        (value: 'light', label: 'Light'),
        (value: 'dark', label: 'Dark'),
      ],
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
    final confirmed = await showMediCareConfirmDialog(
      context: context,
      title: 'Log out?',
      message:
          'You can sign back in anytime to access your synced medicine schedules.',
      confirmLabel: 'Logout',
      destructive: true,
    );
    if (!confirmed) return;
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

  String _providerSummary(List<String> providers) {
    final names = <String>[];
    if (providers.contains('google.com')) names.add('Google');
    if (providers.contains('apple.com')) names.add('Apple');
    if (providers.contains('password')) names.add('Email');
    return names.isEmpty ? 'None' : names.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).value;
    final user = ref.watch(authStateProvider).value;
    final sentLinks = ref.watch(sentCareLinksProvider).value ?? const [];
    final receivedLinks =
        ref.watch(receivedCareLinksProvider).value ?? const [];
    final providers = ref.read(authRepositoryProvider).linkedProviderIds;

    final displayName = (profile?.displayName.isNotEmpty ?? false)
        ? profile!.displayName
        : 'MediCare User';
    final email = user?.email ?? profile?.email ?? '';
    final isVerified =
        (user?.emailVerified ?? false) || providers.contains('google.com');

    final activeSentCount =
        sentLinks.where((l) => l.status == 'accepted').length;
    final pendingSentCount =
        sentLinks.where((l) => l.status == 'pending').length;
    final familySummary = activeSentCount > 0
        ? '$activeSentCount connected'
        : (pendingSentCount > 0 ? '$pendingSentCount pending' : 'Not shared');

    final sharedReceivedCount =
        receivedLinks.where((l) => l.status == 'accepted').length;
    final sharedSummary = sharedReceivedCount > 0
        ? '$sharedReceivedCount shared'
        : 'None';

    return Scaffold(
      body: SafeArea(
        child: profile == null
            ? const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 40),
                child: MediCareSkeletonList(count: 5, itemHeight: 68),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 44),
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
                                  ?.copyWith(fontSize: 28),
                            ),
                            IconButton(
                              tooltip: 'Settings',
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                context.push('/settings');
                              },
                              icon: const Icon(Icons.settings_outlined),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // 2. User Identity
                        MediCareProfileHeader(
                          displayName: displayName,
                          email: email,
                          photoUrl: user?.photoURL,
                          showVerificationBadge: user != null,
                          isEmailVerified: isVerified,
                          onEdit: () => _editName(profile),
                          onVerifyTap: _sendVerification,
                        ),
                        const SizedBox(height: 26),

                        // 3. Preferences
                        const MediCareSectionHeading('Preferences'),
                        MediCareGroupedSection(
                          children: [
                            MediCareCompactRow(
                              icon: Icons.language_rounded,
                              title: 'Language',
                              value: AppConstants.supportedLanguages
                                      .contains(profile.language)
                                  ? profile.language
                                  : 'English',
                              onTap: () => _pickLanguage(profile),
                            ),
                            MediCareCompactRow(
                              icon: Icons.brightness_6_outlined,
                              title: 'Appearance',
                              value: _appearanceLabel(profile.themeMode),
                              onTap: () => _pickAppearance(profile),
                            ),
                            MediCareToggleRow(
                              icon: Icons.notifications_none_rounded,
                              title: 'Notifications',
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
                            MediCareToggleRow(
                              icon: Icons.text_fields_rounded,
                              title: 'Large Readable Text',
                              value: profile.largeTextMode,
                              onChanged: (v) => _updateProfile(
                                profile.copyWith(largeTextMode: v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // 4. Your Care
                        const MediCareSectionHeading('Your Care'),
                        MediCareGroupedSection(
                          children: [
                            MediCareCompactRow(
                              icon: Icons.group_outlined,
                              iconColor: AppTheme.secondaryEmerald,
                              title: 'Family & Caregivers',
                              value: familySummary,
                              onTap: () => context.push('/family'),
                            ),
                            MediCareCompactRow(
                              icon: Icons.share_outlined,
                              iconColor: AppTheme.accentCyan,
                              title: 'Shared Medicine Schedules',
                              value: sharedSummary,
                              onTap: () => context.push('/family'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // 5. Support
                        const MediCareSectionHeading('Support'),
                        MediCareGroupedSection(
                          children: [
                            MediCareCompactRow(
                              icon: Icons.help_outline_rounded,
                              title: 'Help Centre',
                              onTap: () => _showInfo(
                                'Help Centre',
                                'Need help with MediCare?\n\n'
                                    '• Reminders: Ensure notifications are enabled in Android Settings.\n'
                                    '• Scanning: Place the medicine strip in good lighting and verify every extracted field.\n'
                                    '• Family Care: Invite caregivers by email and revoke access anytime.',
                              ),
                            ),
                            MediCareCompactRow(
                              icon: Icons.support_agent_outlined,
                              title: 'Contact Support',
                              onTap: () => _showInfo(
                                'Contact Support',
                                'Support & Feedback:\n\n'
                                    '• Website: https://medicare-app.cloud.run/contact.html\n'
                                    '• Email: dinesh20272@gmail.com\n'
                                    '• GitHub: https://github.com/dinesh20272-spec/medicare/issues',
                              ),
                            ),
                            MediCareCompactRow(
                              icon: Icons.privacy_tip_outlined,
                              title: 'Privacy Policy',
                              onTap: () => _showInfo(
                                'Privacy Policy',
                                AppConstants.privacyPolicyText,
                              ),
                            ),
                            MediCareCompactRow(
                              icon: Icons.description_outlined,
                              title: 'Terms & Conditions',
                              onTap: () => _showInfo(
                                'Terms & Conditions',
                                AppConstants.termsAndConditionsText,
                              ),
                            ),
                            MediCareCompactRow(
                              icon: Icons.health_and_safety_outlined,
                              title: 'Medical Disclaimer',
                              onTap: () => _showInfo(
                                'Medical Disclaimer',
                                AppConstants.medicalDisclaimer,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // 6. Account Management
                        const MediCareSectionHeading('Account Management'),
                        MediCareGroupedSection(
                          children: [
                            MediCareCompactRow(
                              icon: Icons.link_rounded,
                              title: 'Connected Accounts',
                              value: _providerSummary(providers),
                              onTap: () => context.push('/account-management'),
                            ),
                            MediCareCompactRow(
                              icon: Icons.shield_outlined,
                              title: 'Security & Delete Account',
                              onTap: () => context.push('/account-management'),
                            ),
                            MediCareCompactRow(
                              icon: Icons.logout_rounded,
                              iconColor: AppTheme.dangerRed,
                              title: 'Logout',
                              titleColor: AppTheme.dangerRed,
                              showChevron: false,
                              onTap: _confirmLogout,
                            ),
                          ],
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
