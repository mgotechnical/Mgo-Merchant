import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/features/auth/presentation/login_screen.dart';
import 'package:mgo_merchant/core/config/app_mode.dart';
import 'package:mgo_merchant/core/media/photo_picker_service.dart';
import 'package:mgo_merchant/core/models/crm.dart';
import 'package:mgo_merchant/core/models/kyc.dart';
import 'package:mgo_merchant/core/models/merchant.dart';
import 'package:mgo_merchant/core/models/registration.dart';
import 'package:mgo_merchant/core/models/listing.dart';
import 'package:mgo_merchant/core/errors/app_exception.dart';
import 'package:mgo_merchant/data/mock/mock_billing.dart';
import 'package:mgo_merchant/data/mock/sample_scenario.dart';
import 'package:mgo_merchant/data/providers/repository_providers.dart';
import 'package:mgo_merchant/features/listing_editor/providers/editor_controller.dart';
import 'package:mgo_merchant/features/reports/providers/report_providers.dart';

import 'package:mgo_merchant/data/repositories/repositories.dart';
import 'package:mgo_merchant/shared/widgets/buttons.dart';
import 'package:mgo_merchant/shared/widgets/states.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'support/harness.dart';

class FakePicker implements PhotoPickerService {
  @override
  Future<List<FileImageRef>> pick(
    PhotoSource source, {
    required int limit,
    bool portrait = true,
    bool crop = true,
    bool wide = false,
  }) async => const [FileImageRef('/tmp/ring.jpg', 1000)];
}

/// A phone without a working app store.
class ClosedStore extends SamplePlanStore {
  @override
  Future<Map<String, String>> prices(Set<String> productIds) async =>
      throw const AppException(AppErrorKind.unknown, 'No store.');
}

/// Live sign-in for a number that has no account yet.
class NewNumberAuth implements AuthRepository {
  static const _session = Session(
    phone: '9000000088',
    accountStatus: AccountStatus.registered,
  );

  @override
  Future<void> requestOtp(String phone) async {}

  @override
  String get codeNotice => 'We sent a 6-digit code by SMS.';

  @override
  Future<Session> verifyOtp(String phone, String code) async => _session;

  @override
  Future<Session?> restoreSession() async => null;

  @override
  Future<Session> refresh(Session session) async => _session;

  @override
  Future<void> register(MerchantRegistration registration) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount(Session session) async {}
}

/// A merchant who has not sent any documents yet.
class FakeKyc implements KycRepository {
  var sent = <KycUpload>[];

  KycRecord get _record => KycRecord(
    status: sent.isEmpty ? KycStatus.notSubmitted : KycStatus.pending,
    documents: [
      for (final (i, u) in sent.indexed)
        KycDocument(id: '$i', name: u.name, status: KycStatus.pending),
    ],
  );

  @override
  Future<KycRecord> load() async => _record;

