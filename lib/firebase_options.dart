/// Firebase options for the same project as Customer-Mobile: `mygoldonline`.
///
/// Android values match `android/app/google-services.json` for `com.mgo.merchant`.
/// The customer app uses a different Android app id (`con.mygoldonline.app`) in
/// this same project, so those two ids must not be swapped.
///
/// iOS values match `ios/Runner/GoogleService-Info.plist` for `com.mygoldonline.merchant`.
/// Android stays `com.mgo.merchant`.
library;

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  const DefaultFirebaseOptions._();

  static bool get isConfigured => _tryCurrentPlatform() != null;

  static FirebaseOptions get currentPlatform {
    final options = _tryCurrentPlatform();
    if (options == null) {
      throw UnsupportedError(
        'Firebase is not configured for this platform. '
        'Android uses project mygoldonline. iOS uses '
        'GoogleService-Info.plist for com.mygoldonline.merchant.',
      );
    }
    return options;
  }

  static FirebaseOptions? _tryCurrentPlatform() {
    if (kIsWeb) return null;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return null;
    }
  }

  /// Same project, API key, and sender as Customer-Mobile Android.
  /// App id is the `com.mgo.merchant` client in google-services.json.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCKEgtL02SF0m1BJLj0yHxNNxa8fTgkB9M',
    appId: '1:892491148110:android:035a080c62a8ab3719cc1f',
    messagingSenderId: '892491148110',
    projectId: 'mygoldonline',
    storageBucket: 'mygoldonline.firebasestorage.app',
  );

  /// Matches the Apple identifier `com.mygoldonline.merchant` and
  /// ios/Runner/GoogleService-Info.plist.
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyD06HZm20L3fLquL-f4sJlupBpf4bjYJYM',
    appId: '1:892491148110:ios:8c598356bdccfb7219cc1f',
    messagingSenderId: '892491148110',
    projectId: 'mygoldonline',
    storageBucket: 'mygoldonline.firebasestorage.app',
    iosBundleId: 'com.mygoldonline.merchant',
  );
}
