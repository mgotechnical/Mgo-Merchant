import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/reporting.dart';
import '../../../data/providers/repository_providers.dart';

/// Shared by every report screen so drill-downs keep the same period.
class ReportFilterController extends Notifier<ReportFilter> {
  @override
  ReportFilter build() => const ReportFilter();

  void set(ReportFilter filter) => state = filter;
}

final reportFilterProvider =
    NotifierProvider<ReportFilterController, ReportFilter>(
      ReportFilterController.new,
    );

final reportOverviewProvider = FutureProvider.autoDispose<Overview>((ref) {
  ref.watch(dataRevisionProvider);
  return ref
      .watch(analyticsRepositoryProvider)
      .overview(ref.watch(reportFilterProvider));
});

final categoryReportProvider = FutureProvider.autoDispose<List<CategoryRow>>((
  ref,
) {
  ref.watch(dataRevisionProvider);
  final filter = ref.watch(reportFilterProvider);
  return ref
      .watch(analyticsRepositoryProvider)
      .categoryBreakdown(filter, bySubcategory: filter.categoryId != null);
});

final listingPerformanceProvider =
    FutureProvider.autoDispose<List<ListingPerformance>>((ref) {
      ref.watch(dataRevisionProvider);
      return ref
          .watch(analyticsRepositoryProvider)
          .listingPerformance(ref.watch(reportFilterProvider));
    });
