import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/app/router/redirect.dart';
import 'package:mgo_merchant/core/models/listing.dart';
import 'package:mgo_merchant/core/models/merchant.dart';
import 'package:mgo_merchant/core/models/money.dart';
import 'package:mgo_merchant/core/models/reporting.dart';
import 'package:mgo_merchant/core/rules/listing_rules.dart';
import 'package:mgo_merchant/core/rules/report_rules.dart';
import 'package:mgo_merchant/core/utils/clock.dart';
import 'package:mgo_merchant/core/utils/formatters.dart';
import 'package:mgo_merchant/data/mock/sample_config.dart';
import 'package:mgo_merchant/features/auth/providers/session_controller.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

Listing listing(
  ListingStatus status, {
  ListingContent content = const ListingContent(),
  bool booked = false,
}) => Listing(
  id: 'l-1',
  code: 'MGO-L-1',
  status: status,
  content: content,
  createdAt: d(2026, 1, 1),
  updatedAt: d(2026, 1, 1),
  hasBookingHistory: booked,
);

const verified = PublishContext(
  accountStatus: AccountStatus.active,
  kycStatus: KycStatus.approved,
);

final config = sampleAppConfig();

ListingContent complete(MetalType metal, [Map<ListingField, String>? extra]) =>
    ListingContent(
      metal: metal,
      categoryId: sampleCategoryId(metal, 'rings'),
      images: const [SampleImage(JewelleryKind.ring, MetalType.gold)],
      values: {
        ListingField.productName: 'Ring',
        ListingField.productDescription: 'A ring',
        ListingField.purity: metal == MetalType.silver ? '925' : '18K',
        ListingField.weight: '4.125',
        ListingField.ornamentPrice: '1000',
        ListingField.overallCost: '1100',
        ListingField.expectedSellingPrice: '1200.50',
        ...?extra,
      },
    );

