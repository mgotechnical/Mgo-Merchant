import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/core/errors/app_exception.dart';
import 'package:mgo_merchant/core/models/merchant.dart';
import 'package:mgo_merchant/data/http/api_client.dart';
import 'package:mgo_merchant/data/http/browser_sign_in.dart';
import 'package:mgo_merchant/data/http/token_store.dart';

/// The server's browser sign-in endpoints.
class _Server implements HttpClientAdapter {
  var status = 'pending';
  final bodies = <Map?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    bodies.add(options.data is Map ? options.data as Map : null);
    final data = switch (options.path) {
      '/merchant/auth/desktop/start' => {
        'secret': 'secret-1',
        'userCode': 'ABCD-2345',
        'loginUrl': 'https://web.test/merchant-desktop-login?code=ABCD2345',
        'expiresInSeconds': 600,
        'pollSeconds': 2,
      },
      '/merchant/auth/desktop/collect' => status == 'approved'
          ? {
              'status': 'approved',
              'phone': '9876543210',
              'businessName': 'Shine Jewellers',
              'tokens': {'accessToken': 'access-1', 'refreshToken': 'refresh-1'},
            }
          : {'status': status},
      _ => throw StateError('Unexpected ${options.path}'),
    };
    return ResponseBody.fromString(
      jsonEncode({'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Server server;
  late MemoryTokenStore tokens;
  late HttpBrowserSignIn signIn;

  setUp(() {
    server = _Server();
    tokens = MemoryTokenStore();
    signIn = HttpBrowserSignIn(
      ApiClient(
        baseUrl: 'http://server.test/api/v1',
        tokens: tokens,
        adapter: server,
      ),
      now: () => DateTime(2026, 12, 23, 10),
    );
  });

  test('starting gives the code, the address to open and the deadline', () async {
    final attempt = await signIn.start();
    expect(attempt.userCode, 'ABCD-2345');
    expect(attempt.loginUrl.host, 'web.test');
    expect(attempt.expiresAt, DateTime(2026, 12, 23, 10, 10));
    expect(attempt.pollEvery, const Duration(seconds: 2));
  });

  test('nothing is signed in until the website approves', () async {
    final attempt = await signIn.start();
    expect(await signIn.check(attempt), isNull);
    expect(tokens.value, isNull);
    // Only the secret held by this app is sent, never the code.
    expect(server.bodies.last, {'secret': 'secret-1'});
  });

  test('approval saves the session and returns the merchant', () async {
    final attempt = await signIn.start();
    server.status = 'approved';
    final session = await signIn.check(attempt);
    expect(session?.phone, '9876543210');
    expect(session?.businessName, 'Shine Jewellers');
    expect(session?.accountStatus, AccountStatus.active);
    expect(tokens.value?.accessToken, 'access-1');
    expect(tokens.value?.refreshToken, 'refresh-1');
  });

  test('an expired or used attempt is reported, and signs nothing in', () async {
    final attempt = await signIn.start();
    server.status = 'expired';
    await expectLater(signIn.check(attempt), throwsA(isA<AppException>()));
    expect(tokens.value, isNull);
  });
}
