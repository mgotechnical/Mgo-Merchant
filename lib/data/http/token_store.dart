import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Tokens {
  const Tokens(this.accessToken, this.refreshToken);
  final String accessToken;
  final String refreshToken;
}

abstract interface class TokenStore {
  Future<Tokens?> read();
  Future<void> write(Tokens tokens);
  Future<void> clear();
}

/// Kept in the iOS Keychain or Android encrypted storage.
class SecureTokenStore implements TokenStore {
  static const _access = 'mgo_merchant_access';
  static const _refresh = 'mgo_merchant_refresh';
  static const _storage = FlutterSecureStorage();

  Tokens? _cached;
  var _loaded = false;

  @override
  Future<Tokens?> read() async {
    if (_loaded) return _cached;
    try {
      final access = await _storage.read(key: _access);
      final refresh = await _storage.read(key: _refresh);
      _cached = access == null || refresh == null
          ? null
          : Tokens(access, refresh);
    } catch (_) {
      // Unreadable after a device restore: sign in again.
      _cached = null;
    }
    _loaded = true;
    return _cached;
  }

  @override
  Future<void> write(Tokens tokens) async {
    _cached = tokens;
    _loaded = true;
    await _storage.write(key: _access, value: tokens.accessToken);
    await _storage.write(key: _refresh, value: tokens.refreshToken);
  }

  @override
  Future<void> clear() async {
    _cached = null;
    _loaded = true;
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
  }
}

/// For tests.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.value]);

  Tokens? value;

  @override
  Future<Tokens?> read() async => value;

  @override
  Future<void> write(Tokens tokens) async => value = tokens;

  @override
  Future<void> clear() async => value = null;
}
