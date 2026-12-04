// Runs the app's live repositories against a local MGO server and the Firebase
// Auth emulator, to prove both sides agree. Skipped unless a server is given:
//
//   cd Backend && scripts/local/with-server.sh "cd ../Merchant-App && \
//     flutter test test/live --dart-define=LIVE_API=http://127.0.0.1:5099/api/v1"
//
// Only ever point it at a local server with made-up data.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/core/config/constants.dart';
import 'package:mgo_merchant/core/errors/app_exception.dart';
import 'package:mgo_merchant/core/models/account.dart';
import 'package:mgo_merchant/core/models/billing.dart';
import 'package:mgo_merchant/core/models/crm.dart';
import 'package:mgo_merchant/core/models/kyc.dart';
import 'package:mgo_merchant/core/models/listing.dart';
import 'package:mgo_merchant/core/models/merchant.dart';
import 'package:mgo_merchant/core/models/money.dart';
import 'package:mgo_merchant/core/models/promotion.dart';
import 'package:mgo_merchant/core/models/support.dart';
import 'package:mgo_merchant/core/models/registration.dart';
import 'package:mgo_merchant/core/models/reporting.dart';
import 'package:mgo_merchant/core/rules/listing_rules.dart';
import 'package:mgo_merchant/core/utils/clock.dart';
import 'package:mgo_merchant/data/http/api_client.dart';
import 'package:mgo_merchant/data/http/http_account_repositories.dart';
import 'package:mgo_merchant/data/http/http_address_repository.dart';
import 'package:mgo_merchant/data/http/http_analytics_repository.dart';
import 'package:mgo_merchant/data/http/http_auth_repository.dart';
import 'package:mgo_merchant/data/http/http_billing_repository.dart';
import 'package:mgo_merchant/data/http/http_config_repository.dart';
import 'package:mgo_merchant/data/http/http_crm_repositories.dart';
import 'package:mgo_merchant/data/http/http_kyc_repository.dart';
import 'package:mgo_merchant/data/http/http_listing_repository.dart';
import 'package:mgo_merchant/data/http/http_merchant_repository.dart';
import 'package:mgo_merchant/data/http/http_promotion_repository.dart';
import 'package:mgo_merchant/data/http/phone_auth.dart';
import 'package:mgo_merchant/data/http/token_store.dart';
import 'package:mgo_merchant/data/repositories/repositories.dart';
import 'package:uuid/uuid.dart';

const api = String.fromEnvironment('LIVE_API');
const emulator = String.fromEnvironment(
  'FIREBASE_EMULATOR',
  defaultValue: '127.0.0.1:9099',
);

/// Phone sign-in through the emulator's web interface.
class EmulatorPhoneAuth implements PhoneAuth {
  final _http = Dio(BaseOptions(baseUrl: 'http://$emulator'));
  static const _api = '/identitytoolkit.googleapis.com/v1';
  String? _session;
  VerifiedPhone? _verified;

  @override
  Future<void> sendCode(String phone) async {
    final sent = await _http.post<Map<String, dynamic>>(
      '$_api/accounts:sendVerificationCode?key=local',
      data: {'phoneNumber': '+91$phone', 'recaptchaToken': 'local'},
    );
    _session = sent.data!['sessionInfo'] as String;
  }

  Future<String> code() async {
    final all = await _http.get<Map<String, dynamic>>(
      '/emulator/v1/projects/$firebaseProjectId/verificationCodes',
    );
    return (all.data!['verificationCodes'] as List).cast<Map>().lastWhere(
          (c) => c['sessionInfo'] == _session,
        )['code']
        as String;
  }

  @override
  Future<VerifiedPhone> confirm(String phone, String code) async {
    final signedIn = await _http.post<Map<String, dynamic>>(
      '$_api/accounts:signInWithPhoneNumber?key=local',
      data: {'sessionInfo': _session, 'code': code},
    );
    return _verified = VerifiedPhone(
      phone,
      signedIn.data!['idToken'] as String,
    );
  }

