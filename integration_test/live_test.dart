// The app in live mode against a LOCAL server and the Firebase Auth emulator:
//
//   cd Backend && scripts/local/with-server.sh "cd ../Merchant-App && \
//     flutter test integration_test/live_test.dart -d <simulator id> \
//       --dart-define=APP_MODE=live \
//       --dart-define=API_BASE_URL=http://127.0.0.1:5099/api/v1 \
//       --dart-define=FIREBASE_EMULATOR=127.0.0.1:9099"
//
// Skipped in sample mode.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mgo_merchant/app/app.dart';
import 'package:mgo_merchant/app/router/app_router.dart';
import 'package:mgo_merchant/core/config/app_mode.dart';
import 'package:mgo_merchant/core/config/constants.dart';
import 'package:mgo_merchant/core/firebase/firebase_setup.dart';
import 'package:mgo_merchant/core/location/location_service.dart';
import 'package:mgo_merchant/core/media/photo_picker_service.dart';
import 'package:mgo_merchant/core/models/listing.dart';
import 'package:mgo_merchant/data/http/token_store.dart';
import 'package:mgo_merchant/data/providers/repository_providers.dart';
import 'package:mgo_merchant/main.dart';

const phone = '9000000001';

/// Optional folder on this Mac for screenshots (simulator only).
const shots = String.fromEnvironment('SHOTS');

class FixedLocation implements LocationService {
  @override
  Future<(double, double)> current() async => (17.385, 78.4867);
}

class TestPhoto implements PhotoPickerService {
  @override
  Future<List<FileImageRef>> pick(
    PhotoSource source, {
    required int limit,
    bool portrait = true,
    bool crop = true,
    bool wide = false,
  }) async {
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
      'hgGAWjR9awAAAABJRU5ErkJggg==',
    );
    final file = File('${Directory.systemTemp.path}/mgo-live-photo.png');
    await file.writeAsBytes(bytes);
    return [FileImageRef(file.path, bytes.length)];
  }
}

