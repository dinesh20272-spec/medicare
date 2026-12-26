import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String email;
  final String displayName;
  final String language;
  final String timezone;
  final bool notificationsEnabled; // Mandatory; kept true for compatibility
  final bool optionalAlarmEnabled;
  final String alarmSoundId;
  final String alarmSoundTitle;
  final String? alarmSoundUri;
  final bool vibrationEnabled;
  final int snoozeDurationMinutes; // 5, 10, 15, or 30
  final bool onboardingCompleted;
  final String themeMode; // 'system', 'light', 'dark'
  final bool largeTextMode;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    this.language = 'English',
    this.timezone = 'Asia/Kolkata',
    this.notificationsEnabled = true,
    this.optionalAlarmEnabled = false,
    this.alarmSoundId = 'default_alarm',
    this.alarmSoundTitle = 'Default System Alarm',
    this.alarmSoundUri,
    this.vibrationEnabled = true,
    this.snoozeDurationMinutes = 10,
    this.onboardingCompleted = false,
    this.themeMode = 'system',
    this.largeTextMode = false,
    this.createdAt,
    this.updatedAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map, String uid) {
    final rawSnooze = (map['snoozeDurationMinutes'] as num?)?.toInt() ?? 10;
    final snooze =
        const [5, 10, 15, 30].contains(rawSnooze) ? rawSnooze : 10;
    return UserProfile(
      uid: uid,
      email: (map['email'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? '',
      language: (map['language'] as String?) ?? 'English',
      timezone: (map['timezone'] as String?) ?? 'Asia/Kolkata',
      notificationsEnabled: true, // Medicine notifications remain mandatory
      optionalAlarmEnabled: (map['optionalAlarmEnabled'] as bool?) ?? false,
      alarmSoundId: (map['alarmSoundId'] as String?) ?? 'default_alarm',
      alarmSoundTitle:
          (map['alarmSoundTitle'] as String?) ?? 'Default System Alarm',
      alarmSoundUri: map['alarmSoundUri'] as String?,
      vibrationEnabled: (map['vibrationEnabled'] as bool?) ?? true,
      snoozeDurationMinutes: snooze,
      onboardingCompleted: (map['onboardingCompleted'] as bool?) ?? false,
      themeMode: (map['themeMode'] as String?) ?? 'system',
      largeTextMode: (map['largeTextMode'] as bool?) ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap({bool isNew = false}) {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'language': language,
      'timezone': timezone,
      'notificationsEnabled': true,
      'optionalAlarmEnabled': optionalAlarmEnabled,
      'alarmSoundId': alarmSoundId,
      'alarmSoundTitle': alarmSoundTitle,
      'alarmSoundUri': alarmSoundUri,
      'vibrationEnabled': vibrationEnabled,
      'snoozeDurationMinutes': snoozeDurationMinutes,
      'onboardingCompleted': onboardingCompleted,
      'themeMode': themeMode,
      'largeTextMode': largeTextMode,
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  UserProfile copyWith({
    String? displayName,
    String? language,
    String? timezone,
    bool? notificationsEnabled,
    bool? optionalAlarmEnabled,
    String? alarmSoundId,
    String? alarmSoundTitle,
    String? alarmSoundUri,
    bool clearAlarmSoundUri = false,
    bool? vibrationEnabled,
    int? snoozeDurationMinutes,
    bool? onboardingCompleted,
    String? themeMode,
    bool? largeTextMode,
  }) {
    return UserProfile(
      uid: uid,
      email: email,
      displayName: displayName ?? this.displayName,
      language: language ?? this.language,
      timezone: timezone ?? this.timezone,
      notificationsEnabled: true,
      optionalAlarmEnabled: optionalAlarmEnabled ?? this.optionalAlarmEnabled,
      alarmSoundId: alarmSoundId ?? this.alarmSoundId,
      alarmSoundTitle: alarmSoundTitle ?? this.alarmSoundTitle,
      alarmSoundUri:
          clearAlarmSoundUri ? null : (alarmSoundUri ?? this.alarmSoundUri),
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      snoozeDurationMinutes:
          snoozeDurationMinutes ?? this.snoozeDurationMinutes,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      themeMode: themeMode ?? this.themeMode,
      largeTextMode: largeTextMode ?? this.largeTextMode,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