  @override
  String get codeNotice => '';

  @override
  Future<VerifiedPhone?> current() async => _verified;

  @override
  Future<void> signOut() async => _verified = null;
}

class Device {
  Device() {
    client = ApiClient(
      baseUrl: api,
      tokens: tokens,
      onSessionExpired: () => expired = true,
    );
    auth = HttpAuthRepository(client, phone, deviceToken: () async => null);
  }

  final tokens = MemoryTokenStore();
  final phone = EmulatorPhoneAuth();
  late final ApiClient client;
  late final HttpAuthRepository auth;
  var expired = false;

  Future<Session> signIn(String number) async {
    await auth.requestOtp(number);
    return auth.verifyOtp(number, await phone.code());
  }
}

/// A plain 1280 × 720 grey PNG.
List<int> _bannerPng() {
  List<int> word(int value) => [
    for (var shift = 24; shift >= 0; shift -= 8) (value >> shift) & 0xff,
  ];
  int crc(List<int> bytes) {
    var c = 0xffffffff;
    for (final byte in bytes) {
      c ^= byte;
      for (var k = 0; k < 8; k++) {
        c = c & 1 == 1 ? 0xedb88320 ^ (c >> 1) : c >> 1;
      }
    }
    return c ^ 0xffffffff;
  }

  List<int> chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    return [...word(data.length), ...body, ...word(crc(body))];
  }

  return [
    0x89,
    0x50,
    0x4e,
    0x47,
    0x0d,
    0x0a,
    0x1a,
    0x0a,
    ...chunk('IHDR', [...word(1280), ...word(720), 8, 0, 0, 0, 0]),
    ...chunk('IDAT', zlib.encode(List.filled(1281 * 720, 0))),
    ...chunk('IEND', const []),
  ];
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

/// A signed-in customer using the customer apps' own endpoints.
Future<Dio> customer() async {
  final dio = Dio(BaseOptions(baseUrl: api));
  const number = {'countryCode': '+91', 'phone': '9000000010'};
  await dio.post<void>('/auth/send-otp', data: number);
  final login = await dio.post<Map<String, dynamic>>(
    '/auth/verify-otp',
    data: {...number, 'otp': '123456'},
  );
  final tokens = (login.data!['data'] as Map)['tokens'] as Map;
  dio.options.headers['Authorization'] = 'Bearer ${tokens['accessToken']}';
  return dio;
}

/// MGO staff, with the made-up local admin account from the backend seed.
Future<Dio> admin() async {
  final dio = Dio(BaseOptions(baseUrl: api));
  final login = await dio.post<Map<String, dynamic>>(
    '/admin/login',
    data: {'email': 'admin@mgo.local', 'password': 'local-admin-only'},
  );
  final data = login.data!['data'] as Map;
  final token = (data['tokens'] as Map?)?['accessToken'] ?? data['accessToken'];
  dio.options.headers['Authorization'] = 'Bearer $token';
  return dio;
}

Matcher throwsApp(AppErrorKind kind) =>
    throwsA(isA<AppException>().having((e) => e.kind, 'kind', kind));

