import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/core/errors/app_exception.dart';
import 'package:mgo_merchant/core/models/crm.dart';
import 'package:mgo_merchant/core/models/listing.dart';
import 'package:mgo_merchant/core/models/merchant.dart';
import 'package:mgo_merchant/core/models/reporting.dart';
import 'package:mgo_merchant/core/rules/listing_rules.dart';
import 'package:mgo_merchant/core/utils/clock.dart';
import 'package:mgo_merchant/data/mock/mock_auth_repository.dart';
import 'package:mgo_merchant/data/mock/mock_promotions.dart';
import 'package:mgo_merchant/data/mock/mock_repositories.dart';
import 'package:mgo_merchant/core/models/promotion.dart';
import 'package:mgo_merchant/data/mock/mock_store.dart';
import 'package:mgo_merchant/data/mock/sample_scenario.dart';
import 'package:mgo_merchant/data/repositories/repositories.dart';

import 'support/harness.dart';

MockBackend backend([SampleScenario scenario = SampleScenario.normal]) =>
    MockBackend(MockStore(testClock, scenario.seed), scenario, Duration.zero);

Matcher failsWith(AppErrorKind kind) =>
    throwsA(isA<AppException>().having((e) => e.kind, 'kind', kind));

class MovableClock extends Clock {
  DateTime now = testClock.instant;

  @override
  DateTime nowUtc() => now;
}

