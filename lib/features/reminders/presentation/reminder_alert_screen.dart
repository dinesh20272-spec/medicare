import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/services/alarm_sound_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/reminder_intelligence.dart';
import '../../../core/widgets/medicare_ui.dart';
import '../domain/reminder_log.dart';

class ReminderAlertScreen extends ConsumerStatefulWidget {
  final SlotNotificationContent content;

  const ReminderAlertScreen({
    super.key,
    required this.content,
  });

  @override
  ConsumerState<ReminderAlertScreen> createState() =>
      _ReminderAlertScreenState();
}

class _ReminderAlertScreenState extends ConsumerState<ReminderAlertScreen> {
  final Map<String, String> _localStatuses = {};
  bool _busy = false;
  bool _alarmPlaying = false;

  @override
  void initState() {
    super.initState();
    final logs = ref.read(reminderLogsProvider).value ?? const [];
    final logById = {for (final l in logs) l.id: l};
    for (final item in widget.content.items) {
      final existing = logById[item.logId];
      if (existing != null) {
        _localStatuses[item.logId] = existing.status;
      }
    }
    if (widget.content.alarmEnabled) {
      _alarmPlaying = true;
      AlarmSoundService.instance.startAlarmPlayback(
        uri: widget.content.alarmSoundUri,
        vibrate: widget.content.vibrationEnabled,
      );
    }
  }

  @override
  void dispose() {
    if (_alarmPlaying) {
      AlarmSoundService.instance.stopAlarmPlayback();
    }
    super.dispose();
  }

  Future<void> _stopAlarm() async {
    HapticFeedback.mediumImpact();
    await NotificationService.instance.stopAlarmForSlot(widget.content);
    if (mounted) {
      setState(() => _alarmPlaying = false);
      showMediCareSuccessSnackBar(
        context,
        'Alarm stopped. Mandatory reminder remains visible until confirmed.',
      );
    }
  }

