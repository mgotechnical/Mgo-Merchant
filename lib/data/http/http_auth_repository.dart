import 'dart:convert';

import '../../core/errors/app_exception.dart';
import '../../core/models/merchant.dart';
import '../../core/models/registration.dart';
import '../../core/utils/phone.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';
import 'phone_auth.dart';
import 'token_store.dart';
import 'upload.dart';

/// The phone number is proved first; the MGO server decides what it may do.
class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this.api, this.phoneAuth, {required this.deviceToken});

  final ApiClient api;
  final PhoneAuth phoneAuth;

  /// This phone's push token, so sign-out can stop notifications to it.
  final Future<String?> Function() deviceToken;

  TokenStore get _tokens => api.tokens;

  @override
  String get codeNotice => phoneAuth.codeNotice;

  @override
  Future<void> requestOtp(String phone) async {
    if (!isValidIndianMobile(phone)) {
      throw const AppException(
        AppErrorKind.validation,
        'Enter a valid 10-digit mobile number.',
      );
    }
    await phoneAuth.sendCode(phone);
  }

  @override
  Future<Session> verifyOtp(String phone, String code) async =>
      _exchange(await phoneAuth.confirm(phone, code));

  /// Only an active merchant receives a session; others learn their status.
  Future<Session> _exchange(VerifiedPhone verified) async {
    final data = asMap(
      await api.post(
        '/merchant/auth/firebase',
        data: {'idToken': verified.idToken},
      ),
    );
    if (data['tokens'] case final Map tokens) {
      await _tokens.write(
        Tokens(
          tokens['accessToken'] as String,
          tokens['refreshToken'] as String,
        ),
      );
    } else {
      await _tokens.clear();
    }
    return Session(
      phone: verified.phone,
      accountStatus: _status(data['accountStatus']),
      statusReason: data['statusReason'] as String?,
      businessName: data['businessName'] as String?,
    );
  }

  static AccountStatus _status(Object? value) =>
      AccountStatus.values.firstWhere(
        (s) => s.name == value,
        orElse: () => AccountStatus.registered,
      );

  @override
  Future<void> register(MerchantRegistration registration) async {
    final verified = await phoneAuth.current();
    if (verified == null || verified.phone != registration.phone) {
      throw const AppException(
        AppErrorKind.forbidden,
        'Verify this number first: sign in with it, then register.',
      );
    }
    final form = await uploadForm(
      fields: {
        'idToken': verified.idToken,
        'businessName': registration.businessName.trim(),
        'ownerName': registration.ownerName.trim(),
        'email': registration.email.trim(),
        'addressLine': registration.addressLine.trim(),
        'city': registration.city.trim(),
        'state': registration.state.trim(),
        'pincode': registration.pincode.trim(),
        'gstNumber': registration.gstNumber.trim().toUpperCase(),
        'names': jsonEncode([for (final d in registration.documents) d.name]),
      },
      files: [
        for (final d in registration.documents) ('documents', d.file.path),
      ],
    );
    await api.post('/merchant/auth/access-request', data: form);
  }

  @override
  Future<Session?> restoreSession() async {
    if (await _tokens.read() != null) {
      try {
        final profile = asMap(await api.get('/merchant/profile'));
        return Session(
          phone: profile['phone'] as String,
          accountStatus: AccountStatus.active,
          businessName: profile['businessName'] as String?,
        );
      } on AppException catch (error) {
        // Suspended or expired: ask the server what this number is now.
        if (error.kind != AppErrorKind.forbidden) rethrow;
      }
    }
    return _fromVerifiedPhone();
  }

  /// The state of the number already verified on this device, or null when
  /// there is none the server still accepts.
  Future<Session?> _fromVerifiedPhone() async {
    final verified = await phoneAuth.current();
    if (verified == null) return null;
    try {
      return await _exchange(verified);
    } on AppException catch (error) {
      if (error.kind != AppErrorKind.forbidden) rethrow;
      // The proof is refused, for example after the sign-in method changed.
      await phoneAuth.signOut();
      return null;
    }
  }

  @override
  Future<Session> refresh(Session session) async {
    final proved = await _fromVerifiedPhone();
    if (proved != null) return proved;
    final restored = await restoreSession();
    if (restored != null) return restored;
    throw const AppException(
      AppErrorKind.forbidden,
      'Sign in again to check your status.',
    );
  }

  @override
  Future<void> deleteAccount(Session session) async {
    if (session.isActive) {
      final tokens = await _tokens.read();
      await api.post(
        '/merchant/account/delete',
        data: {'refreshToken': ?tokens?.refreshToken},
      );
    } else {
      final verified = await phoneAuth.current();
      if (verified == null) {
        throw const AppException(
          AppErrorKind.forbidden,
          'Sign in with this number again, then delete the registration.',
        );
      }
      await api.post(
        '/merchant/auth/delete-registration',
        data: {'idToken': verified.idToken},
      );
    }
    await _tokens.clear();
    await phoneAuth.signOut();
  }

  @override
  Future<void> signOut() async {
    final session = await _tokens.read();
    if (session != null) {
      try {
        await api.post(
          '/merchant/auth/logout',
          data: {
            'refreshToken': session.refreshToken,
            'deviceToken': ?await deviceToken(),
          },
        );
      } on AppException {
        // Signing out on this phone must work offline too.
      }
    }
    await _tokens.clear();
    await phoneAuth.signOut();
  }
}
