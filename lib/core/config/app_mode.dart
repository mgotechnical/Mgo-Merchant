import 'package:flutter/foundation.dart';

/// How the app gets its data: made-up sample data (debug and tests) or the
/// MGO server. A release build is always live, so a Play Store package cannot
/// ship the demo. Debug builds use the server when built with
/// `--dart-define=APP_MODE=live`.
/// The server address and emulator settings live in `constants.dart`.
enum AppMode { sample, live }

const _mode = String.fromEnvironment('APP_MODE', defaultValue: 'sample');

const appMode = kReleaseMode || _mode == 'live' ? AppMode.live : AppMode.sample;

bool get isSampleMode => appMode == AppMode.sample;
