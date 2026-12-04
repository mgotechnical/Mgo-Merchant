import '../utils/clock.dart';
import 'listing.dart';

enum Metric {
  views('Views'),
  touches('Touches'),
  contacts('Contacts');

  const Metric(this.label);
  final String label;
}

class MetricTotals {
  const MetricTotals({this.views = 0, this.touches = 0, this.contacts = 0});

  static const zero = MetricTotals();

  final int views;
  final int touches;
  final int contacts;

  int of(Metric metric) => switch (metric) {
    Metric.views => views,
    Metric.touches => touches,
    Metric.contacts => contacts,
  };

  bool get isEmpty => views == 0 && touches == 0 && contacts == 0;

  MetricTotals operator +(MetricTotals other) => MetricTotals(
    views: views + other.views,
    touches: touches + other.touches,
    contacts: contacts + other.contacts,
  );

  @override
  bool operator ==(Object other) =>
      other is MetricTotals &&
      other.views == views &&
      other.touches == touches &&
      other.contacts == contacts;

  @override
  int get hashCode => Object.hash(views, touches, contacts);

  @override
  String toString() => 'MetricTotals($views, $touches, $contacts)';
}

enum DatePreset {
  today('Today'),
  yesterday('Yesterday'),
  thisWeek('This week'),
  lastWeek('Last week'),
  thisMonth('This month'),
  lastMonth('Last month'),
  thisYear('This year'),
  lastYear('Last year'),
  custom('Custom');

  const DatePreset(this.label);
  final String label;
}

/// Inclusive calendar dates in the merchant timezone.
class DateRange {
  const DateRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  int get days => end.difference(start).inDays + 1;

  /// Query boundaries: `[utcStart, utcEndExclusive)`.
  DateTime utcStart(MerchantTime zone) => zone.toUtc(start);

  DateTime utcEndExclusive(MerchantTime zone) =>
      zone.toUtc(end.add(const Duration(days: 1)));

  bool contains(DateTime date) => !date.isBefore(start) && !date.isAfter(end);

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DateRange($start, $end)';
}

class ReportFilter {
  const ReportFilter({
    this.preset = DatePreset.thisMonth,
    this.customRange,
    this.metal,
    this.categoryId,
    this.subcategoryId,
    this.listingId,
    this.status,
  });

  final DatePreset preset;
  final DateRange? customRange;
  final MetalType? metal;
  final String? categoryId;
  final String? subcategoryId;
  final String? listingId;
  final ListingStatus? status;

  bool get hasScope =>
      metal != null ||
      categoryId != null ||
      subcategoryId != null ||
      listingId != null ||
      status != null;

  ReportFilter withPeriod(DatePreset next, [DateRange? custom]) => ReportFilter(
    preset: next,
    customRange: custom,
    metal: metal,
    categoryId: categoryId,
    subcategoryId: subcategoryId,
    listingId: listingId,
    status: status,
  );

  ReportFilter withScope({
    MetalType? metal,
    String? categoryId,
    String? subcategoryId,
    String? listingId,
    ListingStatus? status,
  }) => ReportFilter(
    preset: preset,
    customRange: customRange,
    metal: metal,
    categoryId: categoryId,
    subcategoryId: subcategoryId,
    listingId: listingId,
    status: status,
  );

  @override
  bool operator ==(Object other) =>
      other is ReportFilter &&
      other.preset == preset &&
      other.customRange == customRange &&
      other.metal == metal &&
      other.categoryId == categoryId &&
      other.subcategoryId == subcategoryId &&
      other.listingId == listingId &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
    preset,
    customRange,
    metal,
    categoryId,
    subcategoryId,
    listingId,
    status,
  );
}

enum Granularity {
  day('Daily'),
  week('Weekly'),
  month('Monthly');

  const Granularity(this.label);
  final String label;
}

class TrendPoint {
  const TrendPoint(this.start, this.totals);

  /// First date of the bucket.
  final DateTime start;
  final MetricTotals totals;
}

class Trend {
  const Trend(this.granularity, this.points);
  final Granularity granularity;
  final List<TrendPoint> points;
}

class Overview {
  const Overview({
    required this.range,
    required this.totals,
    required this.previous,
    required this.trend,
    required this.asOf,
    this.trackingSince,
  });

  /// First day anything was counted; null for sample data.
  final DateTime? trackingSince;

  final DateRange range;
  final MetricTotals totals;

  /// Same-length period immediately before [range].
  final MetricTotals previous;
  final Trend trend;

  /// Data freshness.
  final DateTime asOf;
}

class CategoryRow {
  const CategoryRow({
    required this.id,
    required this.name,
    required this.listings,
    required this.totals,
  });

  final String id;
  final String name;
  final int listings;
  final MetricTotals totals;
}

class ListingPerformance {
  const ListingPerformance(this.listing, this.totals);
  final Listing listing;
  final MetricTotals totals;
}

class ListingAnalytics {
  const ListingAnalytics({
    required this.listing,
    required this.range,
    required this.totals,
    required this.trend,
    required this.touchBreakdown,
    required this.contactBreakdown,
    required this.asOf,
    this.trackingSince,
  });

  final DateTime? trackingSince;

  final Listing listing;
  final DateRange range;
  final MetricTotals totals;
  final Trend trend;

  /// Label to count; sums to `totals.touches`.
  final Map<String, int> touchBreakdown;
  final Map<String, int> contactBreakdown;
  final DateTime asOf;
}
