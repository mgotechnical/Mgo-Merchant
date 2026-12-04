import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../../data/http/api_client.dart';
import '../../data/http/notification_mapper.dart';

abstract interface class PushService {
  /// Registers this phone for the signed-in merchant. [open] shows the screen
  /// a tapped notification is about; [received] runs when one arrives.
  Future<void> start({
    required void Function(String route) open,
    required void Function() received,
  });

  Future<String?> token();

  Future<void> stop();
}

/// Sample mode has no server to send notifications.
class NoPushService implements PushService {
  const NoPushService();

  @override
  Future<void> start({
    required void Function(String route) open,
    required void Function() received,
  }) async {}

  @override
  Future<String?> token() async => null;

  @override
  Future<void> stop() async {}
}

/// Push is a convenience: any failure here leaves the app fully usable. It needs
/// the real Firebase project, and on iOS an Apple push key and a real phone.
class FirebasePushService implements PushService {
  FirebasePushService(this.api);

  final ApiClient api;
  final _subscriptions = <StreamSubscription<Object?>>[];
  String? _token;

  static const _deviceKey = 'mgo_merchant_device';

  Future<String> _deviceId() async {
    const storage = FlutterSecureStorage();
    final saved = await storage.read(key: _deviceKey);
    if (saved != null) return saved;
    final id = const Uuid().v4();
    await storage.write(key: _deviceKey, value: id);
    return id;
  }

  Future<void> _register(String token) async {
    _token = token;
    await api.put(
      '/merchant/device-token',
      data: {
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'IOS'
            : 'ANDROID',
        'deviceId': await _deviceId(),
      },
    );
  }

  @override
  Future<void> start({
    required void Function(String route) open,
    required void Function() received,
  }) async {
    await stop();
    void follow(RemoteMessage message) {
      final route = notificationTarget(message.data).$2;
      if (route != null) open(route);
    }

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      _subscriptions
        ..add(FirebaseMessaging.onMessage.listen((_) => received()))
        ..add(FirebaseMessaging.onMessageOpenedApp.listen(follow))
        ..add(
          messaging.onTokenRefresh.listen(
            (token) => _register(token).catchError((_) {}),
          ),
        );
      // The notification that opened the app from closed.
      final first = await messaging.getInitialMessage();
      if (first != null) follow(first);
      final token = await messaging.getToken();
      if (token != null) await _register(token);
    } catch (error) {
      debugPrint('Push notifications are not available: ${error.runtimeType}');
    }
  }

  @override
  Future<String?> token() async => _token;

  @override
  Future<void> stop() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }
}