  Future<void> _recordAction(
    ScheduledOccurrencePayloadItem item,
    String status,
  ) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    HapticFeedback.mediumImpact();
    await NotificationService.instance.stopAlarmForSlot(widget.content);
    setState(() {
      _alarmPlaying = false;
      _localStatuses[item.logId] = status;
    });
    try {
      final scheduledTime =
          DateTime.tryParse(item.scheduledIso) ?? widget.content.scheduledTime;
      await ref.read(medicineRepositoryProvider).logReminderAction(
            uid: user.uid,
            item: TodayReminderItem(
              logId: item.logId,
              medicineId: item.medicineId,
              medicineName: item.medicineName,
              strength: item.strength,
              instructions: item.instructions,
              timeSlot: item.timeStr,
              slotLabel: item.slotLabel,
              scheduledTime: scheduledTime,
              status: status,
              alarmEnabled: item.alarmEnabled,
            ),
            status: status,
          );
      if (mounted) {
        showMediCareSuccessSnackBar(
          context,
          status == 'completed'
              ? '${item.medicineName} marked as Taken.'
              : '${item.medicineName} skipped.',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update status: $e')),
        );
      }
    }
  }

  Future<void> _markAllTaken() async {
    setState(() => _busy = true);
    for (final item in widget.content.items) {
      final curr = _localStatuses[item.logId];
      if (curr != 'completed' && curr != 'taken') {
        await _recordAction(item, 'completed');
      }
    }
    if (mounted) {
      setState(() => _busy = false);
      context.pop();
    }
  }

  Future<void> _snooze() async {
    HapticFeedback.selectionClick();
    final snoozeMins =
        ref.read(userProfileProvider).value?.snoozeDurationMinutes ??
            widget.content.snoozeMinutes;
    setState(() => _busy = true);
    await NotificationService.instance.stopAlarmForSlot(widget.content);
    await NotificationService.instance
        .snoozeSlot(widget.content, minutes: snoozeMins);
    if (mounted) {
      setState(() {
        _alarmPlaying = false;
        _busy = false;
      });
      showMediCareSuccessSnackBar(
        context,
        'Snoozed for $snoozeMins minutes. Recurring schedule unchanged.',
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.content;
    final formattedTime = TimeSlotHelper.format12Hour(c.timeStr);
    final greeting = TimeSlotHelper.greetingForSlot(c.slotLabel);
    final snoozeMins =
        ref.watch(userProfileProvider).value?.snoozeDurationMinutes ??
            c.snoozeMinutes;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF005B54),
              Color(0xFF007F73),
              Color(0xFF00BFA5),
              Color(0xFF19B5C5),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Soft glowing cyan & emerald ambient highlights
            Positioned(
              top: -60,
              right: -50,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF64FFDA).withValues(alpha: 0.16),
                ),
              ),
            ),
            Positioned(
              bottom: -70,
              left: -40,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF19B5C5).withValues(alpha: 0.2),
                ),
              ),
            ),
            SafeArea(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.94, end: 1.0),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                builder: (context, scale, child) => Transform.scale(
                  scale: scale,
                  child: child,
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              NotificationService.instance.stopAlarmForSlot(c);
                              context.pop();
                            },
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white),
                            tooltip: 'Close',
                          ),
                          const Expanded(
                            child: Text(
                              'MediCare | MEDICINE REMINDER',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 48),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _GlassPanel(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.22),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.schedule_rounded,
                                                  color: Colors.white,
                                                  size: 16,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '${c.slotLabel} • $formattedTime',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Spacer(),
                                          if (c.alarmEnabled)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withValues(alpha: 0.2),
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    _alarmPlaying
                                                        ? Icons
                                                            .notifications_active_rounded
                                                        : Icons.alarm_on_rounded,
                                                    color: Colors.white,
                                                    size: 15,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    _alarmPlaying
                                                        ? 'Alarm Active'
                                                        : 'Alarm',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        c.isGrouped
                                            ? '$greeting ${c.items.length} medicines scheduled'
                                            : "$greeting It's time for your scheduled medicine!",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                          height: 1.25,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Schedule: ${c.slotLabel} • Time: $formattedTime',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.88),
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_alarmPlaying) ...[
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: _stopAlarm,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: AppTheme.dangerRed,
                                    ),
                                    icon: const Icon(Icons.alarm_off_rounded),
                                    label: const Text('Stop Alarm'),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                for (final item in c.items) ...[
                                  _MedicineOccurrenceGlassCard(
                                    item: item,
                                    currentStatus: _localStatuses[item.logId],
                                    onTaken: _busy
                                        ? null
                                        : () =>
                                            _recordAction(item, 'completed'),
                                    onSkip: _busy
                                        ? null
                                        : () => _recordAction(item, 'skipped'),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                const SizedBox(height: 8),
                                if (c.items.length > 1) ...[
                                  FilledButton.icon(
                                    onPressed: _busy ? null : _markAllTaken,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: AppTheme.primaryTeal,
                                    ),
                                    icon: const Icon(Icons.done_all_rounded),
                                    label: const Text('Mark All Taken'),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                OutlinedButton.icon(
                                  onPressed: _busy ? null : _snooze,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.65),
                                    ),
                                  ),
                                  icon: const Icon(Icons.snooze_rounded),
                                  label: Text(
                                    c.alarmEnabled
                                        ? 'Snooze Alarm ($snoozeMins min)'
                                        : 'Snooze ($snoozeMins min)',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassPanel extends StatelessWidget {
  final Widget child;
  const _GlassPanel({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.34),
              width: 1.3,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _MedicineOccurrenceGlassCard extends StatelessWidget {
  final ScheduledOccurrencePayloadItem item;
  final String? currentStatus;
  final VoidCallback? onTaken;
  final VoidCallback? onSkip;

  const _MedicineOccurrenceGlassCard({
    required this.item,
    required this.currentStatus,
    required this.onTaken,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final isTaken = currentStatus == 'completed' || currentStatus == 'taken';
    final isSkipped = currentStatus == 'skipped';

    final Color prevBadgeColor;
    switch (item.previousState) {
      case PreviousDoseState.taken:
        prevBadgeColor = const Color(0xFFDCFCE7);
      case PreviousDoseState.skipped:
      case PreviousDoseState.unconfirmed:
        prevBadgeColor = const Color(0xFFFEF3C7);
      case PreviousDoseState.none:
        prevBadgeColor = Colors.transparent;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppTheme.softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTeal.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.medication_rounded,
                      color: AppTheme.primaryTeal,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.medicineName,
                          style: const TextStyle(
                            color: AppTheme.textNavy,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (item.strength != null && item.strength!.isNotEmpty)
                          Text(
                            'Strength: ${item.strength}',
                            style: const TextStyle(
                              color: AppTheme.textSlate,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isTaken)
                    const Chip(
                      avatar: Icon(Icons.check_circle,
                          color: AppTheme.successGreen, size: 17),
                      label: Text('Taken'),
                    )
                  else if (isSkipped)
                    const Chip(
                      avatar: Icon(Icons.skip_next,
                          color: AppTheme.warningAmber, size: 17),
                      label: Text('Skipped'),
                    ),
                ],
              ),
              if (item.instructions != null &&
                  item.instructions!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Instructions: ${item.instructions}',
                  style: const TextStyle(
                    color: AppTheme.textNavy,
                    fontSize: 13.5,
                  ),
                ),
              ],
              if (item.previousSummary != null &&
                  item.previousSummary!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: prevBadgeColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.previousState == PreviousDoseState.taken
                            ? Icons.verified_outlined
                            : Icons.info_outline_rounded,
                        size: 17,
                        color: item.previousState == PreviousDoseState.taken
                            ? AppTheme.successGreen
                            : AppTheme.warningAmber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.previousSummary!,
                          style: const TextStyle(
                            color: AppTheme.textNavy,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onTaken,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(isTaken ? 'Confirmed Taken' : 'TAKEN'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: onSkip,
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