/// The code the emulator "sent" to [phone].
Future<String> smsCode() async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        'http://$firebaseEmulator/emulator/v1/projects/$firebaseProjectId/'
        'verificationCodes',
      ),
    );
    final response = await request.close();
    final body = jsonDecode(await response.transform(utf8.decoder).join());
    return (body['verificationCodes'] as List).cast<Map>().lastWhere(
          (c) => c['phoneNumber'] == '+91$phone',
        )['code']
        as String;
  } finally {
    client.close();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'sign in, set the shop location, submit a listing, sign out',
    skip: isSampleMode,
    (tester) async {
      await setUpFirebase();
      // Start signed out, whatever an earlier run left behind.
      await FirebaseAuth.instance.signOut();
      await SecureTokenStore().clear();

      await tester.pumpWidget(
        AppRoot(
          overrides: [
            locationServiceProvider.overrideWithValue(FixedLocation()),
            photoPickerProvider.overrideWithValue(TestPhoto()),
          ],
        ),
      );

      Future<void> settle([int frames = 8]) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> waitFor(Finder finder) async {
        for (var i = 0; i < 300; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (finder.evaluate().isNotEmpty) return;
        }
        final shown = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data)
            .nonNulls
            .join(' | ');
        fail('Timed out waiting for $finder. On screen: $shown');
      }

      Future<void> tap(Finder finder) async {
        await waitFor(finder);
        await tester.ensureVisible(finder.first);
        await settle();
        await tester.tap(finder.first);
        await settle();
      }

      ProviderContainer container() =>
          ProviderScope.containerOf(tester.element(find.byType(MerchantApp)));

      Future<void> open(String route) async {
        container().read(routerProvider).push(route);
        await settle();
      }

      Future<void> go(String route) async {
        container().read(routerProvider).go(route);
        await settle();
      }

      Future<void> snap(String name) async {
        if (shots.isEmpty) return;
        await settle(10);
        final view = tester.binding.renderViews.first;
        final layer = view.debugLayer! as OffsetLayer;
        final image = await layer.toImage(
          Offset.zero & view.size * view.flutterView.devicePixelRatio,
          pixelRatio: 1 / 2,
        );
        final data = await image.toByteData(format: ImageByteFormat.png);
        await File('$shots/$name.png').writeAsBytes(data!.buffer.asUint8List());
      }

      // Sign in with the code from the emulator.
      await waitFor(find.text('Send code'));
      expect(find.text('Use a sample account'), findsNothing);
      await tester.enterText(find.byType(TextField), phone);
      await tap(find.byKey(const ValueKey('login-accept')));
      await tap(find.text('Send code'));
      await waitFor(find.text('Verify code'));
      for (final digit in (await smsCode()).split('')) {
        await tester.tap(find.text(digit).last);
        await tester.pump();
      }
      await tap(find.text('Verify'));
      await waitFor(find.text('Welcome back!'));

      // Shop location.
      await open('/profile/edit');
      await tap(find.text('Use current location'));
      await waitFor(find.textContaining('Set at 17.38500'));
      await tester.ensureVisible(find.textContaining('Set at 17.38500'));
      await snap('1-shop-location');
      await tap(find.text('Save profile'));
      await waitFor(find.text('Welcome back!'));

      // Identity documents load from the server.
      await open('/profile/kyc');
      await waitFor(find.text('KYC verified'));
      await go('/home');
      await waitFor(find.text('Welcome back!'));

      // A new listing, priced by the server.
      final config = await container().read(appConfigProvider.future);
      final category = config.categoriesFor(MetalType.gold).first.name;
      final grade = config.schemas[MetalType.gold]!.details
          .firstWhere((s) => s.field == ListingField.gradeId)
          .options
          .firstWhere((o) => o.label.startsWith('22K'))
          .label;
      await open('/listings/new');
      await tap(find.text('Gold'));
      await tap(find.text(category));
      await tap(find.text('Next'));

      Future<void> type(String label, String value) async {
        final card = find.ancestor(
          of: find.textContaining(label, findRichText: true),
          matching: find.byType(Container),
        );
        final field = find.descendant(
          of: card.first,
          matching: find.byType(TextFormField),
        );
        await tester.ensureVisible(field.first);
        await tester.enterText(field.first, value);
        await tester.pump();
      }

      await waitFor(find.text(grade));
      await type('Product name', 'Simulator necklace');
      await type('Description', 'Submitted by the live test');
      await tap(find.text(grade));
      await type('Weight (grams)', '8.25');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(15);
      await snap('2-grade-and-weight');
      await tester.ensureVisible(find.text('Customer price today'));
      await snap('3-live-price');
      await tap(find.text('Next'));
      await tap(find.byTooltip('Add from Gallery'));
      await tap(find.text('Next'));
      await waitFor(find.text('Customer price today'));
      await settle(10);
      await snap('4-preview');
      await tap(find.text('Submit'));
      await waitFor(find.text('Sent for review'));
      await tap(find.text('View listing'));
      await waitFor(find.text('Pending review'));
      expect(find.text('Simulator necklace'), findsWidgets);
      await snap('5-listing');

      // Every tab loads from the server.
      await go('/listings');
      await waitFor(find.text('Simulator necklace'));
      await go('/reports');
      await waitFor(find.text('This month'));
      await settle(20);
      expect(find.text('Try again'), findsNothing);
      await snap('6-reports');
      await go('/customers');
      await settle(20);
      expect(find.text('Try again'), findsNothing);
      await open('/notifications');
      await settle(20);
      expect(find.text('Try again'), findsNothing);
      await go('/home');
      await open('/profile/subscription');
      await settle(20);
      expect(find.text('Try again'), findsNothing);
      await go('/home');
      await open('/profile/store-qr');
      await waitFor(find.textContaining('Store code'));

      // Sign out returns to a clean sign-in screen.
      await go('/profile');
      await tap(find.text('Sign out'));
      await tap(find.widgetWithText(FilledButton, 'Sign out'));
      await waitFor(find.text('Send code'));
      expect(await SecureTokenStore().read(), isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