void main() {
  group(
    'against a local server',
    () {
      final device = Device();
      final client = device.client;
      final config = HttpConfigRepository(client);
      final merchants = HttpMerchantRepository(client);
      final listings = HttpListingRepository(
        client,
        shopLocation: () async {
          final p = await merchants.getProfile();
          return p.hasLocation ? (p.latitude!, p.longitude!) : null;
        },
      );
      final enquiries = HttpEnquiryRepository(client);
      final customers = HttpCustomerRepository(client);
      final analytics = HttpAnalyticsRepository(
        client,
        clock: const Clock(),
        config: config.load,
      );
      final notifications = HttpNotificationRepository(client);

      late Directory folder;
      late FileImageRef photo;
      late Listing live;

      setUpAll(() async {
        folder = Directory.systemTemp.createTempSync('mgo-live');
        final file = File('${folder.path}/ring.png')..writeAsBytesSync(_png);
        photo = FileImageRef(file.path, _png.length);
      });
      tearDownAll(() => folder.deleteSync(recursive: true));

      MerchantRegistration registration(String number, String businessName) =>
          MerchantRegistration(
            businessName: businessName,
            ownerName: 'Kiran Kumar',
            phone: number,
            addressLine: '12 Market Road',
            city: 'Vijayawada',
            state: 'Andhra Pradesh',
            pincode: '520001',
            gstNumber: '37ABCDE1234F1Z5',
            documents: [
              KycUpload('PAN card', photo),
              KycUpload('Shop licence', photo),
            ],
          );

      test(
        'an unknown number registers but gets no session until approved',
        () async {
          final stranger = Device();
          final session = await stranger.signIn('9000000081');
          expect(session.accountStatus, AccountStatus.registered);
          expect(stranger.tokens.value, isNull);
          await stranger.auth.register(
            registration('9000000081', 'Test Jewels'),
          );
          final after = await stranger.auth.refresh(session);
          expect(after.accountStatus, AccountStatus.pendingApproval);
          expect(stranger.tokens.value, isNull);
        },
      );

      // The test server has no Google key.
      test('address search tells the app to let the merchant type', () async {
        final stranger = Device();
        await stranger.signIn('9000000082');
        final search = HttpAddressRepository(stranger.client, stranger.phone);
        expect(await search.suggest('MG Road', 'session-0001'), isNull);
      });

      test('a customer number can neither sign in nor register', () async {
        final shopper = Device();
        final session = await shopper.signIn('9000000010');
        expect(session.accountStatus, AccountStatus.customerNumber);
        expect(session.statusReason, isNotEmpty);
        expect(shopper.tokens.value, isNull);
        await expectLater(
          shopper.auth.register(registration('9000000010', 'Not Allowed')),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              'CUSTOMER_NUMBER',
            ),
          ),
        );
      });

      test('documents sent from the app wait for review', () async {
        final merchant = Device();
        await merchant.signIn('9000000007');
        final documents = HttpKycRepository(merchant.client);
        expect((await documents.load()).status, KycStatus.notSubmitted);
        final sent = await documents.submit([
          KycUpload('PAN card', photo),
          KycUpload('Shop licence', photo),
        ]);
        expect(sent.status, KycStatus.pending);
        expect(sent.canSubmit, isFalse);
        expect(sent.documents, hasLength(2));
      });

      test('a suspended merchant is told why', () async {
        final session = await Device().signIn('9000000004');
        expect(session.accountStatus, AccountStatus.suspended);
        expect(session.statusReason, isNotEmpty);
      });

      test('an active merchant signs in and stays signed in', () async {
        final session = await device.signIn('9000000001');
        expect(session.accountStatus, AccountStatus.active);
        expect(device.tokens.value, isNotNull);
        final restored = await device.auth.restoreSession();
        expect(restored?.phone, '9000000001');
      });

      test('an expired access token is renewed without signing in', () async {
        final old = device.tokens.value!;
        device.tokens.value = Tokens('not-a-valid-token', old.refreshToken);
        final results = await Future.wait([
          merchants.getProfile(),
          merchants.getProfile(),
        ]);
        expect(results.first.phone, '9000000001');
        expect(device.tokens.value!.accessToken, isNot('not-a-valid-token'));
        expect(device.expired, isFalse);
      });

      test('settings describe the forms and rules', () async {
        final loaded = await config.load();
        expect(loaded.serverPricing, isTrue);
        expect(loaded.schemas.keys, contains(MetalType.gold));
        expect(loaded.enquiryStatuses, isNotEmpty);
        expect(loaded.metrics, isNotEmpty);
        expect(loaded.customerSources, contains('Walk-in'));
      });

      test('the profile saves, with logo and shop location', () async {
        final profile = await merchants.getProfile();
        final saved = await merchants.updateProfile(
          profile.copyWith(
            city: 'Guntur',
            pincode: '522001',
            latitude: 16.3067,
            longitude: 80.4365,
            logo: photo,
          ),
        );
        expect(saved.city, 'Guntur');
        expect(saved.latitude, closeTo(16.3067, 0.0001));
        expect(saved.kycStatus, KycStatus.approved);
        final logo = saved.logo! as NetworkImageRef;
        expect((await Dio().get<void>(logo.url)).statusCode, 200);
      });

      test('a listing is priced, submitted and edited', () async {
        final loaded = await config.load();
        final schema = loaded.schemas[MetalType.gold]!;
        final grade = schema.details
            .firstWhere((s) => s.field == ListingField.gradeId)
            .options
            .firstWhere((o) => o.label.startsWith('22K'));
        var content = ListingContent(
          metal: MetalType.gold,
          categoryId: loaded.categoriesFor(MetalType.gold).first.id,
          images: [photo, photo],
          values: {
            ListingField.productName: 'Contract necklace, 22K',
            ListingField.productDescription: 'Made by the contract test',
            ListingField.gradeId: grade.value,
            ListingField.weight: '12.5',
            ListingField.makingCharges: '4,000',
            ListingField.wastagePercent: '5',
            ListingField.gstPercent: '3',
          },
        );
        expect(
          ListingValidator.validate(content, loaded, forSubmit: true),
          isEmpty,
        );
        final preview = (await listings.previewPrice(content))!;
        expect(preview.price.paise, greaterThan(0));
        expect(preview.rates.single.gradeName, contains('22K'));
        // The lines shown add up to the price.
        expect(
          preview.lines.fold(0, (sum, l) => sum + l.$2.paise),
          closeTo(preview.price.paise, 2),
        );

        final progress = <double>[];
        final saved = await listings.save(
          content,
          submit: true,
          onProgress: progress.add,
        );
        expect(saved.status, ListingStatus.pending);
        expect(saved.expectedSellingPrice, preview.price);
        expect(saved.purity, '22K');
        expect(saved.content.images, hasLength(2));
        expect(progress, isNotEmpty);

        final detail = await listings.getById(saved.id);
        expect(
          detail.actions.map((a) => a.action),
          contains(ListingAction.withdraw),
        );
        final cover = detail.listing.content.images.first as NetworkImageRef;
        expect((await Dio().get<void>(cover.url)).statusCode, 200);

        // Keep one photo, add a new one.
        content = detail.listing.content.copyWith(
          images: [detail.listing.content.images.last, photo],
        );
        final edited = await listings.save(
          content,
          id: saved.id,
          expectedVersion: detail.listing.version,
          submit: false,
        );
        expect(edited.content.images, hasLength(2));
        expect(edited.version, greaterThan(detail.listing.version));
        await expectLater(
          listings.save(
            content.copyWith(images: edited.content.images),
            id: saved.id,
            expectedVersion: detail.listing.version,
            submit: false,
          ),
          throwsApp(AppErrorKind.conflict),
        );

        final withdrawn = await listings.performAction(
          saved.id,
          ListingAction.withdraw,
        );
        expect(withdrawn.status, ListingStatus.draft);
        await listings.delete(saved.id);
        await expectLater(
          listings.getById(saved.id),
          throwsApp(AppErrorKind.notFound),
        );
      });

      test('server validation names the field', () async {
        final loaded = await config.load();
        final content = ListingContent(
          metal: MetalType.gold,
          categoryId: loaded.categoriesFor(MetalType.gold).first.id,
          values: const {
            ListingField.productName: 'Too much wastage',
            ListingField.wastagePercent: '90',
          },
        );
        await expectLater(
          listings.save(content, submit: false),
          throwsA(
            isA<AppException>().having(
              (e) => e.fieldErrors.keys,
              'fields',
              contains('wastagePercent'),
            ),
          ),
        );
      });

      test('listings are listed, counted, paused and resumed', () async {
        final counts = await listings.statusCounts();
        expect(counts.values.fold(0, (a, b) => a + b), greaterThan(0));
        final page = await listings.fetchPage(const ListingQuery(), 1);
        expect(page.items, isNotEmpty);
        expect(page.total, page.items.length);
        live = page.items
            .map((r) => r.listing)
            .firstWhere((l) => l.status == ListingStatus.approved);
        final paused = await listings.performAction(
          live.id,
          ListingAction.pause,
        );
        expect(paused.status, ListingStatus.shelved);
        final back = await listings.performAction(
          live.id,
          ListingAction.resume,
        );
        expect(back.status, ListingStatus.approved);
      });

      test('customer activity reaches enquiries, reports and inbox', () async {
        final shopper = await customer();
        await shopper.post<void>(
          '/events/listing',
          data: {
            'visitorId': 'contract-test-visitor',
            'source': 'IOS',
            'events': [
              for (final action in ['VIEW', 'SHARE', 'CALL'])
                {
                  'eventId': const Uuid().v4(),
                  'productId': live.id,
                  'action': action,
                },
            ],
          },
        );
        await shopper.post<void>(
          '/customer/enquiries',
          data: {
            'productId': live.id,
            'message': 'Is this available?',
            'consent': true,
            'clientRequestId': const Uuid().v4(),
          },
        );

        final page = await enquiries.fetchPage(const EnquiryQuery(), 1);
        final enquiry = page.items.single;
        expect(enquiry.phone, '9000000010');
        expect(enquiry.isSample, isFalse);
        expect(enquiry.listingId, live.id);
        expect((await enquiries.statusCounts())['new'], 1);

        final contacted = await enquiries.updateStatus(
          enquiry.id,
          'contacted',
          note: 'Called back',
        );
        expect(contacted.status, 'contacted');
        expect(contacted.history.last.actor, 'You');
        await enquiries.addNote(enquiry.id, 'Visiting Saturday');
        final due = DateTime.now().toUtc().add(const Duration(days: 2));
        final scheduled = await enquiries.setFollowUp(enquiry.id, due);
        expect(scheduled.followUp, isNotNull);
        expect(await customers.followUps(), hasLength(1));
        expect(
          (await enquiries.setFollowUp(enquiry.id, null)).followUp,
          isNull,
        );

        final saved = await enquiries.saveToCustomerBook(enquiry.id);
        expect(saved.source, 'Enquiry');
        expect(await customers.enquiriesFor(saved.id), hasLength(1));
        expect((await enquiries.getById(enquiry.id)).customerId, saved.id);

        const filter = ReportFilter(preset: DatePreset.today);
        final overview = await analytics.overview(filter);
        expect(overview.totals.views, 1);
        expect(overview.totals.touches, 1);
        // The call and the enquiry.
        expect(overview.totals.contacts, 2);
        expect(overview.trackingSince, isNotNull);
        final categories = await analytics.categoryBreakdown(
          filter,
          bySubcategory: false,
        );
        expect(categories.fold(0, (n, c) => n + c.totals.views), 1);
        final ranked = await analytics.listingPerformance(filter);
        expect(ranked.first.listing.id, live.id);
        final detail = await analytics.listingAnalytics(live.id, filter);
        expect(detail.touchBreakdown['Shared'], 1);
        expect(detail.contactBreakdown['Enquiry form'], 1);
        expect((await listings.getById(live.id)).lifetime.views, 1);

        // The notification is written just after the enquiry.
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final inbox = await notifications.fetchPage(1);
        final note = inbox.items.firstWhere(
          (n) => n.type == NotificationType.enquiry,
        );
        expect(note.route, '/customers/enquiries/${enquiry.id}');
        expect(await notifications.unreadCount(), greaterThan(0));
        await notifications.markRead(note.id);
        await notifications.markAllRead();
        expect(await notifications.unreadCount(), 0);
      });

      test('a blocked customer disappears until unblocked', () async {
        Future<int> total() async =>
            (await enquiries.fetchPage(const EnquiryQuery(), 1)).total;
        final before = await total();
        final enquiry = (await enquiries.fetchPage(
          const EnquiryQuery(),
          1,
        )).items.first;

        await enquiries.blockSender(enquiry.id);
        expect(await total(), lessThan(before));
        await expectLater(
          enquiries.getById(enquiry.id),
          throwsApp(AppErrorKind.notFound),
        );
        final blocked = (await enquiries.blockedCustomers()).single;
        expect(blocked.phone, enquiry.phone);

        await enquiries.unblock(blocked.id);
        expect(await total(), before);
        expect(await enquiries.blockedCustomers(), isEmpty);
      });

      test('purchases are refused unless the stores confirm them', () async {
        final billing = HttpBillingRepository(client);
        final overview = await billing.overview();
        // Nothing made up is accepted as proof of payment.
        await expectLater(
          billing.confirmApple('not.a.receipt'),
          throwsA(isA<AppException>()),
        );
        await expectLater(
          billing.confirmGoogle('made-up-token'),
          throwsA(isA<AppException>()),
        );
        await expectLater(
          billing.startRazorpay(
            planId: overview.plans.isEmpty
                ? '00000000-0000-4000-8000-000000000000'
                : overview.plans.first.id,
            cycle: BillingCycle.monthly,
            token: 'made-up-token',
          ),
          throwsA(isA<AppException>()),
        );
        expect(
          (await billing.overview()).current?.planCode,
          overview.current?.planCode,
        );
      });

      test('the customer book keeps one entry per number', () async {
        const input = CustomerInput(
          name: 'Lakshmi',
          phone: '9876500002',
          source: 'Walk-in',
          tags: ['Bridal'],
          note: 'Prefers weekends',
        );
        final created = await customers.create(input);
        expect(created.notes.single.text, 'Prefers weekends');
        await expectLater(
          customers.create(input),
          throwsA(
            isA<AppException>()
                .having((e) => e.kind, 'kind', AppErrorKind.conflict)
                .having((e) => e.fieldErrors.keys, 'fields', contains('phone')),
          ),
        );
        expect((await customers.findByPhone(input.phone))?.id, created.id);
        expect(await customers.findByPhone('9876500003'), isNull);
        final updated = await customers.update(
          created.id,
          const CustomerInput(
            name: 'Lakshmi Devi',
            phone: '9876500002',
            source: 'Walk-in',
          ),
        );
        expect(updated.name, 'Lakshmi Devi');
        await customers.addNote(created.id, 'Called');
        await customers.setFollowUp(
          created.id,
          DateTime.now().toUtc().add(const Duration(days: 1)),
        );
        final found = await customers.fetchPage(
          const CustomerQuery(search: 'Lakshmi', withFollowUpOnly: true),
          1,
        );
        expect(found.items.single.id, created.id);
        await customers.delete(created.id);
        await expectLater(
          customers.getById(created.id),
          throwsApp(AppErrorKind.notFound),
        );
      });

      test('a banner is checked, sent for review and followed', () async {
        final promotions = HttpPromotionRepository(client);
        final config = await promotions.config();
        expect(config.salesOn, isTrue);
        expect(config.rate(BannerReach.local, 7)?.price, const Money(58882));
        final picture = File('${Directory.systemTemp.path}/contract-banner.png')
          ..writeAsBytesSync(_bannerPng());
        BannerDraft draft(String area) => BannerDraft(
          title: 'Contract banner',
          image: FileImageRef(picture.path, picture.lengthSync()),
          areaName: area,
          latitude: 17.4965,
          longitude: 78.3563,
        );
        await expectLater(
          promotions.save(draft(''), submit: true),
          throwsA(
            isA<AppException>().having(
              (e) => e.fieldErrors.keys,
              'fields',
              contains('areaName'),
            ),
          ),
        );
        final requestId = const Uuid().v4();
        final sent = await promotions.save(
          draft('Miyapur'),
          submit: true,
          requestId: requestId,
        );
        expect(sent.status, BannerStatus.pending);
        // A retried save makes no second banner.
        final again = await promotions.save(
          draft('Miyapur'),
          submit: true,
          requestId: requestId,
        );
        expect(again.id, sent.id);
        expect((await promotions.get(sent.id)).totals.views, 0);
        expect(
          (await promotions.availability(draft('Miyapur'))).freeNow,
          isTrue,
        );
        // Nothing is paid for before MGO approves it.
        await expectLater(
          promotions.startPayment(sent.id),
          throwsA(isA<AppException>()),
        );
        await promotions.delete(sent.id);
        expect(
          (await promotions.list()).map((c) => c.id),
          isNot(contains(sent.id)),
        );
      });

      test('the plan and support requests work', () async {
        final subscriptions = HttpSubscriptionRepository(client);
        final current = await subscriptions.current();
        expect(current.active, isTrue);
        expect(current.listingQuota.used, greaterThan(0));
        final billing = await HttpBillingRepository(client).overview();
        expect(billing.accountToken, isNotEmpty);
        expect(billing.razorpayOffered, isFalse);
      });

      test('support replies reach the merchant', () async {
        final support = HttpSupportRepository(client);
        final reference = await support.createRequest(
          subject: 'Test',
          message: 'From the contract test',
        );
        expect(reference, startsWith('SR-'));
        final sent = (await support.requests()).first;
        expect(sent.reference, reference);
        expect(sent.message, 'From the contract test');
        expect(sent.status, SupportStatus.open);
        expect(sent.replies, isEmpty);

        final staff = await admin();
        await staff.post<void>(
          '/admin/support/${sent.id}/notes',
          data: {
            'notes': ['For staff only'],
            'status': 'RESOLVED',
          },
        );
        await staff.post<void>(
          '/admin/support/${sent.id}/replies',
          data: {'message': 'This is sorted now.'},
        );
        final answered = await support.request(sent.id);
        expect(answered.status, SupportStatus.resolved);
        expect(answered.replies.map((r) => r.message), ['This is sorted now.']);
        final inbox = await HttpNotificationRepository(client).fetchPage(1);
        expect(
          inbox.items.map((n) => n.route),
          contains('/support/requests/${sent.id}'),
        );
        await expectLater(
          support.request('00000000-0000-4000-8000-000000000000'),
          throwsApp(AppErrorKind.notFound),
        );
      });

      test('a new merchant is approved once and publishes', () async {
        const number = '9000000083';
        final newcomer = Device();
        final first = await newcomer.signIn(number);
        expect(first.accountStatus, AccountStatus.registered);
        await newcomer.auth.register(registration(number, 'Fresh Jewels'));

        final staff = await admin();
        final requests = await staff.get<Map<String, dynamic>>(
          '/admin/merchant-access-requests',
          queryParameters: {'status': 'PENDING', 'limit': 100},
        );
        final request = ((requests.data!['data'] as Map)['items'] as List)
            .cast<Map>()
            .firstWhere((r) => r['phone'] == number);
        expect(request['documents'], hasLength(2));
        await staff.patch<void>(
          '/admin/merchant-access-requests/${request['id']}',
          data: {'status': 'APPROVED'},
        );
        final session = await newcomer.auth.refresh(first);
        expect(session.accountStatus, AccountStatus.active);
        expect(session.businessName, 'Fresh Jewels');

        // The one approval also verified the documents.
        final theirs = HttpMerchantRepository(newcomer.client);
        final record = await HttpKycRepository(newcomer.client).load();
        expect(record.status, KycStatus.approved);
        expect(record.documents, hasLength(2));
        // The signed link opens; the same address without it does not.
        final link = (record.documents.first.image! as NetworkImageRef).url;
        expect((await Dio().get<void>(link)).statusCode, 200);
        await expectLater(
          Dio().get<void>(link.split('?').first),
          throwsA(isA<DioException>()),
        );

        final profile = await theirs.getProfile();
        expect(profile.gstNumber, '37ABCDE1234F1Z5');
        expect((await theirs.storeQr()).link, isNotEmpty);

        await theirs.updateProfile(
          profile.copyWith(latitude: 16.5062, longitude: 80.648),
        );
        final shop = HttpListingRepository(
          newcomer.client,
          shopLocation: () async {
            final p = await theirs.getProfile();
            return (p.latitude!, p.longitude!);
          },
        );
        final loaded = await HttpConfigRepository(newcomer.client).load();
        final grade = loaded.schemas[MetalType.gold]!.details
            .firstWhere((s) => s.field == ListingField.gradeId)
            .options
            .first;
        final listing = await shop.save(
          ListingContent(
            metal: MetalType.gold,
            categoryId: loaded.categoriesFor(MetalType.gold).first.id,
            images: [photo],
            values: {
              ListingField.productName: 'First listing',
              ListingField.productDescription: 'From a newly approved shop',
              ListingField.gradeId: grade.value,
              ListingField.weight: '4',
            },
          ),
          submit: true,
        );
        expect(listing.status, ListingStatus.pending);
        await staff.patch<void>(
          '/admin/products/${listing.id}/status',
          data: {'status': 'APPROVED'},
        );
        expect(
          (await shop.getById(listing.id)).listing.status,
          ListingStatus.approved,
        );
      });

      test('help works before sign-in, without merchant settings', () async {
        final signedOut = await HttpConfigRepository(Device().client).load();
        expect(signedOut.categories, isEmpty);
        expect(signedOut.support.faqs, isEmpty);
      });

      test('a registration and then an account can be deleted', () async {
        final applicant = Device();
        const number = '9000000077';
        var session = await applicant.signIn(number);
        await applicant.auth.register(registration(number, 'Leaving Jewels'));
        session = await applicant.auth.refresh(session);
        expect(session.accountStatus, AccountStatus.pendingApproval);

        await applicant.auth.deleteAccount(session);
        expect(await applicant.phone.current(), isNull);
        session = await applicant.signIn(number);
        expect(session.accountStatus, AccountStatus.registered);

        await applicant.auth.register(registration(number, 'Leaving Jewels'));
        final staff = await admin();
        final requests = await staff.get<Map<String, dynamic>>(
          '/admin/merchant-access-requests',
          queryParameters: {'status': 'PENDING', 'limit': 100},
        );
        final request = ((requests.data!['data'] as Map)['items'] as List)
            .cast<Map>()
            .firstWhere((r) => r['phone'] == number);
        await staff.patch<void>(
          '/admin/merchant-access-requests/${request['id']}',
          data: {'status': 'APPROVED'},
        );
        session = await applicant.signIn(number);
        expect(session.accountStatus, AccountStatus.active);

        await applicant.auth.deleteAccount(session);
        expect(applicant.tokens.value, isNull);
        session = await applicant.signIn(number);
        expect(session.accountStatus, AccountStatus.registered);
      });

      test('signing out ends the session', () async {
        final refresh = device.tokens.value!.refreshToken;
        await device.auth.signOut();
        expect(device.tokens.value, isNull);
        await expectLater(
          merchants.getProfile(),
          throwsApp(AppErrorKind.forbidden),
        );
        // The old session cannot be renewed.
        device.tokens.value = Tokens('expired', refresh);
        await expectLater(
          merchants.getProfile(),
          throwsApp(AppErrorKind.forbidden),
        );
        expect(device.expired, isTrue);
      });
    },
    skip: api.isEmpty ? 'Needs a local server: --dart-define=LIVE_API' : null,
  );
}
