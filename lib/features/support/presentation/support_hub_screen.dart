import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/medicare_ui.dart';
import '../domain/support_ticket.dart';

class SupportHubScreen extends ConsumerWidget {
  const SupportHubScreen({super.key});

  static const _faqs = <({String q, String a})>[
    (
      q: 'Why is a medicine notification or alarm not appearing?',
      a: 'Open Profile → Notifications & Alarms and make sure Android Notification Permission and Exact Timing Permission show Granted. On Xiaomi, Vivo, Oppo, or Samsung phones, also disable battery optimization for MediCare in Android App Info.',
    ),
    (
      q: 'Do notifications and alarms work separately?',
      a: 'Yes. Medicine notifications are always enabled by default when you save a medicine. The audible alarm is optional and controlled per medicine using the Enable Alarm switch.',
    ),
    (
      q: 'How does the medicine label scanner work?',
      a: 'Scanning runs locally on your device using Google ML Kit OCR. Always verify the extracted medicine name and strength against your packaging before saving.',
    ),
    (
      q: 'How do I share schedules with a family member?',
      a: 'Go to Profile → Family & Caregivers, enter your caregiver’s email, and choose View Only or Manage Reminders. You can revoke access anytime.',
    ),
    (
      q: 'How is my personal and support data protected?',
      a: 'All medicine schedules and support tickets are isolated by Firebase Authentication and Firestore Security Rules. Please avoid including sensitive medical records in support messages.',
    ),
  ];

  void _openForm(BuildContext context, {String? category}) {
    context.push('/support/new', extra: category);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isSupportAdminProvider).value ?? false;
    final myTicketsAsync = ref.watch(mySupportTicketsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Support'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Frosted-glass Hero Card
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDark
                                ? [
                                    AppTheme.primaryTeal.withValues(alpha: 0.28),
                                    AppTheme.accentCyan.withValues(alpha: 0.14),
                                  ]
                                : [
                                    AppTheme.primaryTeal.withValues(alpha: 0.12),
                                    AppTheme.secondaryEmerald
                                        .withValues(alpha: 0.08),
                                  ],
                          ),
                          border: Border.all(
                            color: AppTheme.primaryTeal.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppTheme.primaryTeal,
                                        AppTheme.secondaryEmerald,
                                      ],
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.support_agent_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'MediCare Customer Care',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        AppConstants.supportEmail,
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: AppTheme.primaryTeal,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Copy support email',
                                  icon: const Icon(Icons.copy_rounded, size: 20),
                                  onPressed: () {
                                    Clipboard.setData(
                                      const ClipboardData(
                                        text: AppConstants.supportEmail,
                                      ),
                                    );
                                    showMediCareSuccessSnackBar(
                                      context,
                                      'Copied ${AppConstants.supportEmail}',
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Need help with reminders, alarms, medicine scanning, or your account? Send us a support request and get a tracked ticket ID.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => _openForm(context),
                                icon: const Icon(Icons.edit_note_rounded),
                                label: const Text('Contact Customer Care'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  if (isAdmin) ...[
                    const SizedBox(height: 20),
                    const MediCareSectionHeading('Administration'),
                    MediCareGroupedSection(
                      children: [
                        MediCareCompactRow(
                          icon: Icons.admin_panel_settings_outlined,
                          iconColor: AppTheme.primaryTeal,
                          title: 'Customer Support Dashboard',
                          value: 'Admin',
                          onTap: () => context.push('/support/admin'),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 22),
                  const MediCareSectionHeading('Quick Actions'),
                  MediCareGroupedSection(
                    children: [
                      MediCareCompactRow(
                        icon: Icons.report_problem_outlined,
                        iconColor: AppTheme.warningAmber,
                        title: 'Report a Problem',
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.reportProblem,
                        ),
                      ),
                      MediCareCompactRow(
                        icon: Icons.bug_report_outlined,
                        iconColor: AppTheme.dangerRed,
                        title: 'Report a Bug',
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.reportBug,
                        ),
                      ),
                      MediCareCompactRow(
                        icon: Icons.rate_review_outlined,
                        iconColor: AppTheme.secondaryEmerald,
                        title: 'Send Feedback',
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.sendFeedback,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),
                  const MediCareSectionHeading('Help by Topic'),
                  MediCareGroupedSection(
                    children: [
                      MediCareCompactRow(
                        icon: Icons.person_outline_rounded,
                        title: SupportCategories.accountLogin,
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.accountLogin,
                        ),
                      ),
                      MediCareCompactRow(
                        icon: Icons.medication_outlined,
                        title: SupportCategories.medicineReminder,
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.medicineReminder,
                        ),
                      ),
                      MediCareCompactRow(
                        icon: Icons.notifications_active_outlined,
                        title: SupportCategories.notificationAlarm,
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.notificationAlarm,
                        ),
                      ),
                      MediCareCompactRow(
                        icon: Icons.document_scanner_outlined,
                        title: SupportCategories.medicineScanner,
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.medicineScanner,
                        ),
                      ),
                      MediCareCompactRow(
                        icon: Icons.help_outline_rounded,
                        title: SupportCategories.other,
                        onTap: () => _openForm(
                          context,
                          category: SupportCategories.other,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),
                  const MediCareSectionHeading('My Support Tickets'),
                  myTicketsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: MediCareSkeletonList(count: 2, itemHeight: 68),
                    ),
                    error: (e, _) => MediCareGroupedSection(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Could not load tickets: $e'),
                        ),
                      ],
                    ),
                    data: (tickets) {
                      if (tickets.isEmpty) {
                        return MediCareGroupedSection(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Text(
                                'No support tickets submitted yet. Tap Contact Customer Care above if you need help.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        );
                      }
                      return MediCareGroupedSection(
                        children: [
                          for (final t in tickets)
                            MediCareCompactRow(
                              icon: t.status == SupportTicketStatus.resolved
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.confirmation_number_outlined,
                              iconColor:
                                  t.status == SupportTicketStatus.resolved
                                      ? AppTheme.successGreen
                                      : AppTheme.primaryTeal,
                              title: '${t.ticketId} • ${t.subject}',
                              value:
                                  '${SupportTicketStatus.label(t.status)}${t.createdAt != null ? ' • ${DateFormat.MMMd().format(t.createdAt!)}' : ''}',
                              onTap: () => context.push(
                                '/support/ticket',
                                extra: t,
                              ),
                            ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 22),
                  const MediCareSectionHeading('Frequently Asked Questions'),
                  MediCareGroupedSection(
                    children: [
                      for (final faq in _faqs)
                        ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            16,
                          ),
                          title: Text(
                            faq.q,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          children: [
                            Text(
                              faq.a,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                          ],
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
