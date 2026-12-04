import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import '../../core/config/constants.dart';
import '../../core/errors/app_exception.dart';

/// A verified number, and the proof to show the MGO server.
class VerifiedPhone {
  const VerifiedPhone(this.phone, this.idToken);

  /// Ten digits.
  final String phone;
  final String idToken;
}

abstract interface class PhoneAuth {
  /// Sends an SMS code to a ten digit number.
  Future<void> sendCode(String phone);

  Future<VerifiedPhone> confirm(String phone, String code);

  /// The number already verified on this device, or null.
  Future<VerifiedPhone?> current();

  Future<void> signOut();

  /// Tells the person where the latest code is to be found.
  String get codeNotice;
}

class FirebasePhoneAuth implements PhoneAuth {
  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  String get codeNotice => firebaseEmulator.isEmpty
      ? 'We sent a 6-digit code by SMS.'
      : 'No SMS is sent. Use code $localEmulatorOtp.';

  String? _phone;
  String? _verificationId;
  int? _resendToken;

  @override
  Future<void> sendCode(String phone) async {
    final sent = Completer<void>();
    void fail(Object error) {
      if (!sent.isCompleted) sent.completeError(error);
    }

    if (_phone != phone) _resendToken = null;
    _phone = phone;
    _verificationId = null;
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: '+91$phone',
        forceResendingToken: _resendToken,
        // Some Android phones read the SMS and sign in by themselves.
        verificationCompleted: (credential) async {
          try {
            await _auth.signInWithCredential(credential);
            if (!sent.isCompleted) sent.complete();
          } catch (error) {
            fail(error);
          }
        },
        verificationFailed: fail,
        codeSent: (id, resendToken) {
          _verificationId = id;
          _resendToken = resendToken;
          if (!sent.isCompleted) sent.complete();
        },
        codeAutoRetrievalTimeout: (id) => _verificationId = id,
      );
      await sent.future.timeout(const Duration(seconds: 75));
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    } on TimeoutException {
      throw const AppException(
        AppErrorKind.network,
        'The code could not be sent. Check your connection and try again.',
      );
    }
  }

  @override
  Future<VerifiedPhone> confirm(String phone, String code) async {
    final id = _verificationId;
    try {
      final automatic = await current();
      if (automatic != null && automatic.phone == phone) return automatic;
      if (id == null || _phone != phone) {
        throw const AppException(
          AppErrorKind.validation,
          'Request a new code to continue.',
        );
      }
      await _auth.signInWithCredential(
        PhoneAuthProvider.credential(
          verificationId: id,
          smsCode: await _emulatorCode(phone, code),
        ),
      );
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
    final verified = await current();
    if (verified == null) {
      throw const AppException(
        AppErrorKind.unknown,
        'Sign-in did not complete. Please try again.',
      );
    }
    return verified;
  }

  @override
  Future<VerifiedPhone?> current() async {
    final user = _auth.currentUser;
    final number = user?.phoneNumber;
    if (user == null || number == null || number.length < 10) return null;
    try {
      final token = await user.getIdToken(true);
      if (token == null) return null;
      return VerifiedPhone(number.substring(number.length - 10), token);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') throw _error(error);
      await _auth.signOut();
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    _phone = null;
    _verificationId = null;
    _resendToken = null;
    await _auth.signOut();
  }

  /// The emulator prints a random code. [localEmulatorOtp] stands in for it.
  Future<String> _emulatorCode(String phone, String code) async {
    if (firebaseEmulator.isEmpty || code != localEmulatorOtp) return code;
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.parse(
          'http://$firebaseEmulator/emulator/v1/projects/$firebaseProjectId/'
          'verificationCodes',
        ),
      );
      final response = await request.close();
      final body = jsonDecode(await utf8.decodeStream(response));
      final sent = (body['verificationCodes'] as List).cast<Map>().lastWhere(
        (entry) => entry['phoneNumber'] == '+91$phone',
        orElse: () => const {},
      )['code'];
      return sent is String && sent.isNotEmpty ? sent : code;
    } catch (_) {
      return code;
    } finally {
      client.close(force: true);
    }
  }

  AppException _error(FirebaseAuthException error) => switch (error.code) {
    'invalid-verification-code' => const AppException(
      AppErrorKind.validation,
      'Incorrect code. Check it and try again.',
    ),
    'session-expired' || 'invalid-verification-id' => const AppException(
      AppErrorKind.validation,
      'This code has expired. Request a new one.',
    ),
    'too-many-requests' || 'quota-exceeded' => const AppException(
      AppErrorKind.rateLimited,
      'Too many attempts. Please try again later.',
    ),
    'network-request-failed' => const AppException(
      AppErrorKind.network,
      'Cannot reach MGO. Check your connection and try again.',
    ),
    'invalid-phone-number' => const AppException(
      AppErrorKind.validation,
      'Enter a valid 10-digit mobile number.',
    ),
    _ => const AppException(
      AppErrorKind.unknown,
      'The number could not be verified. Please try again.',
    ),
  };
}
