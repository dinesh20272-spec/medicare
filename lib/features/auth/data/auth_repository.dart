import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/errors/firestore_error_info.dart';
import '../domain/user_profile.dart';

class AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  bool _googleSignInInitialized = false;

  static const String _androidServerClientId =
      '154444889491-t60ik400ak6u8kcb5ga7qqsl969flsua.apps.googleusercontent.com';

  AuthRepository({
    required FirebaseAuth auth,
    required FirebaseFirestore firestore,
  })  : _auth = auth,
        _firestore = firestore;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithGoogle() async {
    final UserCredential cred;
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile');
      cred = await _auth.signInWithPopup(provider);
    } else {
      if (!_googleSignInInitialized) {
        await GoogleSignIn.instance.initialize(
          serverClientId: _androidServerClientId,
        );
        _googleSignInInitialized = true;
      }
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        throw FirebaseAuthException(
          code: 'missing-google-id-token',
          message: 'Google Sign-In did not return an ID token.',
        );
      }
      final oauthCred = GoogleAuthProvider.credential(idToken: idToken);
      cred = await _auth.signInWithCredential(oauthCred);
    }
    if (cred.user != null) {
      await _ensureUserDocument(cred.user!);
    }
    return cred;
  }

  Future<UserCredential> signInWithApple() async {
    final provider = OAuthProvider('apple.com')
      ..addScope('email')
      ..addScope('name');
    final cred = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    if (cred.user != null) {
      await _ensureUserDocument(cred.user!);
    }
    return cred;
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (cred.user != null) {
      await _ensureUserDocument(cred.user!);
    }
    return cred;
  }

  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (cred.user != null) {
      if (displayName != null && displayName.trim().isNotEmpty) {
        await cred.user!.updateDisplayName(displayName.trim());
      }
      await _ensureUserDocument(cred.user!, displayName: displayName?.trim());
    }
    return cred;
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  Future<void> reloadCurrentUser() async {
    await _auth.currentUser?.reload();
  }

  List<String> get linkedProviderIds {
    return _auth.currentUser?.providerData.map((p) => p.providerId).toList() ??
        const [];
  }

  Future<void> linkWithGoogle() async {
    final user = _auth.currentUser;
    if (user == null) return;
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile');
      await user.linkWithPopup(provider);
    } else {
      if (!_googleSignInInitialized) {
        await GoogleSignIn.instance.initialize(
          serverClientId: _androidServerClientId,
        );
        _googleSignInInitialized = true;
      }
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        throw FirebaseAuthException(
          code: 'missing-google-id-token',
          message: 'Google Sign-In did not return an ID token.',
        );
      }
      await user.linkWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    }
  }

  Future<void> _ensureUserDocument(User user, {String? displayName}) async {
    final path = 'users/${user.uid}';
    try {
      final docRef = _firestore.collection('users').doc(user.uid);
      final snap = await docRef.get();
      if (!snap.exists) {
        final profile = UserProfile(
          uid: user.uid,
          email: user.email ?? '',
          displayName: displayName ?? user.displayName ?? '',
          onboardingCompleted: false,
        );
        await docRef.set(profile.toMap(isNew: true));
      }
    } catch (e) {
      FirestoreErrorInfo.logIfPermissionError(
        e,
        FirestoreOperationType.write,
        path,
      );
      rethrow;
    }
  }

  Stream<UserProfile?> watchProfile(String uid) {
    final path = 'users/$uid';
    return _firestore.collection('users').doc(uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return UserProfile.fromMap(snap.data()!, uid);
    }).handleError((Object error) {
      FirestoreErrorInfo.logIfPermissionError(
        error,
        FirestoreOperationType.get,
        path,
      );
    });
  }

  Future<void> saveProfile(UserProfile profile) async {
    final path = 'users/${profile.uid}';
    try {
      await _firestore
          .collection('users')
          .doc(profile.uid)
          .set(profile.toMap(), SetOptions(merge: true));

      await _firestore
          .collection('users')
          .doc(profile.uid)
          .collection('settings')
          .doc('preferences')
          .set({
        'language': profile.language,
        'timezone': profile.timezone,
        'notificationsEnabled': true,
        'optionalAlarmEnabled': profile.optionalAlarmEnabled,
        'alarmSoundId': profile.alarmSoundId,
        'alarmSoundTitle': profile.alarmSoundTitle,
        'alarmSoundUri': profile.alarmSoundUri,
        'vibrationEnabled': profile.vibrationEnabled,
        'snoozeDurationMinutes': profile.snoozeDurationMinutes,
        'themeMode': profile.themeMode,
        'largeTextMode': profile.largeTextMode,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      FirestoreErrorInfo.logIfPermissionError(
        e,
        FirestoreOperationType.update,
        path,
      );
      rethrow;
    }
  }

  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final uid = user.uid;
    final userRef = _firestore.collection('users').doc(uid);

    for (final sub in ['medicines', 'reminders', 'settings', 'caregivers']) {
      final snap = await userRef.collection(sub).get();
      for (final doc in snap.docs) {
        await doc.reference.delete();
      }
    }
    await userRef.delete();
    await user.delete();
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
