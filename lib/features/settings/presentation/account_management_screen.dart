import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/firestore_error_info.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/medicare_ui.dart';

class AccountManagementScreen extends ConsumerStatefulWidget {
  const AccountManagementScreen({super.key});

  @override
  ConsumerState<AccountManagementScreen> createState() =>
      _AccountManagementScreenState();
}

class _AccountManagementScreenState
    extends ConsumerState<AccountManagementScreen> {
  Future<void> _sendVerification() async {
    try {
      await ref.read(authRepositoryProvider).sendEmailVerification();
      if (mounted) {
        showMediCareSuccessSnackBar(
          context,
          'Verification email sent. Please check your inbox.',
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
        showMediCareSuccessSnackBar(
          context,
          'Google account linked successfully.',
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

  Future<void> _deleteAccount() async {
    final confirmed = await showMediCareConfirmDialog(
      context: context,
      title: 'Delete Account?',
      message:
          'This permanently deletes your profile, all medicines, reminder history, and caregiver links. This cannot be undone.',
      confirmLabel: 'Delete Everything',
      destructive: true,
    );
    if (!confirmed) return;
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
    final user = ref.watch(authStateProvider).value;
    final providers = ref.read(authRepositoryProvider).linkedProviderIds;
    final googleLinked = providers.contains('google.com');
    final appleLinked = providers.contains('apple.com');
    final emailLinked = providers.contains('password');
    final emailVerified = user?.emailVerified ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Account Management')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MediCareSectionHeading('Security'),
                  MediCareGroupedSection(
                    children: [
                      MediCareCompactRow(
                        icon: emailVerified
                            ? Icons.verified_user_outlined
                            : Icons.mark_email_unread_outlined,
                        iconColor: emailVerified
                            ? AppTheme.successGreen
                            : AppTheme.warningAmber,
                        title: 'Email Verification',
                        value: emailVerified ? 'Verified' : 'Send email',
                        showChevron: !emailVerified,
                        onTap: () {
                          if (!emailVerified) _sendVerification();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const MediCareSectionHeading('Connected Accounts'),
                  MediCareGroupedSection(
                    children: [
                      MediCareCompactRow(
                        icon: Icons.g_mobiledata_rounded,
                        title: 'Google',
                        value: googleLinked ? 'Connected' : 'Link account',
                        showChevron: !googleLinked,
                        onTap: () {
                          if (!googleLinked) _linkGoogle();
                        },
                      ),
                      MediCareCompactRow(
                        icon: Icons.email_outlined,
                        title: 'Email & Password',
                        value: emailLinked ? 'Connected' : 'Not set',
                        showChevron: false,
                        onTap: () {},
                      ),
                      MediCareCompactRow(
                        icon: Icons.apple_rounded,
                        title: 'Apple',
                        value: appleLinked ? 'Connected' : 'Not configured',
                        showChevron: false,
                        onTap: () {},
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const MediCareSectionHeading('Account Actions'),
                  MediCareGroupedSection(
                    children: [
                      MediCareCompactRow(
                        icon: Icons.logout_rounded,
                        title: 'Logout',
                        showChevron: false,
                        onTap: _confirmLogout,
                      ),
                      MediCareCompactRow(
                        icon: Icons.delete_outline_rounded,
                        iconColor: AppTheme.dangerRed,
                        title: 'Delete Account',
                        titleColor: AppTheme.dangerRed,
                        onTap: _deleteAccount,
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
