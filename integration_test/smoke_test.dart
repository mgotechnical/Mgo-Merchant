// End-to-end walk through the main merchant journey on a real device or
// simulator: flutter test integration_test -d <device id>
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mgo_merchant/app/app.dart';
import 'package:mgo_merchant/app/router/app_router.dart';
import 'package:mgo_merchant/data/providers/repository_providers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in, manage listings and customers, sign out', (
    tester,
  ) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [mockLatencyProvider.overrideWithValue(Duration.zero)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MerchantApp(),
      ),
    );

    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder.first);
      await settle();
      await tester.tap(finder.first);
      await settle();
    }

    Future<void> open(String route) async {
      container.read(routerProvider).push(route);
      await settle();
    }

    Future<void> go(String route) async {
      container.read(routerProvider).go(route);
      await settle();
    }

    await settle();

    // Sign in with the keypad.
    await tester.enterText(find.byType(TextField), '9000000001');
    await tap(find.byKey(const ValueKey('login-accept')));
    await tap(find.text('Send code'));
    for (final digit in '123456'.split('')) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tap(find.text('Verify'));
    expect(find.text('Welcome back!'), findsOneWidget);

    // Submit an existing draft for review.
    await open('/listings/l-3');
    await tap(find.text('More'));
    await tap(find.text('Submit for review'));
    await tap(find.widgetWithText(FilledButton, 'Submit'));
    expect(find.text('Pending review'), findsOneWidget);

    // Pause a live listing.
    await go('/home');
    await open('/listings/l-22');
    await tap(find.text('More'));
    await tap(find.text('Pause listing'));
    await tap(find.widgetWithText(FilledButton, 'Pause listing'));
    expect(find.text('Resume listing'), findsOneWidget);

    // Reports.
    await go('/reports');
    await tap(find.text('Last month'));
    expect(find.text('Views'), findsWidgets);

    // Move an enquiry on.
    await go('/home');
    await open('/customers/enquiries/e-1');
    await tap(find.text('Contacted'));
    await tap(find.text('Update status'));
    expect(find.textContaining('New → Contacted'), findsOneWidget);

    // Add a walk-in customer.
    await go('/home');
    await open('/customers/book/new');
    await tester.enterText(find.byType(TextField).at(0), 'Walk In');
    await tester.enterText(find.byType(TextField).at(1), '9812345678');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle();
    await tap(find.text('Save customer'));
    expect(find.text('+91 98123 45678'), findsOneWidget);

    // Sign out.
    await go('/profile');
    await tap(find.text('Sign out'));
    await tap(find.widgetWithText(FilledButton, 'Sign out'));
    expect(find.text('Hello!'), findsOneWidget);
  });
}
