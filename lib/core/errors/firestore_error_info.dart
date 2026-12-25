import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

enum FirestoreOperationType { create, update, delete, list, get, write }

class FirestoreErrorInfo {
  final String error;
  final FirestoreOperationType operationType;
  final String path;
  final Map<String, dynamic> authInfo;

  const FirestoreErrorInfo({
    required this.error,
    required this.operationType,
    required this.path,
    required this.authInfo,
  });

  factory FirestoreErrorInfo.fromException({
    required Object error,
    required FirestoreOperationType operationType,
    required String path,
  }) {
    final user = FirebaseAuth.instance.currentUser;
    return FirestoreErrorInfo(
      error: error.toString(),
      operationType: operationType,
      path: path,
      authInfo: {
        'userId': user?.uid,
        'email': user?.email,
        'emailVerified': user?.emailVerified,
        'isAnonymous': user?.isAnonymous,
      },
    );
  }

  String toJsonString() => jsonEncode({
        'error': error,
        'operationType': operationType.name,
        'path': path,
        'authInfo': authInfo,
      });

  static void logIfPermissionError(
    Object error,
    FirestoreOperationType op,
    String path,
  ) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('permission') || msg.contains('insufficient')) {
      final info = FirestoreErrorInfo.fromException(
        error: error,
        operationType: op,
        path: path,
      );
      debugPrint('FirestoreErrorInfo: ${info.toJsonString()}');
    }
  }
}

String friendlyAuthError(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'user-not-found':
        return 'No account found with that email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'weak-password':
        return 'Please choose a stronger password (at least 6 characters).';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'popup-closed-by-user':
      case 'cancelled':
        return 'Sign-in was cancelled.';
      case 'network-request-failed':
        return 'Network error. Please check your connection and try again.';
      case 'requires-recent-login':
        return 'For your security, please sign out and sign back in before deleting your account.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }
  return error.toString();
}
