import '../../core/errors/app_exception.dart';
import 'phone_auth.dart';

/// For platforms with no phone verification. Nothing is ever verified here, so
/// the app falls back to the session saved by browser sign-in.
class UnavailablePhoneAuth implements PhoneAuth {
  const UnavailablePhoneAuth();

  static const _unavailable = AppException(
    AppErrorKind.unknown,
    'Phone verification is not available on this device.',
  );

  @override
  String get codeNotice => '';

  @override
  Future<void> sendCode(String phone) => throw _unavailable;

  @override
  Future<VerifiedPhone> confirm(String phone, String code) =>
      throw _unavailable;

  @override
  Future<VerifiedPhone?> current() async => null;

  @override
  Future<void> signOut() async {}
}
