import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/errors/app_exception.dart';
import 'api_client.dart';
import 'json.dart';
import 'phone_auth.dart';

/// The server's proof that a number was verified on this device.
class StoredProof {
  const StoredProof(this.phone, this.token, this.expiresAt);

  final String phone;
  final String token;
  final DateTime expiresAt;
}

abstract interface class ProofStore {
  Future<StoredProof?> read();
  Future<void> write(StoredProof proof);
  Future<void> clear();
}

/// Kept in the iOS Keychain or Android encrypted storage.
class SecureProofStore implements ProofStore {
  const SecureProofStore();

  static const _key = 'mgo_merchant_phone_proof';
  static const _storage = FlutterSecureStorage();

  @override
  Future<StoredProof?> read() async {
    try {
      final saved = await _storage.read(key: _key);
      if (saved == null) return null;
      final data = jsonDecode(saved) as Map<String, dynamic>;
      return StoredProof(
        data['phone'] as String,
        data['token'] as String,
        DateTime.parse(data['expiresAt'] as String),
      );
    } catch (_) {
      // Unreadable after a device restore: verify the number again.
      return null;
    }
  }

  @override
  Future<void> write(StoredProof proof) => _storage.write(
    key: _key,
    value: jsonEncode({
      'phone': proof.phone,
      'token': proof.token,
      'expiresAt': proof.expiresAt.toIso8601String(),
    }),
  );

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// For tests.
class MemoryProofStore implements ProofStore {
  StoredProof? value;

  @override
  Future<StoredProof?> read() async => value;

  @override
  Future<void> write(StoredProof proof) async => value = proof;

  @override
  Future<void> clear() async => value = null;
}

/// The MGO server sends the code, through MSG91.
class ServerPhoneAuth implements PhoneAuth {
  ServerPhoneAuth(this.api, this.store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final ApiClient api;
  final ProofStore store;
  final DateTime Function() _now;

  @override
  String get codeNotice => 'We sent a 6-digit code to your number.';

  @override
  Future<void> sendCode(String phone) async {
    await api.post('/merchant/auth/otp/send', data: {'phone': phone});
  }

  @override
  Future<VerifiedPhone> confirm(String phone, String code) async {
    final Map<String, dynamic> data;
    try {
      data = asMap(
        await api.post(
          '/merchant/auth/otp/verify',
          data: {'phone': phone, 'otp': code},
        ),
      );
    } on AppException catch (error) {
      throw switch (error.message) {
        'Invalid OTP' => const AppException(
          AppErrorKind.validation,
          'Incorrect code. Check it and try again.',
        ),
        'OTP has expired' || 'OTP already used' => const AppException(
          AppErrorKind.validation,
          'This code has expired. Request a new one.',
        ),
        _ => error,
      };
    }
    final token = data['phoneProof'] as String;
    // A minute early, so that it is not refused while on its way.
    final lifetime = Duration(
      seconds: (data['expiresInSeconds'] as num).toInt() - 60,
    );
    await store.write(StoredProof(phone, token, _now().add(lifetime)));
    return VerifiedPhone(phone, token);
  }

  @override
  Future<VerifiedPhone?> current() async {
    final proof = await store.read();
    if (proof == null) return null;
    if (!proof.expiresAt.isAfter(_now())) {
      await store.clear();
      return null;
    }
    return VerifiedPhone(proof.phone, proof.token);
  }

  @override
  Future<void> signOut() => store.clear();
}

/// Verifies numbers the way MGO's administrator has chosen, which is asked each
/// time a code is requested. A merchant account is only ever opened with a code
/// texted to its number: through MSG91 or WhatsApp when chosen, otherwise through
/// Firebase, so the default OTP offered to customers never applies here.
class SwitchingPhoneAuth implements PhoneAuth {
  SwitchingPhoneAuth(this.api, {required this.firebase, required this.server});

  final ApiClient api;
  final PhoneAuth firebase;
  final PhoneAuth server;

  /// Whichever sent the latest code.
  PhoneAuth? _sender;

  @override
  String get codeNotice => (_sender ?? firebase).codeNotice;

  @override
  Future<void> sendCode(String phone) async {
    final settings = asMap(await api.get('/site-settings/public'));
    final provider = (settings['auth'] as Map?)?['otpProvider'];
    final sender =
        provider == 'MSG91' || provider == 'WHATSAPP' ? server : firebase;
    await sender.sendCode(phone);
    _sender = sender;
  }

  @override
  Future<VerifiedPhone> confirm(String phone, String code) async {
    final sender = _sender;
    if (sender == null) {
      throw const AppException(
        AppErrorKind.validation,
        'Request a new code to continue.',
      );
    }
    final verified = await sender.confirm(phone, code);
    // Only one number stays verified on this device.
    await (identical(sender, server) ? firebase : server).signOut();
    return verified;
  }

  @override
  Future<VerifiedPhone?> current() async =>
      await server.current() ?? await firebase.current();

  @override
  Future<void> signOut() async {
    _sender = null;
    await server.signOut();
    await firebase.signOut();
  }
}
