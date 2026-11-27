import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/crm.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/reporting.dart';
import '../../../core/rules/report_rules.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';

// Each dashboard section loads on its own, so one failure never blanks the
// whole screen.

class DashboardPeriod extends Notifier<DatePreset> {
  @override
  DatePreset build() => DatePreset.thisMonth;

  void select(DatePreset preset) => state = preset;
}

final dashboardPeriodProvider = NotifierProvider<DashboardPeriod, DatePreset>(
  DashboardPeriod.new,
);

ReportFilter _filter(Ref ref) =>
    ReportFilter(preset: ref.watch(dashboardPeriodProvider));

final dashboardOverviewProvider = FutureProvider<Overview>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(analyticsRepositoryProvider).overview(_filter(ref));
});

final dashboardCategoriesProvider = FutureProvider<List<CategoryRow>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref
      .watch(analyticsRepositoryProvider)
      .categoryBreakdown(_filter(ref), bySubcategory: false);
});

final dashboardTopListingsProvider = FutureProvider<List<ListingPerformance>>((
  ref,
) async {
  ref.watch(dataRevisionProvider);
  final rows = await ref
      .watch(analyticsRepositoryProvider)
      .listingPerformance(_filter(ref));
  return Ranking.sort(
    rows.where((r) => !r.totals.isEmpty),
    RankBy.views,
  ).take(3).toList();
});

final listingCountsProvider = FutureProvider<Map<ListingStatus, int>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(listingRepositoryProvider).statusCounts();
});

final followUpsProvider = FutureProvider<List<FollowUp>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(customerRepositoryProvider).followUps();
});

final recentEnquiriesProvider = FutureProvider<List<Enquiry>>((ref) async {
  ref.watch(dataRevisionProvider);
  final page = await ref
      .watch(enquiryRepositoryProvider)
      .fetchPage(const EnquiryQuery(), 1);
  return page.items.take(3).toList();
});

final unreadCountProvider = FutureProvider<int>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(notificationRepositoryProvider).unreadCount();
});

void refreshDashboard(WidgetRef ref) {
  ref
    ..invalidate(dashboardOverviewProvider)
    ..invalidate(dashboardCategoriesProvider)
    ..invalidate(dashboardTopListingsProvider)
    ..invalidate(listingCountsProvider)
    ..invalidate(followUpsProvider)
    ..invalidate(recentEnquiriesProvider)
    ..invalidate(unreadCountProvider)
    ..invalidate(profileProvider)
    ..invalidate(subscriptionProvider);
}
