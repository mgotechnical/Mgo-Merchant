import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/core/media/photo_picker_service.dart';
import 'package:mgo_merchant/core/models/listing.dart';
import 'package:mgo_merchant/data/mock/sample_scenario.dart';
import 'package:mgo_merchant/data/providers/repository_providers.dart';
import 'package:mgo_merchant/features/listing_editor/providers/editor_controller.dart';
import 'package:mgo_merchant/features/reports/providers/report_providers.dart';

import 'support/harness.dart';

class FakePicker implements PhotoPickerService {
  @override
  Future<List<FileImageRef>> pick(
    PhotoSource source, {
    required int limit,
    bool portrait = true,
  }) async => const [FileImageRef('/tmp/ring.jpg', 1000)];
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('signs in with the keypad and reaches home', (tester) async {
    usePhone(tester);
    await pumpApp(tester);
    expect(find.text('Hello!'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '9000000001');
    await tapText(tester, 'Send code');
    expect(find.text('Verify code'), findsOneWidget);

    for (final digit in '111111'.split('')) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tapText(tester, 'Verify');
    expect(find.textContaining('Incorrect code'), findsOneWidget);

    for (final digit in '123456'.split('')) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tapText(tester, 'Verify');
    expect(find.text('Welcome back!'), findsOneWidget);
    // Let the resend countdown finish.
    await tester.pump(const Duration(seconds: 31));
  });

  for (final (phone, title) in [
    ('9000000002', 'Approval in progress'),
    ('9000000003', 'Application not approved'),
    ('9000000004', 'Account suspended'),
    ('9000000005', 'Account deactivated'),
    ('9876543210', 'Not a merchant yet'),
  ]) {
    testWidgets('shows the status screen: $title', (tester) async {
      usePhone(tester);
      final app = await pumpApp(tester);
      await app.signIn(phone);
      expect(find.text(title), findsOneWidget);
      // Other screens stay closed.
      await app.go('/listings');
      expect(find.text(title), findsOneWidget);
    });
  }

  testWidgets('reports failing leaves the rest of home usable', (tester) async {
    usePhone(tester, size: const Size(402, 2400));
    final app = await pumpApp(tester);
    await app.signIn();
    app.container
        .read(scenarioProvider.notifier)
        .select(SampleScenario.partial);
    await settle(tester);
    expect(find.text('Couldn’t load'), findsWidgets);
    expect(find.text('Your listings'), findsOneWidget);
    expect(find.text('Neha Verma'), findsWidgets);
  });

  testWidgets('pausing a listing asks first', (tester) async {
    usePhone(tester);
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/listings/l-22');

    await tapText(tester, 'More');
    await tapText(tester, 'Pause listing');
    expect(find.text('Pause this listing?'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(find.text('Active'), findsOneWidget);

    await tapText(tester, 'More');
    await tapText(tester, 'Pause listing');
    // The confirm button carries the same words as the menu entry.
    await tester.tap(find.widgetWithText(FilledButton, 'Pause listing'));
    await settle(tester);
    expect(find.text('Paused'), findsOneWidget);
  });

  testWidgets('creates a listing, keeping input and saving once', (
    tester,
  ) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(
      tester,
      overrides: [photoPickerProvider.overrideWithValue(FakePicker())],
    );
    await app.signIn();
    await app.open('/listings/new');

    await tapText(tester, 'Next');
    expect(find.text('Choose a metal.'), findsOneWidget);
    await tapText(tester, 'Gold');
    await tapText(tester, 'Rings');
    await tapText(tester, 'Next');

    Future<void> type(String label, String value) async {
      final card = find.ancestor(
        of: find.textContaining(label, findRichText: true),
        matching: find.byType(Container),
      );
      await tester.enterText(
        find.descendant(of: card.first, matching: find.byType(TextFormField)),
        value,
      );
      await tester.pump();
    }

    await type('Product name', 'Test Ring');
    await tapText(tester, 'Next');
    expect(find.text('Description is required.'), findsOneWidget);
    expect(find.text('Test Ring'), findsOneWidget);

    await type('Description', 'Made for a test');
    await tapText(tester, '22K');
    await type('Weight', '5.5');
    await type('Ornament price', '40000');
    await type('Overall cost', '42000');
    await type('Selling price', '45000');
    await tapText(tester, 'Next');

    await tester.tap(find.byTooltip('Add from Gallery'));
    await settle(tester);
    await tapText(tester, 'Next');
    expect(find.text('₹45,000'), findsOneWidget);

    final editor = app.container.read(editorProvider(null).notifier);
    // Two submissions in the same instant create one listing.
    final results = await tester.runAsync(
      () => Future.wait([editor.save(submit: true), editor.save(submit: true)]),
    );
    await settle(tester);
    expect(results!.nonNulls, hasLength(1));
    expect(results.first!.status, ListingStatus.pending);
    final counts = await tester.runAsync(
      () => app.container.read(listingRepositoryProvider).statusCounts(),
    );
    expect(counts!.values.fold(0, (a, b) => a + b), 33);
  });

  testWidgets('keeps the report period across drill-downs', (tester) async {
    usePhone(tester);
    final app = await pumpApp(tester);
    await app.signIn();
    await app.go('/reports');
    await tapText(tester, 'Last week');
    expect(find.text('16 Nov 2026 – 22 Nov 2026 (IST)'), findsOneWidget);
    await app.open('/reports/categories');
    expect(find.text('16 Nov 2026 – 22 Nov 2026 (IST)'), findsOneWidget);
    expect(app.container.read(reportFilterProvider).preset.label, 'Last week');
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);
    await tapText(tester, 'Table');
    expect(find.text('Period'), findsOneWidget);
  });

  testWidgets('adds a customer', (tester) async {
    usePhone(tester, size: const Size(402, 1400));
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/customers/book/new');
    await tapText(tester, 'Save customer');
    expect(find.text('Name is required.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Walk In');
    await tester.enterText(find.byType(TextField).at(1), '9812345678');
    await tapText(tester, 'Save customer');
    expect(find.text('+91 98123 45678'), findsOneWidget);
    // Their number is real input, so calling is enabled.
    expect(find.textContaining('made-up sample'), findsNothing);
  });

  group('layout and accessibility', () {
    const routes = [
      '/home',
      '/listings',
      '/reports',
      '/customers',
      '/profile',
      '/listings/l-22',
      '/listings/l-22/analytics',
      '/listings/l-3/edit',
      '/listings/new',
      '/reports/categories',
      '/reports/listings?tab=low',
      '/customers/enquiries/e-6',
      '/customers/book/c-1',
      '/customers/book/new',
      '/notifications',
      '/profile/edit',
      '/profile/subscription',
      '/profile/settings',
      '/support',
    ];

    for (final (name, size, scale) in [
      ('a small phone', const Size(320, 640), 1.0),
      ('large text', const Size(360, 740), 2.0),
    ]) {
      testWidgets('nothing overflows on $name', (tester) async {
        usePhone(tester, size: size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final app = await pumpApp(tester);
        final problems = <String>[];
        void collect(String where) {
          Object? error;
          while ((error = tester.takeException()) != null) {
            problems.add('$where: ${'$error'.split('\n').first}');
          }
        }

        collect('/login');
        await app.signIn();
        for (final route in routes) {
          await app.go('/home');
          route.split('/').length == 2 && !route.startsWith('/support')
              ? await app.go(route)
              : await app.open(route);
          collect(route);
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }

    testWidgets('sign-in and tab screens meet contrast and tap targets', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      usePhone(tester);
      final app = await pumpApp(tester);

      Future<void> check() async {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await check();
      await app.signIn();
      for (final route in [
        '/home',
        '/listings',
        '/reports',
        '/customers',
        '/profile',
      ]) {
        await app.go(route);
        await check();
      }
      handle.dispose();
    });
  });
}
