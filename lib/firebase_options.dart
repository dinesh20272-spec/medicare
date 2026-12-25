import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static const String firestoreDatabaseId = 'medicare-db';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBXu7pC6-7HUT6mQ-2K6fz3bXDYC-8Xzn8',
    appId: '1:154444889491:web:059f967466e688cb77fc66',
    messagingSenderId: '154444889491',
    projectId: 'ascendant-firmament-t4flp',
    authDomain: 'ascendant-firmament-t4flp.firebaseapp.com',
    storageBucket: 'ascendant-firmament-t4flp.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBJbTNT0HMb2qvwcxyEai3EicRS_idbiHU',
    appId: '1:154444889491:android:148a0799393521da77fc66',
    messagingSenderId: '154444889491',
    projectId: 'ascendant-firmament-t4flp',
    storageBucket: 'ascendant-firmament-t4flp.firebasestorage.app',
  );
}
