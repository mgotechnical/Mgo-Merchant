import '../../features/auth/providers/session_controller.dart';
import 'routes.dart';

const _signedOutRoutes = {Routes.login, Routes.otp, Routes.register};

/// Where the app must go for the current session, or null to stay.
String? sessionRedirect(SessionState state, String path) {
  if (state.restoring || state.error != null) {
    return path == Routes.splash ? null : Routes.splash;
  }
  final session = state.session;
  if (session == null) {
    return _signedOutRoutes.contains(path) ? null : Routes.login;
  }
  if (!session.isActive) {
    return path == Routes.accountStatus || path == Routes.support
        ? null
        : Routes.accountStatus;
  }
  final isEntry =
      path == Routes.splash ||
      path == Routes.accountStatus ||
      _signedOutRoutes.contains(path);
  return isEntry ? Routes.home : null;
}
