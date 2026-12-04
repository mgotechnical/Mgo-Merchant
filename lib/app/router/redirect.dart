import '../../core/models/merchant.dart';
import '../../features/auth/providers/session_controller.dart';
import 'routes.dart';

const _signedOutRoutes = {Routes.login, Routes.otp, Routes.register};

/// Where the app must go for the current session, or null to stay.
String? sessionRedirect(SessionState state, String path) {
  if (state.restoring || state.error != null) {
    return path == Routes.splash ? null : Routes.splash;
  }
  // The legal documents can be read at any point.
  if (path == Routes.privacy || path == Routes.terms) return null;
  final session = state.session;
  if (session == null) {
    return _signedOutRoutes.contains(path) || path == Routes.support
        ? null
        : Routes.login;
  }
  if (!session.isActive) {
    // A verified number without access may ask MGO for it.
    final mayRequest =
        session.accountStatus == AccountStatus.registered ||
        session.accountStatus == AccountStatus.rejected;
    // Anyone who registered may delete it, unless MGO has to act first.
    final mayDelete =
        mayRequest || session.accountStatus == AccountStatus.pendingApproval;
    return path == Routes.accountStatus ||
            path == Routes.support ||
            mayDelete && path == Routes.deleteAccount ||
            mayRequest && path == Routes.register
        ? null
        : Routes.accountStatus;
  }
  final isEntry =
      path == Routes.splash ||
      path == Routes.accountStatus ||
      _signedOutRoutes.contains(path);
  return isEntry ? Routes.home : null;
}
