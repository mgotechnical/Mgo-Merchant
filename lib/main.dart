import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'app/app.dart';
import 'core/config/app_mode.dart';
import 'core/config/desktop.dart';
import 'core/firebase/firebase_setup.dart';
import 'data/providers/repository_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!isDesktopPlatform) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  // Desktop signs in through the website, so it has no Firebase to set up.
  if (!isSampleMode && !usesBrowserSignIn) {
    try {
      await setUpFirebase();
    } catch (error) {
      debugPrint('Firebase setup failed: $error');
      runApp(const _SetupMissing());
      return;
    }
  }
  runApp(const AppRoot());
}

/// Holds the app's state, and starts it afresh after sign-out in live mode.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key, this.overrides = const []});

  /// Lets tests stand in for the camera and location.
  final List<Override> overrides;

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  var _generation = 0;

  void _restart() {
    // After the current frame, once the caller has finished.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) setState(() => _generation++);
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    key: ValueKey(_generation),
    // Screens offer their own retry, so failures are shown straight away.
    retry: (_, _) => null,
    overrides: [
      if (!isSampleMode) restartProvider.overrideWithValue(_restart),
      ...widget.overrides,
    ],
    child: const MerchantApp(),
  );
}

class _SetupMissing extends StatelessWidget {
  const _SetupMissing();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Sign-in is not set up in this build. Please contact MGO support.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