void main() {
  group('sample sign-in', () {
    late MovableClock clock;
    late MockAuthRepository auth;
    setUp(() {
      clock = MovableClock();
      auth = MockAuthRepository(clock, Duration.zero);
    });

    test('resolves each account state', () async {
      await auth.requestOtp('9000000001');
      final active = await auth.verifyOtp('9000000001', '123456');
      expect(active.accountStatus, AccountStatus.active);

      await auth.requestOtp('9876543210');
      final unknown = await auth.verifyOtp('9876543210', '123456');
      expect(unknown.accountStatus, AccountStatus.registered);
    });

    test('limits wrong codes and expires old ones', () async {
      await auth.requestOtp('9000000001');
      for (var i = 0; i < 4; i++) {
        await expectLater(
          auth.verifyOtp('9000000001', '000000'),
          failsWith(AppErrorKind.validation),
        );
      }
      await expectLater(
        auth.verifyOtp('9000000001', '000000'),
        failsWith(AppErrorKind.rateLimited),
      );
      await auth.requestOtp('9000000001');
      clock.now = clock.now.add(const Duration(minutes: 6));
      await expectLater(
        auth.verifyOtp('9000000001', '123456'),
        failsWith(AppErrorKind.validation),
      );
    });

    test('stores no session', () async {
      expect(await auth.restoreSession(), isNull);
    });
  });

  group('listings', () {
    late MockBackend data;
    late MockListingRepository listings;
    setUp(() {
      data = backend();
      listings = MockListingRepository(data);
    });

    Listing byStatus(ListingStatus status) =>
        data.store.listings.firstWhere((l) => l.status == status);

    test('page, filter and search', () async {
      final first = await listings.fetchPage(const ListingQuery(), 1);
      expect(first.items, hasLength(listingPageSize));
      expect(first.total, 32);
      expect(first.hasMore, isTrue);
      final last = await listings.fetchPage(const ListingQuery(), 4);
      expect(last.items, hasLength(2));
      expect(last.hasMore, isFalse);

      final rejected = await listings.fetchPage(
        const ListingQuery(status: ListingStatus.rejected),
        1,
      );
      expect(rejected.total, 2);
      final found = await listings.fetchPage(
        const ListingQuery(search: 'jhumka'),
        1,
      );
      expect(found.total, 2);
    });

    test('sorts by performance', () async {
      final page = await listings.fetchPage(
        const ListingQuery(sort: ListingSort.performance),
        1,
      );
      final views = [for (final r in page.items) r.totals.views];
      expect(views, [...views]..sort((a, b) => b.compareTo(a)));
    });

    test('a retried action changes nothing twice', () async {
      final live = byStatus(ListingStatus.approved);
      final paused = await listings.performAction(live.id, ListingAction.pause);
      final again = await listings.performAction(live.id, ListingAction.pause);
      expect(paused.status, ListingStatus.shelved);
      expect(again.updatedAt, paused.updatedAt);
    });

    test('refuses actions the status does not offer', () async {
      await expectLater(
        listings.performAction(
          byStatus(ListingStatus.sold).id,
          ListingAction.pause,
        ),
        failsWith(AppErrorKind.forbidden),
      );
    });

    test('detects a newer edit', () async {
      final draft = byStatus(ListingStatus.draft);
      await expectLater(
        listings.save(
          draft.content,
          id: draft.id,
          expectedUpdatedAt: DateTime.utc(2000),
          submit: false,
        ),
        failsWith(AppErrorKind.conflict),
      );
    });

    test('submits a draft for review', () async {
      final draft = byStatus(ListingStatus.draft);
      final saved = await listings.save(
        draft.content,
        id: draft.id,
        expectedUpdatedAt: draft.updatedAt,
        submit: true,
      );
      expect(saved.status, ListingStatus.pending);
    });

    test('a material edit sends a live listing to review', () async {
      final live = byStatus(ListingStatus.approved);
      final priced = await listings.save(
        live.content.withValue(ListingField.expectedSellingPrice, '10'),
        id: live.id,
        submit: false,
      );
      expect(priced.status, ListingStatus.approved);
      final heavier = await listings.save(
        priced.content.withValue(ListingField.weight, '99'),
        id: live.id,
        submit: false,
      );
      expect(heavier.status, ListingStatus.pending);
    });

    test('rejects an unsupported photo', () async {
      final draft = byStatus(ListingStatus.draft);
      await expectLater(
        listings.save(
          draft.content.copyWith(images: const [FileImageRef('x.gif', 10)]),
          id: draft.id,
          submit: false,
        ),
        failsWith(AppErrorKind.validation),
      );
    });

    test('keeps booked and sold listings', () async {
      for (final status in [ListingStatus.hold, ListingStatus.sold]) {
        await expectLater(
          listings.delete(byStatus(status).id),
          failsWith(AppErrorKind.forbidden),
        );
      }
    });

    test(
      'a banner is checked, reviewed and deleted only while unpaid',
      () async {
        final promotions = MockPromotionRepository(data);
        await expectLater(
          promotions.save(const BannerDraft(), submit: true),
          failsWith(AppErrorKind.validation),
        );
        await expectLater(
          promotions.delete('b-live'),
          failsWith(AppErrorKind.forbidden),
        );
        await promotions.delete('b-approved');
        expect((await promotions.list()).map((c) => c.id), ['b-live']);
        expect(stateLabel('ANDHRA PRADESH'), 'Andhra Pradesh');
        expect(stateLabel('JAMMU AND KASHMIR'), 'Jammu and Kashmir');
      },
    );

    test('gold above the plan limit cannot be submitted', () async {
      // The sample merchant is on Premium: up to 150 g.
      final draft = byStatus(ListingStatus.draft).content;
      ListingContent heavy(String grams) =>
          draft.withValue(ListingField.weight, grams);
      await expectLater(
        listings.save(heavy('150.001'), submit: true),
        failsWith(AppErrorKind.forbidden),
      );
      // It can still be kept as a draft, and the limit itself is allowed.
      await listings.save(heavy('200'), submit: false);
      final allowed = await listings.save(heavy('150'), submit: true);
      expect(allowed.status, ListingStatus.pending);
      await expectLater(
        listings.save(
          heavy('151'),
          id: allowed.id,
          submit: false,
          expectedUpdatedAt: allowed.updatedAt,
        ),
        failsWith(AppErrorKind.forbidden),
      );
    });

    test('counts only the gold in a piece', () {
      const ring = ListingContent(
        metal: MetalType.diamond,
        values: {
          ListingField.weight: '3',
          ListingField.secondGradeId: 'gold-18k',
          ListingField.secondQuantity: '8.5',
        },
      );
      expect(ring.goldMilligrams, 8500);
      expect(
        const ListingContent(
          metal: MetalType.silver,
          values: {ListingField.weight: '900'},
        ).goldMilligrams,
        0,
      );
    });

    test('expired plan and pending KYC block submission', () async {
      for (final scenario in [
        SampleScenario.expiredPlan,
        SampleScenario.kycPending,
      ]) {
        final blocked = backend(scenario);
        final draft = blocked.store.listings.firstWhere(
          (l) => l.status == ListingStatus.draft,
        );
        await expectLater(
          MockListingRepository(
            blocked,
          ).performAction(draft.id, ListingAction.submit),
          failsWith(AppErrorKind.forbidden),
        );
      }
    });

    test('offline scenario fails with a network error', () async {
      await expectLater(
        MockListingRepository(backend(SampleScenario.offline)).statusCounts(),
        failsWith(AppErrorKind.network),
      );
    });
  });

  group('analytics', () {
    test('overview, categories and listings reconcile', () async {
      final analytics = MockAnalyticsRepository(backend());
      for (final preset in DatePreset.values) {
        final filter = ReportFilter(preset: preset);
        final overview = await analytics.overview(filter);
        final categories = await analytics.categoryBreakdown(
          filter,
          bySubcategory: false,
        );
        final rows = await analytics.listingPerformance(filter);
        MetricTotals sum(Iterable<MetricTotals> all) =>
            all.fold(MetricTotals.zero, (a, b) => a + b);
        expect(sum(categories.map((r) => r.totals)), overview.totals);
        expect(sum(rows.map((r) => r.totals)), overview.totals);
        expect(
          sum(overview.trend.points.map((p) => p.totals)),
          overview.totals,
        );
      }
    });

    test('breakdowns add up to the totals', () async {
      final result = await MockAnalyticsRepository(
        backend(),
      ).listingAnalytics('l-22', const ReportFilter());
      int sum(Map<String, int> m) => m.values.fold(0, (a, b) => a + b);
      expect(result.totals.views, greaterThan(0));
      expect(sum(result.touchBreakdown), result.totals.touches);
      expect(sum(result.contactBreakdown), result.totals.contacts);
    });

    test('unpublished listings have no events', () async {
      final data = backend();
      for (final l in data.store.listings) {
        if (l.publishedAt == null) {
          expect(data.store.lifetime(l), MetricTotals.zero);
        }
      }
    });
  });

  group('enquiries and customers', () {
    late MockBackend data;
    late MockEnquiryRepository enquiries;
    late MockCustomerRepository customers;
    setUp(() {
      data = backend();
      enquiries = MockEnquiryRepository(data);
      customers = MockCustomerRepository(data);
    });

    test('status follows the allowed steps and keeps history', () async {
      await expectLater(
        enquiries.updateStatus('e-1', 'converted'),
        failsWith(AppErrorKind.forbidden),
      );
      final updated = await enquiries.updateStatus(
        'e-1',
        'contacted',
        note: 'Spoke today',
      );
      expect(updated.status, 'contacted');
      expect(updated.history.last.note, 'Spoke today');
      expect(updated.history.last.fromStatus, 'new');
    });

    test('closing clears the follow-up', () async {
      expect((await enquiries.getById('e-6')).followUp, isNotNull);
      final closed = await enquiries.updateStatus('e-6', 'closed');
      expect(closed.followUp, isNull);
    });

    test('saving an enquirer twice makes one customer', () async {
      final before = data.store.customers.length;
      final first = await enquiries.saveToCustomerBook('e-1');
      final second = await enquiries.saveToCustomerBook('e-1');
      expect(second.id, first.id);
      expect(data.store.customers, hasLength(before + 1));
    });

    test('customer input is validated and numbers are unique', () async {
      const walkIn = CustomerInput(
        name: 'New Person',
        phone: '9812345678',
        source: 'Walk-in',
      );
      final added = await customers.create(walkIn);
      expect(added.isSample, isFalse);
      await expectLater(
        customers.create(walkIn),
        failsWith(AppErrorKind.conflict),
      );
      await expectLater(
        customers.create(
          const CustomerInput(name: '', phone: '12', source: 'Walk-in'),
        ),
        failsWith(AppErrorKind.validation),
      );
    });

    test('deleting a customer unlinks their enquiries', () async {
      final saved = await enquiries.saveToCustomerBook('e-1');
      await customers.delete(saved.id);
      expect((await enquiries.getById('e-1')).customerId, isNull);
    });

    test('follow-ups are soonest first', () async {
      final due = (await customers.followUps()).map((f) => f.due).toList();
      expect(due, [...due]..sort());
    });
  });
}
