import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/alarm_sound_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/reminder_intelligence.dart';
import '../../../core/widgets/medicare_ui.dart';
import '../../auth/domain/user_profile.dart';
import '../../medicines/domain/medicine.dart';
import '../../reminders/presentation/reminder_alert_screen.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  NotificationPermissionStatus? _permStatus;
  int? _pendingCount;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    final status = await NotificationService.instance.checkPermissionStatus();
    final pending = await NotificationService.instance.pendingNotificationCount();
    if (mounted) {
      setState(() {
        _permStatus = status;
        _pendingCount = pending;
      });
    }
  }

  Future<void> _requestPermissions() async {
    await NotificationService.instance.requestPermission();
    await _loadPermissions();
    if (mounted) {
      showMediCareSuccessSnackBar(
        context,
        'Permission check updated.',
      );
    }
  }

  Future<void> _saveProfile(UserProfile updated) async {
    await ref.read(authRepositoryProvider).saveProfile(updated);
  }

  Future<void> _pickAlarmSound(UserProfile profile) async {
    final sounds = await AlarmSoundService.instance.listAvailableSounds();
    if (!mounted) return;
    final selected = await showModalBottomSheet<AlarmSoundOption>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
              child: Text(
                'Alarm Sound',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final sound in sounds)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(
                  Icons.music_note_rounded,
                  color: AppTheme.primaryTeal,
                ),
                title: Text(sound.title),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Preview',
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      onPressed: () =>
                          AlarmSoundService.instance.previewSound(sound.uri),
                    ),
                    if (profile.alarmSoundId == sound.id)
                      const Icon(Icons.check_rounded,
                          color: AppTheme.primaryTeal),
                  ],
                ),
                onTap: () {
                  AlarmSoundService.instance.stopAlarmPlayback();
                  Navigator.pop(ctx, sound);
                },
              ),
          ],
        ),
      ),
    );
    await AlarmSoundService.instance.stopAlarmPlayback();
    if (selected != null) {
      await _saveProfile(
        profile.copyWith(
          alarmSoundId: selected.id,
          alarmSoundTitle: selected.title,
          alarmSoundUri: selected.uri,
          clearAlarmSoundUri: selected.uri == null,
        ),
      );
      if (mounted) {
        showMediCareSuccessSnackBar(
          context,
          'Alarm sound set to ${selected.title}.',
        );
      }
    }
  }

  Future<void> _pickSnoozeDuration(UserProfile profile) async {
    final selected = await showMediCareSelectionSheet<int>(
      context: context,
      title: 'Snooze Duration',
      currentValue: profile.snoozeDurationMinutes,
      options: const [
        (value: 5, label: '5 minutes'),
        (value: 10, label: '10 minutes'),
        (value: 15, label: '15 minutes'),
        (value: 30, label: '30 minutes'),
      ],
    );
    if (selected != null && selected != profile.snoozeDurationMinutes) {
      await _saveProfile(profile.copyWith(snoozeDurationMinutes: selected));
      if (mounted) {
        showMediCareSuccessSnackBar(
          context,
          'Snooze duration set to $selected minutes.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications & Alarms')),
      body: SafeArea(
        child: profile == null
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: MediCareSkeletonList(count: 4, itemHeight: 68),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const MediCareSectionHeading('Mandatory Alerts'),
                        MediCareGroupedSection(
                          children: [
                            MediCareCompactRow(
                              icon: Icons.notifications_active_outlined,
                              iconColor: AppTheme.successGreen,
                              title: 'Medicine Notifications',
                              value: 'Always enabled',
                              showChevron: false,
                              onTap: () {
                                showMediCareSuccessSnackBar(
                                  context,
                                  'Medicine notifications remain compulsory so you never miss scheduled reminders.',
                                );
                              },
                            ),
                            if (!kIsWeb && _permStatus != null) ...[
                              MediCareCompactRow(
                                icon: _permStatus!.notificationsGranted
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.warning_amber_rounded,
                                iconColor: _permStatus!.notificationsGranted
                                    ? AppTheme.successGreen
                                    : AppTheme.warningAmber,
                                title: 'Android Notification Permission',
                                value: _permStatus!.notificationsGranted
                                    ? 'Granted'
                                    : 'Tap to allow',
                                showChevron: !_permStatus!.notificationsGranted,
                                onTap: _requestPermissions,
                              ),
                              MediCareCompactRow(
                                icon: _permStatus!.exactAlarmsGranted
                                    ? Icons.alarm_on_rounded
                                    : Icons.schedule_rounded,
                                iconColor: _permStatus!.exactAlarmsGranted
                                    ? AppTheme.successGreen
                                    : AppTheme.warningAmber,
                                title: 'Exact Timing Permission',
                                value: _permStatus!.exactAlarmsGranted
                                    ? 'Granted'
                                    : 'Allow exact',
                                showChevron: !_permStatus!.exactAlarmsGranted,
                                onTap: _requestPermissions,
                              ),
                              if (_pendingCount != null)
                                MediCareCompactRow(
                                  icon: Icons.event_available_outlined,
                                  iconColor: _pendingCount! > 0
                                      ? AppTheme.successGreen
                                      : AppTheme.warningAmber,
                                  title: 'Pending Scheduled Alerts',
                                  value: '$_pendingCount queued',
                                  showChevron: false,
                                  onTap: _loadPermissions,
                                ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 22),
                        const MediCareSectionHeading('Optional Alarm'),
                        MediCareGroupedSection(
                          children: [
                            MediCareToggleRow(
                              icon: Icons.alarm_rounded,
                              title: 'Optional Alarm',
                              value: profile.optionalAlarmEnabled,
                              onChanged: (v) => _saveProfile(
                                profile.copyWith(optionalAlarmEnabled: v),
                              ),
                            ),
                            MediCareCompactRow(
                              icon: Icons.music_note_outlined,
                              title: 'Alarm Sound',
                              value: profile.alarmSoundTitle,
                              onTap: () => _pickAlarmSound(profile),
                            ),
                            MediCareToggleRow(
                              icon: Icons.vibration_rounded,
                              title: 'Vibration',
                              value: profile.vibrationEnabled,
                              onChanged: (v) => _saveProfile(
                                profile.copyWith(vibrationEnabled: v),
                              ),
                            ),
                            MediCareCompactRow(
                              icon: Icons.snooze_rounded,
                              title: 'Snooze Duration',
                              value: '${profile.snoozeDurationMinutes} min',
                              onTap: () => _pickSnoozeDuration(profile),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        const MediCareSectionHeading('Test & Preview'),
                        MediCareGroupedSection(
                          children: [
                            MediCareCompactRow(
                              icon: Icons.notifications_outlined,
                              title: 'Test Reminder',
                              value: profile.optionalAlarmEnabled
                                  ? 'Notification + Alarm'
                                  : 'Notification only',
                              onTap: () async {
                                await NotificationService.instance
                                    .requestPermission();
                                final status = await NotificationService
                                    .instance
                                    .checkPermissionStatus();
                                final meds =
                                    ref.read(medicinesProvider).value ??
                                        const [];
                                final logs =
                                    ref.read(reminderLogsProvider).value ??
                                        const [];
                                final now = DateTime.now();
                                final hhmm =
                                    '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
                                final sampleContent =
                                    ReminderIntelligence.buildSlotNotification(
                                  scheduledTime: now,
                                  timeStr: hhmm,
                                  medicines: meds.isNotEmpty
                                      ? [meds.first]
                                      : [
                                          Medicine(
                                            id: 'preview-med',
                                            ownerId: profile.uid,
                                            name: 'Your Scheduled Medicine',
                                            startDate: now,
                                            reminderTimes: [hhmm],
                                            alarmEnabled:
                                                profile.optionalAlarmEnabled,
                                          ),
                                        ],
                                  logs: logs,
                                  allowOptionalAlarms:
                                      profile.optionalAlarmEnabled,
                                  snoozeMinutes: profile.snoozeDurationMinutes,
                                  alarmSoundUri: profile.alarmSoundUri,
                                  vibrationEnabled: profile.vibrationEnabled,
                                );
                                await NotificationService.instance
                                    .showInstantTestNotification(
                                  content: sampleContent,
                                );
                                final err = NotificationService
                                    .instance.lastScheduleError;
                                final info = NotificationService
                                    .instance.lastScheduleInfo;
                                debugPrint(
                                  'Test Reminder Diagnostic -> notif=${status.notificationsGranted}, '
                                  'exact=${status.exactAlarmsGranted}, alarm=${profile.optionalAlarmEnabled}, '
                                  'info=$info, err=$err',
                                );
                                await _loadPermissions();
                                if (!mounted) return;
                                await showDialog<void>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Test Reminder Status'),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Notification Permission: ${status.notificationsGranted ? "Granted" : "Denied"}',
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Exact Alarm Permission: ${status.exactAlarmsGranted ? "Granted" : "Denied"}',
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Optional Alarm: ${profile.optionalAlarmEnabled ? "ON (Ringing)" : "OFF"}',
                                        ),
                                        if (info.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'Schedule Info: $info',
                                            style: Theme.of(ctx)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                        if (err != null) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'Scheduling Error: $err',
                                            style: TextStyle(
                                              color: Theme.of(ctx)
                                                  .colorScheme
                                                  .error,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    actions: [
                                      if (profile.optionalAlarmEnabled)
                                        TextButton(
                                          onPressed: () async {
                                            await AlarmSoundService.instance
                                                .stopAlarmPlayback();
                                            if (ctx.mounted) {
                                              Navigator.pop(ctx);
                                            }
                                          },
                                          child: const Text('Stop Test Alarm'),
                                        ),
                                      FilledButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('OK'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (!kIsWeb) ...[
                              MediCareCompactRow(
                                icon: Icons.timer_outlined,
                                iconColor: AppTheme.primaryTeal,
                                title: 'Schedule 10s Background Test',
                                value: profile.optionalAlarmEnabled
                                    ? 'Alarm + Alert'
                                    : 'Alert only',
                                onTap: () async {
                                  await NotificationService.instance
                                      .requestPermission();
                                  final meds =
                                      ref.read(medicinesProvider).value ??
                                          const [];
                                  final logs =
                                      ref.read(reminderLogsProvider).value ??
                                          const [];
                                  final target = DateTime.now()
                                      .add(const Duration(seconds: 10));
                                  final hhmm =
                                      '${target.hour.toString().padLeft(2, '0')}:${target.minute.toString().padLeft(2, '0')}';
                                  final sampleContent = ReminderIntelligence
                                      .buildSlotNotification(
                                    scheduledTime: target,
                                    timeStr: hhmm,
                                    medicines: meds.isNotEmpty
                                        ? [meds.first]
                                        : [
                                            Medicine(
                                              id: 'preview-med',
                                              ownerId: profile.uid,
                                              name: 'Your Scheduled Medicine',
                                              startDate: target,
                                              reminderTimes: [hhmm],
                                              alarmEnabled:
                                                  profile.optionalAlarmEnabled,
                                            ),
                                          ],
                                    logs: logs,
                                    allowOptionalAlarms:
                                        profile.optionalAlarmEnabled,
                                    snoozeMinutes:
                                        profile.snoozeDurationMinutes,
                                    alarmSoundUri: profile.alarmSoundUri,
                                    vibrationEnabled: profile.vibrationEnabled,
                                  );
                                  final count = await NotificationService
                                      .instance
                                      .scheduleQuickTestInSeconds(
                                    seconds: 10,
                                    content: sampleContent,
                                  );
                                  await _loadPermissions();
                                  if (mounted) {
                                    showMediCareSuccessSnackBar(
                                      context,
                                      '10s test scheduled ($count queued). Lock or close the app to verify.',
                                    );
                                  }
                                },
                              ),
                              MediCareCompactRow(
                                icon: Icons.schedule_send_outlined,
                                iconColor: AppTheme.primaryTeal,
                                title: 'Schedule 2-Minute Test Reminder',
                                value: profile.optionalAlarmEnabled
                                    ? 'Alarm + Alert'
                                    : 'Alert only',
                                onTap: () async {
                                  await NotificationService.instance
                                      .requestPermission();
                                  final meds =
                                      ref.read(medicinesProvider).value ??
                                          const [];
                                  final logs =
                                      ref.read(reminderLogsProvider).value ??
                                          const [];
                                  final target = DateTime.now()
                                      .add(const Duration(minutes: 2));
                                  final hhmm =
                                      '${target.hour.toString().padLeft(2, '0')}:${target.minute.toString().padLeft(2, '0')}';
                                  final sampleContent = ReminderIntelligence
                                      .buildSlotNotification(
                                    scheduledTime: target,
                                    timeStr: hhmm,
                                    medicines: meds.isNotEmpty
                                        ? [meds.first]
                                        : [
                                            Medicine(
                                              id: 'preview-med',
                                              ownerId: profile.uid,
                                              name: 'Your Scheduled Medicine',
                                              startDate: target,
                                              reminderTimes: [hhmm],
                                              alarmEnabled:
                                                  profile.optionalAlarmEnabled,
                                            ),
                                          ],
                                    logs: logs,
                                    allowOptionalAlarms:
                                        profile.optionalAlarmEnabled,
                                    snoozeMinutes:
                                        profile.snoozeDurationMinutes,
                                    alarmSoundUri: profile.alarmSoundUri,
                                    vibrationEnabled: profile.vibrationEnabled,
                                  );
                                  final count = await NotificationService
                                      .instance
                                      .scheduleQuickTestInSeconds(
                                    seconds: 120,
                                    content: sampleContent,
                                  );
                                  await _loadPermissions();
                                  if (mounted) {
                                    showMediCareSuccessSnackBar(
                                      context,
                                      '2-minute test scheduled ($count queued). Close the app to verify.',
                                    );
                                  }
                                },
                              ),
                            ],
                            MediCareCompactRow(
                              icon: Icons.auto_awesome_outlined,
                              iconColor: AppTheme.secondaryEmerald,
                              title: 'Preview Frosted-Glass Alert',
                              onTap: () {
                                final meds =
                                    ref.read(medicinesProvider).value ??
                                        const [];
                                final logs =
                                    ref.read(reminderLogsProvider).value ??
                                        const [];
                                final now = DateTime.now();
                                final hhmm =
                                    '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
                                final sampleContent =
                                    ReminderIntelligence.buildSlotNotification(
                                  scheduledTime: now,
                                  timeStr: hhmm,
                                  medicines: meds.isNotEmpty
                                      ? [meds.first]
                                      : [
                                          Medicine(
                                            id: 'preview-med',
                                            ownerId: profile.uid,
                                            name: 'Your Scheduled Medicine',
                                            startDate: now,
                                            reminderTimes: [hhmm],
                                            alarmEnabled:
                                                profile.optionalAlarmEnabled,
                                          ),
                                        ],
                                  logs: logs,
                                  allowOptionalAlarms:
                                      profile.optionalAlarmEnabled,
                                  snoozeMinutes: profile.snoozeDurationMinutes,
                                  alarmSoundUri: profile.alarmSoundUri,
                                  vibrationEnabled: profile.vibrationEnabled,
                                );
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ReminderAlertScreen(
                                      content: sampleContent,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            kIsWeb
                                ? AppConstants.webNotificationNotice
                                : 'Medicine notifications are always scheduled locally even without internet access. Optional alarms only ring for medicines where "Enable Alarm" is turned ON. Delivery depends on Android notification/exact-alarm permissions and device battery optimization settings.',
                            style: Theme.of(context).textTheme.bodySmall,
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
