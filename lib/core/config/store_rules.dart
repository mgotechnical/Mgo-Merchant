import 'package:flutter/foundation.dart';

/// What the iOS app leaves out to follow the App Store Review Guidelines.
/// Android and the web are unchanged.
abstract final class StoreRules {
  /// The iPhone app has no plan screen and no way to one (guideline 3.1.1: it
  /// may not send merchants elsewhere to pay either). Decided by the platform,
  /// so it holds however the app was built and no server setting can undo it.
  /// To sell plans on iOS later, return false, submit the App Store products
  /// with a new version and test a purchase.
  static bool get subscriptionsRemoved =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// The iPhone app takes no payments of any kind for now, so banner
  /// promotions, which are only sold, are left out as well.
  static bool get promotionsRemoved =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
}