void main() {
  group('money and weight', () {
    test('parse without floating point', () {
      expect(Money.tryParse('1,23,456.78')!.paise, 12345678);
      expect(Money.tryParse('0.1')!.paise, 10);
      expect(Money.tryParse('1.005'), isNull);
      expect(Money.tryParse('-1'), isNull);
      expect(Money.tryParse('abc'), isNull);
      expect(const Money(125050).toDecimalString(), '1250.50');
      expect(Weight.tryParse('42.5')!.milligrams, 42500);
      expect(const Weight(8250).toDecimalString(), '8.25');
    });

    test('format for India', () {
      expect(Formatters.money(const Money.rupees(342000)), '₹3,42,000');
      expect(Formatters.money(null), '—');
      expect(Formatters.compact(12430), '12.4k');
      expect(Formatters.compact(310000), '3.1L');
      expect(Formatters.maskedPhone('9000000001'), '+91 ••••• •0001');
      expect(Formatters.initials('Sri Lakshmi Jewellers (Sample)'), 'SJ');
    });
  });

  group('report dates', () {
    DateRange resolve(DatePreset preset, DateTime today) =>
        DateRangeResolver.resolve(preset, today, weekStartsOn: DateTime.monday);

    // 27 November 2026 is a Friday.
    final today = d(2026, 11, 27);

    test('presets', () {
      expect(
        resolve(DatePreset.yesterday, today),
        DateRange(d(2026, 11, 26), d(2026, 11, 26)),
      );
      expect(
        resolve(DatePreset.thisWeek, today),
        DateRange(d(2026, 11, 23), today),
      );
      expect(
        resolve(DatePreset.lastWeek, today),
        DateRange(d(2026, 11, 16), d(2026, 11, 22)),
      );
      expect(
        resolve(DatePreset.lastMonth, today),
        DateRange(d(2026, 10, 1), d(2026, 10, 31)),
      );
      expect(
        resolve(DatePreset.lastYear, today),
        DateRange(d(2025, 1, 1), d(2025, 12, 31)),
      );
    });

    test('cross year and leap boundaries', () {
      expect(
        resolve(DatePreset.lastMonth, d(2027, 1, 5)),
        DateRange(d(2026, 12, 1), d(2026, 12, 31)),
      );
      expect(
        resolve(DatePreset.lastMonth, d(2028, 3, 1)),
        DateRange(d(2028, 2, 1), d(2028, 2, 29)),
      );
    });

    test('local dates become UTC query boundaries', () {
      final range = DateRange(d(2026, 11, 1), d(2026, 11, 2));
      expect(
        range.utcStart(MerchantTime.ist),
        DateTime.utc(2026, 10, 31, 18, 30),
      );
      expect(
        range.utcEndExclusive(MerchantTime.ist),
        DateTime.utc(2026, 11, 2, 18, 30),
      );
      // Late evening UTC is already the next day in India.
      expect(
        MerchantTime.ist.dateOf(DateTime.utc(2026, 11, 26, 20)),
        d(2026, 11, 27),
      );
    });

    test('custom ranges are validated', () {
      String? check(DateRange range) =>
          DateRangeResolver.validateCustom(range, today, maxDays: 366);
      expect(check(DateRange(d(2026, 11, 2), d(2026, 11, 1))), isNotNull);
      expect(check(DateRange(d(2026, 11, 27), d(2026, 11, 28))), isNotNull);
      expect(check(DateRange(d(2024, 1, 1), d(2026, 1, 1))), isNotNull);
      expect(check(DateRange(d(2026, 11, 1), today)), isNull);
    });

    test('previous period has the same length', () {
      expect(
        DateRangeResolver.previous(DateRange(d(2026, 11, 1), today)),
        DateRange(d(2026, 10, 5), d(2026, 10, 31)),
      );
    });
  });

  group('analytics rules', () {
    test('a zero denominator has no rate', () {
      expect(Conversion.viewToContact(MetricTotals.zero), isNull);
      expect(
        Conversion.touchToContact(const MetricTotals(views: 5, contacts: 1)),
        isNull,
      );
      expect(Formatters.percent(null), '—');
      expect(
        Conversion.touchRate(const MetricTotals(views: 200, touches: 50)),
        25,
      );
    });

    test('low engagement needs enough traffic', () {
      final rules = config.reports.lowEngagement;
      expect(
        LowEngagement.reason(const MetricTotals(views: 50), rules),
        isNull,
      );
      expect(
        LowEngagement.reason(const MetricTotals(views: 500), rules),
        contains('below'),
      );
      expect(
        LowEngagement.reason(
          const MetricTotals(views: 500, touches: 100, contacts: 20),
          rules,
        ),
        isNull,
      );
    });

    test('listings without a conversion rate rank last', () {
      final rows = [
        ListingPerformance(listing(ListingStatus.approved), MetricTotals.zero),
        ListingPerformance(
          listing(ListingStatus.sold),
          const MetricTotals(views: 10),
        ),
      ];
      expect(Ranking.sort(rows, RankBy.conversion).first.totals.views, 10);
    });
  });

  group('listing actions', () {
    List<ListingAction> actions(ListingStatus status) => [
      for (final o in ListingActionPolicy.actionsFor(listing(status), verified))
        o.action,
    ];

    test('depend on status', () {
      expect(actions(ListingStatus.draft), [
        ListingAction.edit,
        ListingAction.submit,
        ListingAction.delete,
      ]);
      expect(actions(ListingStatus.approved), contains(ListingAction.pause));
      expect(actions(ListingStatus.shelved).first, ListingAction.resume);
      expect(actions(ListingStatus.hold), isEmpty);
      expect(actions(ListingStatus.sold), isEmpty);
      expect(actions(ListingStatus.hidden), [ListingAction.contactSupport]);
    });

    test('KYC blocks publishing and bookings block delete', () {
      final options = ListingActionPolicy.actionsFor(
        listing(ListingStatus.draft, booked: true),
        const PublishContext(
          accountStatus: AccountStatus.active,
          kycStatus: KycStatus.pending,
        ),
      );
      bool enabled(ListingAction a) =>
          options.firstWhere((o) => o.action == a).enabled;
      expect(enabled(ListingAction.submit), isFalse);
      expect(enabled(ListingAction.delete), isFalse);
      expect(enabled(ListingAction.edit), isTrue);
    });

    test('only material edits need a new review', () {
      final content = complete(MetalType.gold);
      final live = listing(ListingStatus.approved, content: content);
      expect(
        ListingActionPolicy.requiresReview(
          live,
          content.withValue(ListingField.expectedSellingPrice, '999'),
        ),
        isFalse,
      );
      expect(
        ListingActionPolicy.requiresReview(
          live,
          content.withValue(ListingField.weight, '5'),
        ),
        isTrue,
      );
      expect(
        ListingActionPolicy.requiresReview(
          listing(ListingStatus.draft, content: content),
          content.withValue(ListingField.weight, '5'),
        ),
        isFalse,
      );
    });
  });

  group('validation', () {
    Map<String, String> check(ListingContent c, {bool submit = true}) =>
        ListingValidator.validate(c, config, forSubmit: submit);

    test('a draft needs only a metal, category and name', () {
      final draft = ListingContent(
        metal: MetalType.gold,
        categoryId: sampleCategoryId(MetalType.gold, 'rings'),
        values: const {ListingField.productName: 'Ring'},
      );
      expect(check(draft, submit: false), isEmpty);
      expect(
        check(draft).keys,
        containsAll(['productDescription', 'weight', 'productImages']),
      );
    });

    test('a complete listing passes', () {
      expect(check(complete(MetalType.gold)), isEmpty);
    });

    test('diamond fields are required for diamonds', () {
      expect(
        check(complete(MetalType.diamond)).keys,
        containsAll([
          'diamondType',
          'shape',
          'clarity',
          'carat',
          'numberOfDiamonds',
        ]),
      );
    });

    test('wastage is a percentage up to 30', () {
      Map<String, String> wastage(String v) =>
          check(complete(MetalType.gold, {ListingField.wastageCharges: v}));
      expect(wastage('30'), isEmpty);
      expect(wastage('0'), isEmpty);
      expect(wastage('30.5').keys, ['wastageCharges']);
    });

    test('changing metal clears metal-specific values', () {
      final next = complete(MetalType.gold).withMetal(MetalType.silver);
      expect(next.categoryId, isNull);
      expect(next.value(ListingField.purity), isEmpty);
      expect(next.value(ListingField.productName), 'Ring');
    });

    test('unsupported or large photos are rejected', () {
      final rules = config.uploadRules;
      expect(ListingValidator.checkImage('a.JPG', 100, rules), isNull);
      expect(ListingValidator.checkImage('a.heic', 100, rules), isNotNull);
      expect(
        ListingValidator.checkImage('a.png', rules.maxBytes + 1, rules),
        isNotNull,
      );
    });
  });

  group('redirects', () {
    const signedOut = SessionState();
    SessionState as(AccountStatus status) => SessionState(
      session: Session(phone: '9000000001', accountStatus: status),
    );

    test('follow the session', () {
      expect(
        sessionRedirect(const SessionState(restoring: true), '/home'),
        '/splash',
      );
      expect(sessionRedirect(signedOut, '/listings'), '/login');
      expect(sessionRedirect(signedOut, '/register'), isNull);
      expect(
        sessionRedirect(as(AccountStatus.suspended), '/home'),
        '/account-status',
      );
      expect(sessionRedirect(as(AccountStatus.suspended), '/support'), isNull);
      expect(sessionRedirect(as(AccountStatus.active), '/login/otp'), '/home');
      expect(sessionRedirect(as(AccountStatus.active), '/listings'), isNull);
    });
  });
}
