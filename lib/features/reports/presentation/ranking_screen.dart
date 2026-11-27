import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/reporting.dart';
import '../../../core/models/tone.dart';
import '../../../core/rules/report_rules.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/listing_widgets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/report_providers.dart';
import 'report_filters.dart';

class RankingScreen extends ConsumerStatefulWidget {
  const RankingScreen({super.key, this.lowEngagement = false});

  final bool lowEngagement;

  @override
  ConsumerState<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends ConsumerState<RankingScreen> {
  late var _low = widget.lowEngagement;
  var _rankBy = RankBy.views;

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider).value;
    final rows = ref.watch(listingPerformanceProvider);
    return Scaffold(
      appBar: const HubAppBar(title: 'Listings'),
      body: config == null
          ? const SkeletonList()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  child: SegmentedPills<bool>(
                    selected: _low,
                    onSelected: (low) => setState(() => _low = low),
                    items: const [
                      ChoiceItem(false, 'Ranking'),
                      ChoiceItem(true, 'Low engagement'),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                PeriodFilterBar(config: config),
                ScopeFilterBar(config: config),
                const Divider(),
                Expanded(
                  child: AsyncView(
                    value: rows,
                    onRetry: () => ref.invalidate(listingPerformanceProvider),
                    builder: (data) =>
                        _low ? _lowList(data, config) : _ranking(data, config),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _card(
    ListingPerformance row,
    AppConfig config,
    Widget footer, {
    int? rank,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: ListingCard(
      listing: row.listing,
      subtitle:
          '${rank == null ? '' : '#$rank · '}'
          '${config.categoryName(row.listing.content.categoryId)}',
      totals: row.totals,
      onTap: () => context.push(Routes.listingAnalytics(row.listing.id)),
      footer: footer,
    ),
  );

  Widget _ranking(List<ListingPerformance> data, AppConfig config) {
    if (data.isEmpty) {
      return const EmptyState(
        icon: Icons.leaderboard_outlined,
        title: 'No listings to rank',
        message: 'No published listings match the filters.',
      );
    }
    final sorted = Ranking.sort(data, _rankBy);
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.page),
      itemCount: sorted.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ChipSelector<RankBy>(
              scroll: true,
              selected: _rankBy,
              onSelected: (by) => setState(() => _rankBy = by),
              items: [for (final r in RankBy.values) ChoiceItem(r, r.label)],
            ),
          );
        }
        final row = sorted[index - 1];
        final value = switch (_rankBy) {
          RankBy.views => Formatters.count(row.totals.views),
          RankBy.touches => Formatters.count(row.totals.touches),
          RankBy.contacts => Formatters.count(row.totals.contacts),
          RankBy.conversion => Formatters.percent(
            Conversion.viewToContact(row.totals),
          ),
        };
        return _card(
          row,
          config,
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: KeyValueRow(
              _rankBy == RankBy.conversion ? 'View to contact' : _rankBy.label,
              value,
              emphasize: true,
            ),
          ),
          rank: index,
        );
      },
    );
  }

  Widget _lowList(List<ListingPerformance> data, AppConfig config) {
    final rules = config.reports.lowEngagement;
    final flagged = [
      for (final row in data)
        if (LowEngagement.reason(row.totals, rules) case final reason?)
          (row, reason),
    ]..sort((a, b) => b.$1.totals.views.compareTo(a.$1.totals.views));
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        Text(
          'Listings with at least ${rules.minViews} views whose touch rate is '
          'under ${rules.minTouchRate.toStringAsFixed(0)}% or contact rate '
          'under ${rules.minContactRate.toStringAsFixed(1)}%.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
        const SizedBox(height: AppSpacing.md),
        if (flagged.isEmpty)
          const EmptyState(
            icon: Icons.thumb_up_alt_outlined,
            title: 'Nothing stands out',
            message:
                'No listing with enough views is below the thresholds. Short '
                'periods may not have enough traffic.',
          ),
        for (final (row, reason) in flagged)
          _card(
            row,
            config,
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: NoticeCard(
                tone: Tone.pending,
                title: reason,
                message: 'Check the photos, price and description.',
              ),
            ),
          ),
      ],
    );
  }
}
