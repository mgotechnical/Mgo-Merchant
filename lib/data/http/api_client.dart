import 'dart:async';

import 'package:dio/dio.dart';

import '../../core/errors/app_exception.dart';
import 'token_store.dart';

/// Talks to the MGO server: adds the sign-in token, renews it once when it
/// expires, unwraps `{data: ...}` and turns every failure into [AppException].
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokens,
    this.onSessionExpired,
    HttpClientAdapter? adapter,
  }) : _dio = Dio(_options(baseUrl)),
       _plain = Dio(_options(baseUrl)) {
    if (adapter != null) {
      _dio.httpClientAdapter = adapter;
      _plain.httpClientAdapter = adapter;
    }
  }

  static BaseOptions _options(String baseUrl) => BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    // Photo uploads on a slow connection take a while.
    sendTimeout: const Duration(minutes: 3),
    headers: {'Accept': 'application/json'},
  );

  final Dio _dio;

  /// Renews tokens without going through the retry logic.
  final Dio _plain;
  final TokenStore tokens;

  /// The server no longer accepts this sign-in.
  final void Function()? onSessionExpired;

  Future<bool>? _refreshing;

  /// Absolute address of a photo the server returned as `/uploads/...`.
  String mediaUrl(String path) => path.startsWith('http')
      ? path
      : Uri.parse(_dio.options.baseUrl).resolve(path).toString();

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send('GET', path, query: query);

  Future<dynamic> post(
    String path, {
    Object? data,
    String? idempotencyKey,
    ProgressCallback? onSendProgress,
  }) => _send(
    'POST',
    path,
    data: data,
    idempotencyKey: idempotencyKey,
    onSendProgress: onSendProgress,
  );

  Future<dynamic> patch(
    String path, {
    Object? data,
    ProgressCallback? onSendProgress,
  }) => _send('PATCH', path, data: data, onSendProgress: onSendProgress);

  Future<dynamic> put(String path, {Object? data}) =>
      _send('PUT', path, data: data);

  Future<dynamic> delete(String path, {Object? data}) =>
      _send('DELETE', path, data: data);

  /// The sign-in endpoints are called without a session.
  static bool _isPublic(String path) =>
      path == '/site-settings/public' ||
      path == '/merchant/auth/otp/send' ||
      path == '/merchant/auth/otp/verify' ||
      path == '/merchant/auth/firebase' ||
      path == '/merchant/auth/access-request' ||
      path == '/merchant/auth/delete-registration';

  Future<dynamic> _send(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    String? idempotencyKey,
    ProgressCallback? onSendProgress,
    bool retried = false,
  }) async {
    final session = _isPublic(path) ? null : await tokens.read();
    try {
      final response = await _dio.request<dynamic>(
        path,
        // A form can be sent only once, so each attempt gets a copy.
        data: data is FormData ? data.clone() : data,
        queryParameters: query == null
            ? null
            : {
                for (final e in query.entries)
                  if (e.value != null && e.value != '') e.key: e.value,
              },
        onSendProgress: onSendProgress,
        options: Options(
          method: method,
          headers: {
            if (session != null)
              'Authorization': 'Bearer ${session.accessToken}',
            'Idempotency-Key': ?idempotencyKey,
          },
        ),
      );
      final body = response.data;
      return body is Map ? body['data'] : null;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 && session != null && !retried) {
        if (await _refresh(session)) {
          return _send(
            method,
            path,
            data: data,
            query: query,
            idempotencyKey: idempotencyKey,
            onSendProgress: onSendProgress,
            retried: true,
          );
        }
      }
      throw toAppException(error);
    }
  }

  /// One renewal at a time, shared by every request that needs it.
  Future<bool> _refresh(Tokens used) => _refreshing ??= () async {
    try {
      final current = await tokens.read();
      if (current == null) return false;
      // Another request already renewed it.
      if (current.accessToken != used.accessToken) return true;
      final response = await _plain.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': current.refreshToken},
      );
      final next = (response.data['data'] as Map)['tokens'] as Map;
      await tokens.write(
        Tokens(next['accessToken'] as String, next['refreshToken'] as String),
      );
      return true;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      // Keep the session through a network failure or a server fault.
      if (status != 401 && status != 403) throw toAppException(error);
      await tokens.clear();
      onSessionExpired?.call();
      return false;
    } finally {
      _refreshing = null;
    }
  }();

  static AppException toAppException(DioException error) {
    final status = error.response?.statusCode;
    if (status == null) {
      return const AppException(
        AppErrorKind.network,
        'Cannot reach MGO. Check your connection and try again.',
      );
    }
    final body = error.response?.data;
    final map = body is Map ? body : const {};
    final code = map['code'] as String?;
    final message = status >= 500 || map['message'] is! String
        ? 'Something went wrong. Please try again.'
        : map['message'] as String;
    final fields = <String, String>{};
    if (map['errors'] case final List errors) {
      for (final e in errors.whereType<Map>()) {
        fields.putIfAbsent('${e['field']}', () => '${e['message']}');
      }
    }
    final kind = switch (status) {
      400 || 422 => AppErrorKind.validation,
      401 || 403 => AppErrorKind.forbidden,
      404 => AppErrorKind.notFound,
      // Only an outdated copy or a duplicate is a conflict to resolve.
      409 =>
        code == 'VERSION_CONFLICT' || code == 'DUPLICATE_PHONE'
            ? AppErrorKind.conflict
            : AppErrorKind.forbidden,
      429 => AppErrorKind.rateLimited,
      _ => AppErrorKind.unknown,
    };
    return AppException(kind, message, fieldErrors: fields, code: code);
  }
}