  @override
  Future<KycRecord> submit(List<KycUpload> documents) async {
    sent = documents;
    return _record;
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('sends identity documents for verification', (tester) async {
    usePhone(tester, size: const Size(402, 1400));
    final kyc = FakeKyc();
    final app = await pumpApp(
      tester,
      overrides: [
        photoPickerProvider.overrideWithValue(FakePicker()),
        kycRepositoryProvider.overrideWithValue(kyc),
      ],
    );
    await app.signIn();
    await app.open('/profile/kyc');
    expect(find.text('KYC not submitted'), findsOneWidget);

    await tapText(tester, 'Add document');
    await tapText(tester, 'PAN card');
    await tapText(tester, 'Choose from gallery');
    await tapText(tester, 'Send for verification');

    expect(kyc.sent.single.name, 'PAN card');
    expect(find.text('KYC under review'), findsOneWidget);
    expect(find.text('Send for verification'), findsNothing);
  });

  testWidgets('the register button leads to the form after verifying', (
    tester,
  ) async {
    usePhone(tester);
    await pumpApp(
      tester,
      overrides: [
        appModeProvider.overrideWithValue(AppMode.live),
        authRepositoryProvider.overrideWithValue(NewNumberAuth()),
      ],
    );
    await tapText(tester, 'Register your business');
    expect(find.textContaining('Accept the terms'), findsOneWidget);
    expect(find.text('Already registered? Sign in'), findsNothing);
    await acceptLoginTerms(tester);
    await tapText(tester, 'Register your business');
    expect(find.text('Already registered? Sign in'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '9000000088');
    await tapText(tester, 'Send code');
    for (final digit in '123456'.split('')) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tapText(tester, 'Verify');
    expect(find.text('Submit for approval'), findsOneWidget);

    // Going back shows the account status, not the form again.
    await tapText(tester, 'Back');
    expect(find.text('Not a merchant yet'), findsOneWidget);
    expect(find.text('Submit for approval'), findsNothing);
    await tester.pump(const Duration(seconds: 31));
  });

  testWidgets('registers a business with details and documents', (
    tester,
  ) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(
      tester,
      overrides: [photoPickerProvider.overrideWithValue(FakePicker())],
    );
    await app.go('/register');

    Future<void> type(String field, String value) =>
        tester.enterText(find.byKey(ValueKey('register-$field')), value);

    await tapText(tester, 'Submit for approval');
    expect(find.text('Business name is required.'), findsOneWidget);
    expect(
      find.text('Add at least one identity or business document.'),
      findsOneWidget,
    );

    await type('businessName', 'Test Jewels');
    await type('ownerName', 'Kiran Kumar');
    await tester.enterText(find.byType(PhoneField), '9000000088');
    await type('addressLine', '12 Market Road');
    await type('city', 'Vijayawada');
    await type('state', 'Andhra Pradesh');
    await type('pincode', '520001');
    await type('gstNumber', 'WRONG');
    await tapText(tester, 'Add document');
    await tapText(tester, 'PAN card');
    await tapText(tester, 'Choose from gallery');
    await tapText(tester, 'Submit for approval');
    expect(find.text('Enter a valid 15-character GST number.'), findsOneWidget);
    expect(find.text('Test Jewels'), findsOneWidget);

    await type('gstNumber', '37abcde1234f1z5');
    await tapText(tester, 'Submit for approval');
    expect(find.textContaining('Accept the terms'), findsOneWidget);
    expect(find.text('Details checked'), findsNothing);
    final accept = find.byKey(const ValueKey('register-accept'));
    await tester.ensureVisible(accept);
    await tester.tap(accept);
    await settle(tester);
    await tapText(tester, 'Submit for approval');
    expect(find.text('Details checked'), findsOneWidget);
  });

  testWidgets('suggests the shop address while typing', (tester) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(tester);
    await app.go('/register');
    final address = find.byKey(const ValueKey('register-addressLine'));
    String value(String field) => tester
        .widget<TextField>(find.byKey(ValueKey('register-$field')))
        .controller!
        .text;

    await tester.enterText(address, 'MG');
    await settle(tester);
    expect(find.text('Sample suggestions'), findsNothing);

    await tester.enterText(address, 'MG Road');
    await settle(tester);
    await tapText(tester, '12, MG Road, Labbipet');
    expect(value('city'), 'Vijayawada');
    expect(value('state'), 'Andhra Pradesh');
    expect(value('pincode'), '520010');
    expect(find.text('Sample suggestions'), findsNothing);

    // Typing instead of picking keeps what was typed and stops asking.
    await tester.enterText(address, 'Main Road');
    await settle(tester);
    await tapText(tester, 'Enter manually');
    await tester.enterText(address, 'Main Road, shop 4');
    await settle(tester);
    expect(find.text('Sample suggestions'), findsNothing);
    expect(find.text('Main Road, shop 4'), findsOneWidget);
    expect(value('city'), 'Vijayawada');
  });

