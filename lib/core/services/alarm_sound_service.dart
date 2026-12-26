import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AlarmSoundOption {
  final String id;
  final String title;
  final String? uri;

  const AlarmSoundOption({
    required this.id,
    required this.title,
    this.uri,
  });
}

class AlarmSoundService {
  AlarmSoundService._();
  static final AlarmSoundService instance = AlarmSoundService._();

  static const MethodChannel _channel =
      MethodChannel('com.medicare.app.medicare/alarm');

  static const List<AlarmSoundOption> fallbackOptions = [
    AlarmSoundOption(
      id: 'default_alarm',
      title: 'Default System Alarm',
    ),
    AlarmSoundOption(
      id: 'gentle_chime',
      title: 'Gentle Notification Tone',
    ),
  ];

  Future<List<AlarmSoundOption>> listAvailableSounds() async {
    if (kIsWeb) return fallbackOptions;
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('listAlarmSounds');
      if (raw == null || raw.isEmpty) return fallbackOptions;
      final options = <AlarmSoundOption>[];
      for (final item in raw) {
        if (item is Map) {
          final id = (item['id'] as String?) ?? 'default_alarm';
          final title = (item['title'] as String?) ?? 'Alarm Tone';
          final uri = item['uri'] as String?;
          options.add(
            AlarmSoundOption(
              id: id,
              title: title,
              uri: (uri != null && uri.isNotEmpty) ? uri : null,
            ),
          );
        }
      }
      return options.isNotEmpty ? options : fallbackOptions;
    } catch (_) {
      return fallbackOptions;
    }
  }

  Future<String?> getDefaultAlarmUri() async {
    if (kIsWeb) return null;
    try {
      final uri = await _channel.invokeMethod<String>('getDefaultAlarmUri');
      return (uri != null && uri.isNotEmpty) ? uri : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> previewSound(String? uri) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('previewAlarmSound', {'uri': uri ?? ''});
    } catch (_) {}
  }

  Future<void> startAlarmPlayback({
    String? uri,
    bool vibrate = true,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('startAlarmPlayback', {
        'uri': uri ?? '',
        'vibrate': vibrate,
      });
    } catch (_) {}
  }

  Future<void> stopAlarmPlayback() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('stopAlarmPlayback');
    } catch (_) {}
  }

  Future<bool> hasExactAlarmPermission() async {
    if (kIsWeb) return false;
    try {
      final res = await _channel.invokeMethod<bool>('hasExactAlarmPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> scheduleNativeAlarm({
    required int alarmId,
    required DateTime scheduledTime,
    required String title,
    required String body,
    String? soundUri,
    bool vibrate = true,
    int snoozeMinutes = 10,
  }) async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('scheduleNativeAlarm', {
        'alarmId': alarmId,
        'triggerAtMillis': scheduledTime.millisecondsSinceEpoch,
        'title': title,
        'body': body,
        'soundUri': soundUri ?? '',
        'vibrate': vibrate,
        'snoozeMinutes': snoozeMinutes,
      });
    } catch (e) {
      debugPrint('scheduleNativeAlarm error: $e');
      return null;
    }
  }

  Future<void> cancelNativeAlarm(int alarmId) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('cancelNativeAlarm', {
        'alarmId': alarmId,
      });
    } catch (_) {}
  }

  Future<void> cancelAllNativeAlarms() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('cancelAllNativeAlarms');
    } catch (_) {}
  }

  void setNotificationActionHandler(
    Future<void> Function(String method, String payload) handler,
  ) {
    if (kIsWeb) return;
    _channel.setMethodCallHandler((call) async {
      final arg = call.arguments;
      if (arg is String && arg.isNotEmpty) {
        await handler(call.method, arg);
      }
    });
  }

  Future<String?> consumeInitialNotificationPayload() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>(
        'consumeInitialNotificationPayload',
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> consumePendingTakenPayloads() async {
    if (kIsWeb) return const [];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'consumePendingTakenPayloads',
      );
      return raw?.whereType<String>().toList() ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<bool> showNativeNotificationNow({
    required int notifId,
    required String title,
    required String compactBody,
    required String bigBody,
    required String summary,
    required String payload,
    int snoozeMinutes = 10,
    bool alarmEnabled = false,
    String? soundUri,
    bool vibrate = true,
  }) async {
    if (kIsWeb) return false;
    try {
      final res = await _channel.invokeMethod<bool>('showNativeNotificationNow', {
        'notifId': notifId,
        'title': title,
        'compactBody': compactBody,
        'bigBody': bigBody,
        'summary': summary,
        'payload': payload,
        'snoozeMinutes': snoozeMinutes,
        'alarmEnabled': alarmEnabled,
        'soundUri': soundUri ?? '',
        'vibrate': vibrate,
      });
      return res ?? false;
    } catch (e) {
      debugPrint('showNativeNotificationNow error: $e');
      return false;
    }
  }

  Future<String?> scheduleNativeNotification({
    required int notifId,
    required DateTime scheduledTime,
    required String title,
    required String compactBody,
    required String bigBody,
    required String summary,
    required String payload,
    int snoozeMinutes = 10,
    bool alarmEnabled = false,
    String? soundUri,
    bool vibrate = true,
  }) async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('scheduleNativeNotification', {
        'notifId': notifId,
        'triggerAtMillis': scheduledTime.millisecondsSinceEpoch,
        'title': title,
        'compactBody': compactBody,
        'bigBody': bigBody,
        'summary': summary,
        'payload': payload,
        'snoozeMinutes': snoozeMinutes,
        'alarmEnabled': alarmEnabled,
        'soundUri': soundUri ?? '',
        'vibrate': vibrate,
      });
    } catch (e) {
      debugPrint('scheduleNativeNotification error: $e');
      return null;
    }
  }

  Future<void> cancelAllNativeNotifications() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('cancelAllNativeNotifications');
    } catch (_) {}
  }

  Future<int> getNativeNotificationCount() async {
    if (kIsWeb) return 0;
    try {
      return await _channel.invokeMethod<int>('getNativeNotificationCount') ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
