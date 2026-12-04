import '../../core/models/kyc.dart';
import '../../core/models/account.dart';
import '../../core/models/crm.dart';
import '../../core/models/listing.dart';
import '../../core/models/merchant.dart';
import '../../core/models/reporting.dart';
import '../../core/models/support.dart';
import '../../core/utils/clock.dart';
import 'sample_config.dart';
import 'sample_scenario.dart';
import 'sample_seed.dart';

/// How much engagement a sample listing attracts.
class Traffic {
  const Traffic(
    this.dailyViews, {
    this.touchRatio = 0.22,
    this.contactRatio = 0.035,
  });

  final int dailyViews;
  final double touchRatio;
  final double contactRatio;
}

/// In-memory data shared by every mock repository. Reset on app restart.
///
/// Dashboard, reports, rankings and listing analytics all add up the same daily
/// events, so their totals agree.
class MockStore {
  MockStore(this.clock, this.variant) {
    seedStore(this);
  }

  final Clock clock;
  final SeedVariant variant;
  static const zone = MerchantTime.ist;

  final listings = <Listing>[];
  final traffic = <String, Traffic>{};
  final enquiries = <Enquiry>[];
  final customers = <Customer>[];

  /// Blocked people, and their enquiries kept out of [enquiries].
  final blocked = <BlockedCustomer>[];
  final hiddenEnquiries = <Enquiry>[];
  final notifications = <AppNotification>[];
  final supportRequests = <SupportRequest>[];
  late MerchantProfile profile;

  /// Set once documents are sent in this session.
  List<KycDocument>? kycDocuments;

  int _sequence = 5000;

  String nextId(String prefix) => '$prefix-${++_sequence}';

  Listing? listing(String id) {
    for (final l in listings) {
      if (l.id == id) return l;
    }
    return null;
  }

  Subscription subscription() {
    final today = zone.today(clock);
    final expired = variant == SeedVariant.expiredPlan;
    final plan = samplePlans[variant == SeedVariant.empty ? 0 : 1];
    final counted = listings
        .where(
          (l) =>
              l.status == ListingStatus.approved ||
              l.status == ListingStatus.pending,
        )
        .length;
    final quota = Quota(
      'Live and pending listings',
      counted,
      plan.listingLimit,
    );
    final start = today.subtract(Duration(days: expired ? 400 : 120));
    return Subscription(
      plan: plan,
      active: !expired,
      startsOn: start,
      endsOn: start.add(const Duration(days: 365)),
      listingQuota: quota,
      quotas: [quota],
    );
  }

  /// Engagement of one listing on one merchant-timezone date.
  MetricTotals eventsOn(Listing listing, DateTime date) {
    final profile = traffic[listing.id];
    final published = listing.publishedAt;
    if (profile == null || published == null || profile.dailyViews == 0) {
      return MetricTotals.zero;
    }
    final today = zone.today(clock);
    // Listings that left the marketplace stop collecting on that day.
    final last = listing.status == ListingStatus.approved
        ? today
        : zone.dateOf(listing.updatedAt);
    if (date.isBefore(zone.dateOf(published)) || date.isAfter(last)) {
      return MetricTotals.zero;
    }
    final day = date.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    double random(int salt) => _hash(listing.id, day * 8 + salt) % 1000 / 1000;

    var views = profile.dailyViews * (0.6 + random(0) * 0.8);
    if (date.weekday >= DateTime.saturday) views *= 1.35;
    if (date == today) {
      final wall = zone.toWall(clock.nowUtc());
      views *= (wall.hour * 60 + wall.minute) / (24 * 60);
    }
    final seen = views.round();
    int share(double ratio, int salt) {
      final value = seen * ratio * (0.6 + random(salt) * 0.8);
      final whole = value.floor();
      final extra = random(salt + 1) < value - whole ? 1 : 0;
      return (whole + extra).clamp(0, seen);
    }

    return MetricTotals(
      views: seen,
      touches: share(profile.touchRatio, 1),
      contacts: share(profile.contactRatio, 3),
    );
  }

  MetricTotals totalsFor(Listing listing, DateRange range) {
    var total = MetricTotals.zero;
    final published = listing.publishedAt;
    if (published == null) return total;
    var date = zone.dateOf(published);
    if (date.isBefore(range.start)) date = range.start;
    while (!date.isAfter(range.end)) {
      total += eventsOn(listing, date);
      date = date.add(const Duration(days: 1));
    }
    return total;
  }

  MetricTotals lifetime(Listing listing) {
    final published = listing.publishedAt;
    if (published == null) return MetricTotals.zero;
    return totalsFor(
      listing,
      DateRange(zone.dateOf(published), zone.today(clock)),
    );
  }

  static int _hash(String text, int salt) {
    var x = 2166136261;
    for (final unit in text.codeUnits) {
      x = ((x ^ unit) * 16777619) & 0xffffffff;
    }
    x = ((x ^ salt) * 16777619) & 0xffffffff;
    x ^= x >> 15;
    x = (x * 2246822519) & 0xffffffff;
    return x ^ (x >> 13);
  }
}