  testWidgets('reads the legal pages before signing in', (tester) async {
    usePhone(tester);
    await pumpApp(tester);
    await tapText(tester, 'Privacy policy');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settle(tester);
    expect(find.text('Information we collect'), findsOneWidget);
  });

  testWidgets('deletes the account from settings', (tester) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/profile/settings');
    await tapText(tester, 'Delete account');
    expect(find.text('What is removed'), findsOneWidget);

    await tester.tap(find.widgetWithText(PrimaryButton, 'Delete account'));
    await settle(tester);
    await tapText(tester, 'Delete');
    expect(find.text('Your account has been deleted'), findsOneWidget);
    await tapText(tester, 'Done');
    expect(find.text('Hello!'), findsOneWidget);
  });

  testWidgets('blocks a customer and unblocks them from settings', (
    tester,
  ) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(tester);
    await app.signIn();
    final enquiries = app.container.read(enquiryRepositoryProvider);
    late Enquiry first;
    late int before;
    await tester.runAsync(() async {
      final page = await enquiries.fetchPage(const EnquiryQuery(), 1);
      first = page.items.first;
      before = page.total;
    });
    Future<int> total() async => (await tester.runAsync(
      () => enquiries.fetchPage(const EnquiryQuery(), 1),
    ))!.total;

    await app.go('/customers');
    await app.open('/customers/enquiries/${first.id}');
    await tapText(tester, 'Block this customer');
    await tapText(tester, 'Block');
    expect(find.text('Block this customer'), findsNothing);
    expect(await total(), lessThan(before));

    await app.open('/profile/settings/blocked');
    expect(find.text(first.customerName), findsOneWidget);
    await tapText(tester, 'Unblock');
    await tapText(tester, 'Unblock customer');
    expect(find.text('You have not blocked anyone.'), findsOneWidget);
    expect(await total(), before);
    // Let the messages finish.
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('subscribes to a plan through the store', (tester) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/profile/subscription');
    expect(find.text('Usage'), findsOneWidget);
    expect(find.text('Gold items up to 50 g each'), findsOneWidget);
    expect(find.text('Gold items of any weight'), findsOneWidget);
    expect(find.text('Every plan includes'), findsOneWidget);
    // Other periods are one tap away, with what they save.
    await tapText(tester, 'Quarterly');
    expect(find.text('Save 10%'), findsNWidgets(3));
    expect(find.text('Subscribe · ₹4,778 per 3 months'), findsOneWidget);
    await tapText(tester, 'Monthly');
    expect(find.textContaining('Save '), findsNothing);
    expect(find.textContaining('renew automatically'), findsOneWidget);
    expect(find.textContaining('Razorpay'), findsNothing);
    expect(find.text('Restore purchases'), findsOneWidget);

    await tapText(tester, 'Subscribe · ₹1,769 per month');
    expect(find.text('Your plan is active.'), findsOneWidget);
    expect(find.text('₹1,769 per month · Active'), findsOneWidget);
    expect(find.text('Manage or cancel subscription'), findsOneWidget);

    await app.open('/delete-account');
    expect(find.text('Cancel your subscription first'), findsOneWidget);
  });

  testWidgets('says when the store cannot be reached', (tester) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(
      tester,
      overrides: [planStoreProvider.overrideWithValue(ClosedStore())],
    );
    await app.signIn();
    await app.open('/profile/subscription');
    expect(find.text('Prices are not available right now.'), findsOneWidget);
    expect(find.text('Not available to buy yet.'), findsNWidgets(3));
    expect(find.byType(ShimmerBox), findsNothing);
  });

  testWidgets('pays for an approved banner and shows results', (tester) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/profile/promotions');
    expect(find.text('Festive gold offer'), findsOneWidget);
    expect(find.text('1,240 views · 86 taps · 4 enquiries'), findsOneWidget);

    await tapText(tester, 'Festive gold offer');
    expect(find.text('Customers can see it'), findsOneWidget);
    expect(find.text('Miyapur, Hyderabad, within 10 km'), findsOneWidget);
    // A paid banner cannot be deleted or paid again.
    expect(find.text('Delete banner'), findsNothing);
    expect(find.textContaining('Pay ₹'), findsNothing);

    await app.open('/profile/promotions/b-approved');
    expect(find.text('Approved'), findsOneWidget);
    await tapText(tester, 'Pay ₹5,309');
    expect(find.text('Payment received.'), findsOneWidget);
    expect(find.text('Customers can see it'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('sends a new banner for review', (tester) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(
      tester,
      overrides: [photoPickerProvider.overrideWithValue(FakePicker())],
    );
    await app.signIn();
    await app.open('/profile/promotions/new');
    expect(find.text('7 days · ₹588.82'), findsOneWidget);

    await tapText(tester, 'Send for review');
    expect(find.text('Give the banner a name'), findsWidgets);

    await tapText(tester, 'Add banner picture');
    await tester.enterText(
      find.byKey(const ValueKey('banner-name')),
      'Akshaya Tritiya',
    );
    await tester.enterText(find.byKey(const ValueKey('banner-area')), 'Miya');
    await settle(tester);
    await tapText(tester, 'Miyapur');
    await tapText(tester, '30 days · ₹1,768.82');
    await tapText(tester, 'Send for review');
    expect(find.text('MGO is reviewing it'), findsOneWidget);
    expect(find.text('Akshaya Tritiya'), findsOneWidget);
    expect(find.textContaining('Pay ₹'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('shows the store QR code', (tester) async {
    usePhone(tester);
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/profile/store-qr');
    expect(find.text('Store code SAMPLE01'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });

  testWidgets('reads MGO’s replies to a support request', (tester) async {
    final handle = tester.ensureSemantics();
    usePhone(tester, size: const Size(402, 1400));
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/support');
    expect(find.text('Your requests'), findsOneWidget);
    expect(find.text('No reply yet'), findsOneWidget);
    expect(find.text('2 replies'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));

    await tapText(tester, 'A photo would not upload');
    expect(find.text('Replies from MGO'), findsOneWidget);
    expect(find.textContaining('try the photo again'), findsOneWidget);
    expect(find.textContaining('we have closed this'), findsOneWidget);
    expect(find.textContaining('SAMPLE-101'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('lists a support request once it is sent', (tester) async {
    usePhone(tester, size: const Size(402, 1800));
    final app = await pumpApp(tester);
    await app.signIn();
    await app.open('/support');
    await tester.enterText(find.byType(TextField).at(0), 'Plan question');
    await tester.enterText(
      find.byType(TextField).at(1),
      'When does my plan renew?',
    );
    await tapText(tester, 'Send request');
    expect(find.textContaining('Request checked'), findsOneWidget);
    await tapText(tester, 'Plan question');
    expect(find.textContaining('No reply yet'), findsOneWidget);
    expect(find.text('When does my plan renew?'), findsOneWidget);
  });

  testWidgets('signs in with the keypad and reaches home', (tester) async {
    usePhone(tester);
    await pumpApp(tester);
    expect(find.text('Hello!'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '9000000001');
    await tapText(tester, 'Send code');
    expect(find.textContaining('Accept the terms'), findsOneWidget);
    expect(find.text('Verify code'), findsNothing);
    expect(find.text('Use a sample account'), findsNothing);
    await acceptLoginTerms(tester);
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
      '/profile/promotions',
      '/profile/promotions/new',
      '/profile/promotions/b-live',
      '/profile/promotions/b-approved',
      '/profile/settings',
      '/support',
      '/support/requests/s-1',
    ];

    for (final (name, size, scale) in [
      ('a small phone', const Size(320, 640), 1.0),
      ('large text', const Size(360, 740), 2.0),
      ('an iPad upright', const Size(820, 1180), 1.0),
      ('an iPad sideways', const Size(1180, 820), 1.0),
      ('a large iPad', const Size(1032, 1376), 1.0),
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
