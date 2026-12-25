import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/care_link.dart';

class FamilyCareScreen extends ConsumerStatefulWidget {
  const FamilyCareScreen({super.key});

  @override
  ConsumerState<FamilyCareScreen> createState() => _FamilyCareScreenState();
}

class _FamilyCareScreenState extends ConsumerState<FamilyCareScreen> {
  final _emailCtrl = TextEditingController();
  String _permission = 'view_only';
  bool _sending = false;
  CareLink? _selectedPatientLink;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (!email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid caregiver email.')),
      );
      return;
    }
    final user = ref.read(authStateProvider).value;
    final profile = ref.read(userProfileProvider).value;
    if (user == null) return;

    setState(() => _sending = true);
    try {
      await ref.read(familyCareRepositoryProvider).inviteCaregiver(
            patientUid: user.uid,
            patientName: profile?.displayName ?? user.displayName ?? '',
            patientEmail: user.email ?? '',
            caregiverEmail: email,
            permission: _permission,
          );
      _emailCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invitation sent to $email')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send invite: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    final sentAsync = ref.watch(sentCareLinksProvider);
    final receivedAsync = ref.watch(receivedCareLinksProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Family Care')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Invite a Family Member or Caregiver',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Caregivers can only view medicine schedules you explicitly share with them, and you can revoke access anytime.',
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Caregiver Email Address',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _permission,
                          decoration: const InputDecoration(
                            labelText: 'Access Permission',
                            prefixIcon: Icon(Icons.verified_user_outlined),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'view_only',
                              child: Text('View Only (Medicines & Status)'),
                            ),
                            DropdownMenuItem(
                              value: 'manage_reminders',
                              child: Text('View & Mark Reminders'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _permission = v);
                          },
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _sending ? null : _invite,
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: Text(_sending ? 'Sending...' : 'Send Invite'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'People You Share With',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                sentAsync.when(
                  loading: () => const CircularProgressIndicator(),
                  error: (e, _) => Text('Error: $e'),
                  data: (links) {
                    if (links.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('No caregivers invited yet.'),
                        ),
                      );
                    }
                    return Column(
                      children: links.map((link) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              leading: const Icon(Icons.person_outline),
                              title: Text(link.caregiverEmail),
                              subtitle: Text(
                                '${link.status.toUpperCase()} • ${link.permission == 'manage_reminders' ? 'View & Mark' : 'View Only'}',
                              ),
                              trailing: TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppTheme.dangerRed,
                                ),
                                onPressed: () => ref
                                    .read(familyCareRepositoryProvider)
                                    .revokeAccess(link),
                                child: const Text('Revoke'),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 20),
                Text(
                  'Shared With You',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                receivedAsync.when(
                  loading: () => const CircularProgressIndicator(),
                  error: (e, _) => Text('Error: $e'),
                  data: (links) {
                    if (links.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('No family members have shared with you yet.'),
                        ),
                      );
                    }
                    return Column(
                      children: links.map((link) {
                        final isPending = link.status == 'pending';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              leading: const Icon(Icons.favorite_outline,
                                  color: AppTheme.primaryTeal),
                              title: Text(link.patientName),
                              subtitle: Text(link.patientEmail),
                              trailing: isPending
                                  ? FilledButton(
                                      onPressed: user == null
                                          ? null
                                          : () => ref
                                              .read(
                                                  familyCareRepositoryProvider)
                                              .acceptInvite(link, user.uid),
                                      child: const Text('Accept'),
                                    )
                                  : OutlinedButton(
                                      onPressed: () => setState(
                                          () => _selectedPatientLink = link),
                                      child: const Text('View'),
                                    ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                if (_selectedPatientLink != null) ...[
                  const SizedBox(height: 20),
                  _SharedPatientView(link: _selectedPatientLink!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SharedPatientView extends ConsumerWidget {
  final CareLink link;
  const _SharedPatientView({required this.link});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(familyCareRepositoryProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Medicines for ${link.patientName}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            StreamBuilder(
              stream: repo.watchSharedMedicines(link.patientUid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const CircularProgressIndicator();
                }
                final meds = snapshot.data ?? [];
                if (meds.isEmpty) {
                  return const Text('No medicines listed.');
                }
                return Column(
                  children: meds
                      .map((m) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.medication_outlined),
                            title: Text(m.name),
                            subtitle: Text(m.scheduleSummary),
                            trailing: Text(m.status.toUpperCase()),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
