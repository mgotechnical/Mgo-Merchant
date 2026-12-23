import '../../core/errors/app_exception.dart';
import '../../core/models/merchant.dart';
import 'api_client.dart';
import 'json.dart';
import 'token_store.dart';

/// One sign-in started in this app and finished on the MGO website.
class BrowserSignInAttempt {
  const BrowserSignInAttempt({
    required this.secret,
    required this.userCode,
    required this.loginUrl,
    required this.expiresAt,
    required this.pollEvery,
  });

  /// Known only to this app; it is what collects the session.
  final String secret;

  /// Shown here and on the web page, so the merchant can see they match.
  final String userCode;
  final Uri loginUrl;
  final DateTime expiresAt;
  final Duration pollEvery;
}

/// Sign-in where phone verification is not available (Windows): the merchant
/// proves their number on the MGO website while this app waits.
abstract interface class BrowserSignIn {
  Future<BrowserSignInAttempt> start();

  /// Null while the web page is not finished. Throws when the attempt has
  /// expired or was already used. Saves the session's tokens when it succeeds.
  Future<Session?> check(BrowserSignInAttempt attempt);
}

class HttpBrowserSignIn implements BrowserSignIn {
  HttpBrowserSignIn(this.api, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final ApiClient api;
  final DateTime Function() _now;

  TokenStore get _tokens => api.tokens;

  @override
  Future<BrowserSignInAttempt> start() async {
    final data = asMap(await api.post('/merchant/auth/desktop/start'));
    return BrowserSignInAttempt(
      secret: data['secret'] as String,
      userCode: data['userCode'] as String,
      loginUrl: Uri.parse(data['loginUrl'] as String),
      expiresAt: _now().add(
        Duration(seconds: (data['expiresInSeconds'] as num).toInt()),
      ),
      pollEvery: Duration(seconds: (data['pollSeconds'] as num).toInt()),
    );
  }

  @override
  Future<Session?> check(BrowserSignInAttempt attempt) async {
    final data = asMap(
      await api.post(
        '/merchant/auth/desktop/collect',
        data: {'secret': attempt.secret},
      ),
    );
    switch (data['status']) {
      case 'pending':
        return null;
      case 'approved':
        final tokens = asMap(data['tokens']);
        await _tokens.write(
          Tokens(
            tokens['accessToken'] as String,
            tokens['refreshToken'] as String,
          ),
        );
        return Session(
          phone: data['phone'] as String,
          accountStatus: AccountStatus.active,
          businessName: data['businessName'] as String?,
        );
      default:
        throw const AppException(
          AppErrorKind.validation,
          'This sign-in has expired. Start again.',
        );
    }
  }
}
