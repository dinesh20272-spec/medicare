import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/notification_service.dart';
import '../../auth/domain/user_profile.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameCtrl = TextEditingController();
  String _language = 'English';
  String _timezone = 'Asia/Kolkata';
  bool _notificationsEnabled = true;
  bool _saving = false;
  bool _initializedFromProfile = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _complete({bool skip = false}) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    setState(() => _saving = true);

    try {
      if (!skip && _notificationsEnabled && !kIsWeb) {
        await NotificationService.instance.requestPermission();
      }
      final existing = ref.read(userProfileProvider).value;
      final profile = UserProfile(
        uid: user.uid,
        email: user.email ?? '',
        displayName: skip
            ? (existing?.displayName ?? user.displayName ?? '')
            : _nameCtrl.text.trim(),
        language: _language,
        timezone: _timezone,
        notificationsEnabled: _notificationsEnabled,
        onboardingCompleted: true,
        themeMode: existing?.themeMode ?? 'system',
        largeTextMode: existing?.largeTextMode ?? false,
      );
      await ref.read(authRepositoryProvider).saveProfile(profile);
      if (mounted) context.go('/dashboard');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).value;
    if (!_initializedFromProfile && profile != null) {
      _nameCtrl.text = profile.displayName;
      _language = profile.language;
      _timezone = profile.timezone;
      _notificationsEnabled = profile.notificationsEnabled;
      _initializedFromProfile = true;
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.waving_hand_rounded,
                        size: 44,
                        color: AppTheme.primaryTeal,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Welcome to ${AppConstants.appName}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Let’s personalize your medicine reminders. You can skip optional fields anytime.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full Name (optional)',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _language,
                        decoration: const InputDecoration(
                          labelText: 'Preferred Language',
                          prefixIcon: Icon(Icons.language_rounded),
                        ),
                        items: AppConstants.supportedLanguages
                            .map((lang) => DropdownMenuItem(
                                  value: lang,
                                  child: Text(lang),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _language = v);
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _timezone,
                        decoration: const InputDecoration(
                          labelText: 'Time Zone',
                          prefixIcon: Icon(Icons.schedule_rounded),
                        ),
                        items: AppConstants.commonTimezones
                            .map((tz) => DropdownMenuItem(
                                  value: tz,
                                  child: Text(tz),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _timezone = v);
                        },
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable Reminder Notifications'),
                        subtitle: Text(
                          kIsWeb
                              ? 'Browser notifications work while the website is open.'
                              : 'Allows Android to alert you at scheduled medicine times.',
                        ),
                        value: _notificationsEnabled,
                        onChanged: (v) =>
                            setState(() => _notificationsEnabled = v),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _saving ? null : () => _complete(skip: false),
                        child: _saving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Continue to Dashboard'),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: _saving ? null : () => _complete(skip: true),
                        child: const Text('Skip for now'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
