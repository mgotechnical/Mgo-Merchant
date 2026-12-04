import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/app/app.dart';
import 'package:mgo_merchant/app/router/app_router.dart';
import 'package:mgo_merchant/core/utils/clock.dart';
import 'package:mgo_merchant/data/providers/repository_providers.dart';
import 'package:mgo_merchant/features/auth/providers/session_controller.dart';

/// Friday 27 November 2026, 13:30 IST.
final testClock = FixedClock(DateTime.utc(2026, 11, 27, 8));

/// Loads the bundled fonts so layout matches a real device.
Future<void> loadAppFonts() async {
  Future<void> family(String name, List<String> paths) async {
    final loader = FontLoader(name);
    for (final path in paths) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await family('Inter', [
    for (final w in ['regular', '500', '600', '700'])
      'assets/fonts/inter-v20-latin-$w.ttf',
  ]);
  await family('PlayfairDisplay', [
    for (final w in ['600', '700'])
      'assets/fonts/playfair-display-v40-latin-$w.ttf',
  ]);
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    await family('MaterialIcons', [
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  }
}

void usePhone(WidgetTester tester, {Size size = const Size(402, 874)}) {
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  addTearDown(tester.view.reset);
}

/// Pumps frames without waiting for repeating animations to stop.
Future<void> settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class AppHarness {
  AppHarness(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  Future<void> signIn([String phone = '9000000001']) async {
    final session = container.read(sessionProvider.notifier);
    await session.requestOtp(phone);
    await session.verifyOtp(phone, '123456');
    await settle(tester);
  }

  Future<void> open(String location) async {
    container.read(routerProvider).push(location);
    await settle(tester);
  }

  Future<void> go(String location) async {
    container.read(routerProvider).go(location);
    await settle(tester);
  }
}

Future<AppHarness> pumpApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      clockProvider.overrideWithValue(testClock),
      mockLatencyProvider.overrideWithValue(Duration.zero),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const MerchantApp()),
  );
  await settle(tester);
  return AppHarness(tester, container);
}

/// Ticks the sign-in terms box. Sign-in and registration stay closed until then.
Future<void> acceptLoginTerms(WidgetTester tester) async {
  final finder = find.byKey(const ValueKey('login-accept'));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

/// Taps the first match after scrolling it into view.
Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).first;
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}
