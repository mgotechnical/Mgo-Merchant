import '../models/catalog_config.dart';
import '../models/reporting.dart';
import '../utils/clock.dart';

abstract final class DateRangeResolver {
  /// [today] is a calendar date in the merchant timezone. "This …" periods run
  /// to date; "Last …" periods are complete.
  static DateRange resolve(
    DatePreset preset,
    DateTime today, {
    required int weekStartsOn,
    DateRange? custom,
  }) {
    final day = dateOnly(today);
    DateTime shift(DateTime d, int days) =>
        DateTime.utc(d.year, d.month, d.day + days);
    final weekStart = shift(day, -((day.weekday - weekStartsOn + 7) % 7));
    return switch (preset) {
      DatePreset.today => DateRange(day, day),
      DatePreset.yesterday => DateRange(shift(day, -1), shift(day, -1)),
      DatePreset.thisWeek => DateRange(weekStart, day),
      DatePreset.lastWeek => DateRange(
        shift(weekStart, -7),
        shift(weekStart, -1),
      ),
      DatePreset.thisMonth => DateRange(DateTime.utc(day.year, day.month), day),
      DatePreset.lastMonth => DateRange(
        DateTime.utc(day.year, day.month - 1),
        DateTime.utc(day.year, day.month, 0),
      ),
      DatePreset.thisYear => DateRange(DateTime.utc(day.year), day),
      DatePreset.lastYear => DateRange(
        DateTime.utc(day.year - 1),
        DateTime.utc(day.year - 1, 12, 31),
      ),
      DatePreset.custom => custom ?? DateRange(day, day),
    };
  }

  /// The same number of days immediately before [range].
  static DateRange previous(DateRange range) {
    final start = range.start;
    return DateRange(
      DateTime.utc(start.year, start.month, start.day - range.days),
      DateTime.utc(start.year, start.month, start.day - 1),
    );
  }

  static String? validateCustom(
    DateRange range,
    DateTime today, {
    required int maxDays,
  }) {
    if (range.end.isBefore(range.start)) {
      return 'The start date must be on or before the end date.';
    }
    if (range.end.isAfter(dateOnly(today))) {
      return 'Dates cannot be in the future.';
    }
    if (range.days > maxDays) return 'Choose a range of up to $maxDays days.';
    return null;
  }

  static Granularity granularityFor(int days) {
    if (days <= 31) return Granularity.day;
    if (days <= 183) return Granularity.week;
    return Granularity.month;
  }
}

/// Conversion percentages. A zero denominator has no rate.
abstract final class Conversion {
  static double? rate(int numerator, int denominator) =>
      denominator == 0 ? null : numerator / denominator * 100;

  static double? touchRate(MetricTotals t) => rate(t.touches, t.views);
  static double? viewToContact(MetricTotals t) => rate(t.contacts, t.views);
  static double? touchToContact(MetricTotals t) => rate(t.contacts, t.touches);
}

enum RankBy {
  views('Views'),
  touches('Touches'),
  contacts('Contacts'),
  conversion('Conversion');

  const RankBy(this.label);
  final String label;
}

abstract final class Ranking {
  /// Highest first. Listings without a conversion rate sort last.
  static List<ListingPerformance> sort(
    Iterable<ListingPerformance> rows,
    RankBy by,
  ) {
    double? score(ListingPerformance row) => switch (by) {
      RankBy.views => row.totals.views.toDouble(),
      RankBy.touches => row.totals.touches.toDouble(),
      RankBy.contacts => row.totals.contacts.toDouble(),
      RankBy.conversion => Conversion.viewToContact(row.totals),
    };
    return rows.toList()..sort((a, b) {
      final x = score(a), y = score(b);
      if (x == null && y == null) return a.listing.id.compareTo(b.listing.id);
      if (x == null) return 1;
      if (y == null) return -1;
      final order = y.compareTo(x);
      if (order != 0) return order;
      final views = b.totals.views.compareTo(a.totals.views);
      return views != 0 ? views : a.listing.id.compareTo(b.listing.id);
    });
  }
}

abstract final class LowEngagement {
  /// Why a listing with enough traffic is under-performing, or null.
  static String? reason(MetricTotals totals, LowEngagementRules rules) {
    if (totals.views < rules.minViews || totals.views == 0) return null;
    final reasons = <String>[];
    final touch = Conversion.touchRate(totals)!;
    final contact = Conversion.viewToContact(totals)!;
    if (touch < rules.minTouchRate) {
      reasons.add(
        'Touch rate ${touch.toStringAsFixed(1)}% is below '
        '${rules.minTouchRate.toStringAsFixed(0)}%',
      );
    }
    if (contact < rules.minContactRate) {
      reasons.add(
        'Contact rate ${contact.toStringAsFixed(1)}% is below '
        '${rules.minContactRate.toStringAsFixed(1)}%',
      );
    }
    return reasons.isEmpty ? null : reasons.join(' · ');
  }
}
