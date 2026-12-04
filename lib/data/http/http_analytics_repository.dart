import '../../core/models/catalog_config.dart';
import '../../core/models/reporting.dart';
import '../../core/rules/report_rules.dart';
import '../../core/utils/clock.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';
import 'listing_mapper.dart';

class HttpAnalyticsRepository implements AnalyticsRepository {
  const HttpAnalyticsRepository(
    this.api, {
    required this.clock,
    required this.config,
  });

  final ApiClient api;
  final Clock clock;
  final Future<AppConfig> Function() config;

  Future<DateRange> _range(ReportFilter filter) async {
    final reports = (await config()).reports;
    return DateRangeResolver.resolve(
      filter.preset,
      reports.zone.today(clock),
      weekStartsOn: reports.weekStartsOn,
      custom: filter.customRange,
    );
  }

  Map<String, dynamic> _query(ReportFilter filter, DateRange range) => {
    'from': dayText(range.start),
    'to': dayText(range.end),
    'metal': filter.metal?.wire,
    'categoryId': filter.categoryId,
    'subcategoryId': filter.subcategoryId,
    'listingId': filter.listingId,
    'status': filter.status?.wire,
  };

  static Trend _trend(Object? value) {
    final data = asMap(value);
    return Trend(
      Granularity.values.asNameMap()[data['granularity']] ?? Granularity.day,
      [
        for (final p in asMaps(data['points']))
          TrendPoint(day(p['start']), parseTotals(p)),
      ],
    );
  }

  static DateTime? _since(Map<String, dynamic> data) =>
      data['trackingSince'] == null ? null : day(data['trackingSince']);

  @override
  Future<Overview> overview(ReportFilter filter) async {
    final range = await _range(filter);
    final data = asMap(
      await api.get('/merchant/reports/overview', query: _query(filter, range)),
    );
    return Overview(
      range: range,
      totals: parseTotals(data['totals']),
      previous: parseTotals(asMap(data['previous'])['totals']),
      trend: _trend(data['trend']),
      asOf: date(data['asOf']),
      trackingSince: _since(data),
    );
  }

  @override
  Future<List<CategoryRow>> categoryBreakdown(
    ReportFilter filter, {
    required bool bySubcategory,
  }) async {
    final range = await _range(filter);
    final data = await api.get(
      '/merchant/reports/categories',
      query: {
        ..._query(filter, range),
        'by': bySubcategory ? 'subcategory' : 'category',
      },
    );
    return [
      for (final row in asMaps(data))
        CategoryRow(
          id: str(row['id']),
          name: str(row['name']),
          listings: intOf(row['listings']),
          totals: parseTotals(row['totals']),
        ),
    ];
  }

  /// Enough for every ranking view; the server orders them by views.
  static const _maxPages = 5;

  @override
  Future<List<ListingPerformance>> listingPerformance(
    ReportFilter filter,
  ) async {
    final range = await _range(filter);
    final result = <ListingPerformance>[];
    for (var page = 1; page <= _maxPages; page++) {
      final data = asMap(
        await api.get(
          '/merchant/reports/listings',
          query: {..._query(filter, range), 'page': page, 'limit': 100},
        ),
      );
      for (final row in asMaps(data['items'])) {
        if (row['listing'] == null) continue;
        result.add(
          ListingPerformance(
            parseListing(asMap(row['listing']), api.mediaUrl),
            parseTotals(row['totals']),
          ),
        );
      }
      if (asMap(data['pagination'])['hasMore'] != true) break;
    }
    return result;
  }

  @override
  Future<ListingAnalytics> listingAnalytics(
    String listingId,
    ReportFilter filter,
  ) async {
    final range = await _range(filter);
    final (listing, report) = await (
      api.get('/merchant/listings/$listingId'),
      api.get(
        '/merchant/listings/$listingId/analytics',
        query: {'from': dayText(range.start), 'to': dayText(range.end)},
      ),
    ).wait;
    final data = asMap(report);
    Map<String, int> split(Object? value) => {
      for (final e in asMap(value).entries) e.key: intOf(e.value),
    };
    return ListingAnalytics(
      listing: parseListing(asMap(listing), api.mediaUrl),
      range: range,
      totals: parseTotals(data['totals']),
      trend: _trend(data['trend']),
      touchBreakdown: split(data['touchBreakdown']),
      contactBreakdown: split(data['contactBreakdown']),
      asOf: date(data['asOf']),
      trackingSince: _since(data),
    );
  }
}
