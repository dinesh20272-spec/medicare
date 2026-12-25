import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String email;
  final String displayName;
  final String language;
  final String timezone;
  final bool notificationsEnabled;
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
    this.onboardingCompleted = false,
    this.themeMode = 'system',
    this.largeTextMode = false,
    this.createdAt,
    this.updatedAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map, String uid) {
    return UserProfile(
      uid: uid,
      email: (map['email'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? '',
      language: (map['language'] as String?) ?? 'English',
      timezone: (map['timezone'] as String?) ?? 'Asia/Kolkata',
      notificationsEnabled: (map['notificationsEnabled'] as bool?) ?? true,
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
      'notificationsEnabled': notificationsEnabled,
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
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      themeMode: themeMode ?? this.themeMode,
      largeTextMode: largeTextMode ?? this.largeTextMode,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
