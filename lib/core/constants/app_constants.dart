class AppConstants {
  AppConstants._();

  static const String appName = 'MediCare';
  static const String tagline = 'Never forget your medicines.';
  static const String supportEmail = 'medicare.customercaree@gmail.com';
  static const String supportApiBaseUrl = 'https://medicare-app.cloud.run';

  static const String medicalDisclaimer =
      'MediCare is a personal medicine reminder and tracking tool only. '
      'It does not provide medical advice, diagnosis, or treatment, and never '
      'recommends medicines or dosage changes. Always follow your licensed '
      'healthcare provider’s instructions and verify scanned or spoken medicine '
      'names before saving.';

  static const String webNotificationNotice =
      'Browser notifications depend on your browser permissions and whether '
      'this tab or browser is open. A website cannot guarantee reminders when '
      'closed. For reliable background alarms, use the MediCare Android app.';

  static const List<String> supportedLanguages = [
    'English',
    'Hindi',
    'Spanish',
    'French',
    'German',
    'Tamil',
    'Telugu',
  ];

  static const List<String> commonTimezones = [
    'Asia/Kolkata',
    'America/New_York',
    'America/Chicago',
    'America/Denver',
    'America/Los_Angeles',
    'Europe/London',
    'Europe/Paris',
    'Europe/Berlin',
    'Asia/Singapore',
    'Asia/Tokyo',
    'Australia/Sydney',
    'UTC',
  ];

  static const String privacyPolicyText = '''
MediCare Privacy Policy

1. Data Isolation & Ownership
Your medicine schedules, reminder logs, and profile details are stored privately under your authenticated user account. Other users cannot access your records unless you explicitly invite them as a caregiver in Family Care.

2. Authentication
MediCare uses Firebase Authentication (Google Sign-In, Apple Sign-In where supported, and Email/Password). Passwords are never stored in plain text or in the application database.

3. Camera & Microphone
Camera access (for medicine label text recognition) and microphone access (for voice entry) are used only when you initiate a scan or voice input. Images and audio are processed on-device or via standard browser/OS speech services and are not sold or shared with third parties.

4. Account & Data Deletion
You can delete individual medicines or permanently delete your entire account and associated data at any time from Settings.
''';

  static const String termsAndConditionsText = '''
MediCare Terms & Conditions

1. Not a Medical Device
MediCare is strictly a reminder and personal tracking tool. It does not prescribe medicines, recommend dosages, or replace professional medical advice.

2. User Responsibility
You are responsible for verifying all medicine names, schedules, and instructions—especially when using camera OCR scanning or voice entry—against your prescription label.

3. Reminder Delivery
On Android, MediCare schedules local device notifications. Delivery depends on device battery optimization settings and notification permissions. On Web, reminders are displayed while the app is open and browser notifications cannot be guaranteed when the browser is closed.

4. Acceptable Use
You agree to use MediCare only for lawful personal or authorized caregiver tracking.
''';
}
