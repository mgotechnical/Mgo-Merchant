import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/core/errors/app_exception.dart';
import 'package:mgo_merchant/core/models/merchant.dart';
import 'package:mgo_merchant/data/http/api_client.dart';
import 'package:mgo_merchant/data/http/http_address_repository.dart';
import 'package:mgo_merchant/data/http/http_auth_repository.dart';
import 'package:mgo_merchant/data/http/phone_auth.dart';
import 'package:mgo_merchant/data/http/server_phone_auth.dart';
import 'package:mgo_merchant/data/http/token_store.dart';

/// The MGO server, as far as sign-in goes.
class FakeServer implements HttpClientAdapter {
  String provider = 'MSG91';
  bool refusesProofs = false;
  final asked = <(String, Map<String, dynamic>?, Object?)>[];

  List<String> get paths => [for (final a in asked) a.$1];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final body = options.data is Map ? options.data as Map : null;
    asked.add((path, body?.cast(), options.headers['Authorization']));
    ResponseBody reply(Object? data, [int status = 200, String? message]) =>
        ResponseBody.fromString(
          jsonEncode({'data': data, 'message': ?message}),
          status,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
    return switch (path) {
      '/site-settings/public' => reply({
        'auth': {'otpProvider': provider},
      }),
      '/merchant/auth/otp/send' => reply({'provider': provider}),
      '/merchant/auth/otp/verify' when body?['otp'] != '482913' => reply(
        null,
        400,
        'Invalid OTP',
      ),
      '/merchant/auth/otp/verify' => reply({
        'phoneProof': 'proof-1',
        'expiresInSeconds': 3600,
      }),
      '/merchant/auth/firebase' when refusesProofs => reply(
        null,
        401,
        'Verify this number again to continue.',
      ),
      '/merchant/auth/firebase' => reply({
        'accountStatus': 'registered',
        'tokens': null,
      }),
      _ => reply({'enabled': false}),
    };
  }

  @override
  void close({bool force = false}) {}
}

class FakeFirebase implements PhoneAuth {
  final sent = <String>[];
  VerifiedPhone? verified;
  var signedOut = 0;

  @override
  String get codeNotice => 'by Firebase';

  @override
  Future<void> sendCode(String phone) async => sent.add(phone);

  @override
  Future<VerifiedPhone> confirm(String phone, String code) async =>
      verified = VerifiedPhone(phone, 'firebase-token');

  @override
  Future<VerifiedPhone?> current() async => verified;

  @override
  Future<void> signOut() async {
    signedOut++;
    verified = null;
  }
}

void main() {
  const phone = '9000000001';
  late FakeServer server;
  late FakeFirebase firebase;
  late MemoryProofStore proofs;
  late MemoryTokenStore tokens;
  late ApiClient api;
  late SwitchingPhoneAuth auth;
  late DateTime now;

  setUp(() {
    server = FakeServer();
    firebase = FakeFirebase();
    proofs = MemoryProofStore();
    tokens = MemoryTokenStore();
    now = DateTime(2026, 12, 1, 10);
    api = ApiClient(
      baseUrl: 'http://server.test/api/v1',
      tokens: tokens,
      adapter: server,
    );
    auth = SwitchingPhoneAuth(
      api,
      firebase: firebase,
      server: ServerPhoneAuth(api, proofs, now: () => now),
    );
  });

  // The default OTP is for customers only.
  for (final provider in ['FIREBASE', 'DEV_FIXED']) {
    test('Firebase sends the code while $provider is chosen', () async {
      server.provider = provider;
      await auth.sendCode(phone);

      expect(firebase.sent, [phone]);
      expect(server.paths, ['/site-settings/public']);
      expect(auth.codeNotice, 'by Firebase');
      expect((await auth.confirm(phone, '111111')).idToken, 'firebase-token');
    });
  }

  test('the server verifies the number while MSG91 is chosen', () async {
    firebase.verified = const VerifiedPhone('9000000009', 'old');
    await auth.sendCode(phone);
    expect(auth.codeNotice, 'We sent a 6-digit code to your number.');

    final verified = await auth.confirm(phone, '482913');

    expect(verified.idToken, 'proof-1');
    expect(firebase.sent, isEmpty);
    // The earlier number is no longer verified.
    expect(firebase.verified, isNull);
    expect((await auth.current())!.phone, phone);
  });

  test('the server also sends the code while WhatsApp is chosen', () async {
    server.provider = 'WHATSAPP';
    await auth.sendCode(phone);
    expect(firebase.sent, isEmpty);
    expect(auth.codeNotice, 'We sent a 6-digit code to your number.');
    final verified = await auth.confirm(phone, '482913');
    expect(verified.idToken, 'proof-1');
  });

  test('a switch is followed at the next code', () async {
    server.provider = 'FIREBASE';
    await auth.sendCode(phone);
    server.provider = 'MSG91';
    await auth.sendCode(phone);

    expect((await auth.confirm(phone, '482913')).idToken, 'proof-1');
    expect(firebase.sent, [phone]);
  });

  test('a wrong code is explained', () async {
    await auth.sendCode(phone);
    await expectLater(
      auth.confirm(phone, '000000'),
      throwsA(
        isA<AppException>().having(
          (e) => e.message,
          'message',
          'Incorrect code. Check it and try again.',
        ),
      ),
    );
    expect(proofs.value, isNull);
  });

  test('the proof runs out and signing out forgets it', () async {
    await auth.sendCode(phone);
    await auth.confirm(phone, '482913');
    now = now.add(const Duration(minutes: 58));
    expect(await auth.current(), isNotNull);
    now = now.add(const Duration(minutes: 2));
    expect(await auth.current(), isNull);

    await auth.confirm(phone, '482913');
    await auth.signOut();
    expect(proofs.value, isNull);
    expect(firebase.signedOut, greaterThan(0));
  });

  test('a refused proof leads back to sign-in, not to an error', () async {
    final repository = HttpAuthRepository(
      api,
      auth,
      deviceToken: () async => null,
    );
    await repository.requestOtp(phone);
    final session = await repository.verifyOtp(phone, '482913');
    expect(session.accountStatus, AccountStatus.registered);

    server.refusesProofs = true;
    expect(await repository.restoreSession(), isNull);
    expect(proofs.value, isNull);
  });

  test('sign-in requests carry no old session', () async {
    await tokens.write(const Tokens('old-access', 'old-refresh'));
    await auth.sendCode(phone);
    await auth.confirm(phone, '482913');
    expect([for (final a in server.asked) a.$3], everyElement(isNull));
  });

  test(
    'address search uses the session, or the proof before there is one',
    () async {
      final addresses = HttpAddressRepository(api, auth);
      await auth.sendCode(phone);
      await auth.confirm(phone, '482913');
      server.asked.clear();

      await addresses.suggest('Market', 'session-0001');
      expect(server.paths.single, '/merchant/auth/places/suggest');
      expect(server.asked.single.$2!['idToken'], 'proof-1');

      // Signed in: the proof may have run out, and is not needed.
      await tokens.write(const Tokens('access', 'refresh'));
      await proofs.clear();
      server.asked.clear();
      await addresses.suggest('Market', 'session-0001');
      expect(server.paths.single, '/merchant/places/suggest');
      expect(server.asked.single.$2, isNot(contains('idToken')));
      expect(server.asked.single.$3, 'Bearer access');
    },
  );
}
