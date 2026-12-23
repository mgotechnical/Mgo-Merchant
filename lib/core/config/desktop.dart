import 'package:flutter/foundation.dart';

import 'app_mode.dart';

/// Windows, macOS and Linux have no phone sign-in or Firebase here. The live
/// app signs in through a web page instead, then continues as on a phone.
bool get isDesktopPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// True when this build signs in through the browser.
bool get usesBrowserSignIn => !isSampleMode && isDesktopPlatform;
