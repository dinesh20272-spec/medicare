import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/firestore_error_info.dart';
import '../../../core/services/notification_service.dart';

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
    final user = ref.watch(authStateProvider).value;
    final profile = ref.watch(userProfileProvider).value;
    final providers = ref.read(authRepositoryProvider).linkedProviderIds;
    final googleLinked = providers.contains('google.com');
    final appleLinked = providers.contains('apple.com');
    final emailVerified = user?.emailVerified ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groupBg = isDark ? AppTheme.darkSurface : Colors.white;
    final dividerColor =
        isDark ? AppTheme.darkBorder : const Color(0xFFEAF0F4);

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
                  if (user != null &&
                      providers.contains('password') &&
                      !emailVerified) ...[
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.warningAmber.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.mark_email_unread_outlined,
                            color: AppTheme.warningAmber),
                        title: const Text(
                          'Email not verified',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: TextButton(
                          onPressed: _sendVerification,
                          child: const Text('Verify'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  Text(
                    'CONNECTED ACCOUNTS',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.7,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: groupBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.g_mobiledata_rounded,
                              size: 26, color: AppTheme.primaryTeal),
                          title: const Text('Google'),
                          trailing: googleLinked
                              ? const Text(
                                  'Connected',
                                  style: TextStyle(
                                    color: AppTheme.successGreen,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                )
                              : TextButton(
                                  onPressed: _linkGoogle,
                                  child: const Text('Link'),
                                ),
                        ),
                        Divider(height: 1, indent: 56, color: dividerColor),
                        ListTile(
                          leading: const Icon(Icons.apple_rounded, size: 22),
                          title: const Text('Apple'),
                          trailing: Text(
                            appleLinked ? 'Connected' : 'Unavailable',
                            style: TextStyle(
                              color: appleLinked
                                  ? AppTheme.successGreen
                                  : AppTheme.textSlate,
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (profile != null) ...[
                    const SizedBox(height: 24),
                    Text(
                      'ACCESSIBILITY',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.7,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: groupBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: SwitchListTile.adaptive(
                        secondary: const Icon(Icons.text_fields_rounded,
                            color: AppTheme.primaryTeal),
                        title: const Text('Large Readable Text'),
                        value: profile.largeTextMode,
                        onChanged: (v) => ref
                            .read(authRepositoryProvider)
                            .saveProfile(profile.copyWith(largeTextMode: v)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  Text(
                    'DANGER ZONE',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.7,
                          color: AppTheme.dangerRed,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: groupBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.delete_outline_rounded,
                          color: AppTheme.dangerRed),
                      title: const Text(
                        'Delete Account',
                        style: TextStyle(
                          color: AppTheme.dangerRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: AppTheme.dangerRed),
                      onTap: _deleteAccount,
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
