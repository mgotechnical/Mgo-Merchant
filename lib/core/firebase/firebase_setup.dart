import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../config/constants.dart';

/// Live mode only.
///
/// With a local emulator, placeholder settings are enough and no SMS is sent.
/// Otherwise this uses the same `mygoldonline` project as Customer-Mobile.
Future<void> setUpFirebase() async {
  if (firebaseEmulator.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    return;
  }
  if (kReleaseMode) {
    throw StateError('The Firebase emulator cannot be used in a release.');
  }
  final ios = defaultTargetPlatform == TargetPlatform.iOS;
  await Firebase.initializeApp(
    options: FirebaseOptions(
      // Placeholders in the format the SDKs check (the key is 39
      // characters); they reach no real project.
      apiKey: 'AIzaSyEmulatorOnly000000000000000000000',
      appId: ios
          ? '1:000000000000:ios:0000000000000000000000'
          : '1:000000000000:android:0000000000000000000000',
      messagingSenderId: '000000000000',
      projectId: firebaseProjectId,
      iosBundleId: ios ? 'com.mygoldonline.merchant' : null,
    ),
  );
  final separator = firebaseEmulator.lastIndexOf(':');
  await FirebaseAuth.instance.useAuthEmulator(
    firebaseEmulator.substring(0, separator),
    int.parse(firebaseEmulator.substring(separator + 1)),
    // Keep the address as given: a phone on a USB cable uses 127.0.0.1.
    automaticHostMapping: false,
  );
  await FirebaseAuth.instance.setSettings(
    appVerificationDisabledForTesting: true,
  );
}
