import '../../core/errors/app_exception.dart';
import '../../core/models/merchant.dart';
import '../../core/models/registration.dart';
import '../../core/utils/clock.dart';
import '../repositories/repositories.dart';

class SampleAccount {
  const SampleAccount(this.phone, this.status, [this.reason]);
  final String phone;
  final AccountStatus status;
  final String? reason;
}

/// Pretend sign-in. No SMS is sent, no token is issued and nothing is stored,
/// so restarting the app returns to the login screen.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this.clock, this.latency);

  static const sampleCode = '123456';
  static const resendAfter = Duration(seconds: 30);
  static const codeLifetime = Duration(minutes: 5);
  static const maxAttempts = 5;

  static const accounts = [
    SampleAccount('9000000001', AccountStatus.active),
    SampleAccount(
      '9000000002',
      AccountStatus.pendingApproval,
      'MGO is reviewing your business details.',
    ),
    SampleAccount(
      '9000000003',
      AccountStatus.rejected,
      'The business address proof did not match. Contact MGO support to '
          'resubmit it.',
    ),
    SampleAccount(
      '9000000004',
      AccountStatus.suspended,
      'Your account is suspended while MGO reviews a customer complaint.',
    ),
    SampleAccount(
      '9000000005',
      AccountStatus.deactivated,
      'This merchant account was closed.',
    ),
  ];

  final Clock clock;
  final Duration latency;
  final _sentAt = <String, DateTime>{};
  final _attempts = <String, int>{};

  static bool isValidPhone(String phone) =>
      RegExp(r'^[6-9]\d{9}$').hasMatch(phone);

  Future<void> _wait() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
  }

  @override
  String get codeNotice => 'No SMS is sent. Use sample code $sampleCode.';

  @override
  Future<void> requestOtp(String phone) async {
    await _wait();
    if (!isValidPhone(phone)) {
      throw const AppException(
        AppErrorKind.validation,
        'Enter a valid 10-digit mobile number.',
      );
    }
    final previous = _sentAt[phone];
    final now = clock.nowUtc();
    if (previous == null || now.difference(previous) >= resendAfter) {
      _sentAt[phone] = now;
      _attempts[phone] = 0;
    }
  }

  @override
  Future<Session> verifyOtp(String phone, String code) async {
    await _wait();
    final sent = _sentAt[phone];
    if (sent == null) {
      throw const AppException(
        AppErrorKind.validation,
        'Request a new code to continue.',
      );
    }
    if (clock.nowUtc().difference(sent) > codeLifetime) {
      _sentAt.remove(phone);
      throw const AppException(
        AppErrorKind.validation,
        'This code has expired. Request a new one.',
      );
    }
    if (code != sampleCode) {
      final used = (_attempts[phone] ?? 0) + 1;
      _attempts[phone] = used;
      if (used >= maxAttempts) {
        _sentAt.remove(phone);
        throw const AppException(
          AppErrorKind.rateLimited,
          'Too many incorrect attempts. Request a new code.',
        );
      }
      final left = maxAttempts - used;
      throw AppException(
        AppErrorKind.validation,
        'Incorrect code. $left ${left == 1 ? 'attempt' : 'attempts'} left.',
      );
    }
    _sentAt.remove(phone);
    return _sessionFor(phone);
  }

  Session _sessionFor(String phone) {
    for (final account in accounts) {
      if (account.phone == phone) {
        return Session(
          phone: phone,
          accountStatus: account.status,
          statusReason: account.reason,
          businessName: 'Sri Lakshmi Jewellers (Sample)',
        );
      }
    }
    return Session(
      phone: phone,
      accountStatus: AccountStatus.registered,
      statusReason: 'This number is not registered as an MGO merchant.',
    );
  }

  @override
  Future<void> register(MerchantRegistration registration) async {
    await _wait();
    final errors = registration.validate();
    if (errors.isNotEmpty) {
      throw AppException(
        AppErrorKind.validation,
        errors.values.first,
        fieldErrors: errors,
      );
    }
  }

  @override
  Future<Session?> restoreSession() async {
    await _wait();
    return null;
  }

  @override
  Future<Session> refresh(Session session) async {
    await _wait();
    return _sessionFor(session.phone);
  }

  @override
  Future<void> deleteAccount(Session session) async {
    await _wait();
    await signOut();
  }

  @override
  Future<void> signOut() async {
    _sentAt.clear();
    _attempts.clear();
  }
}
