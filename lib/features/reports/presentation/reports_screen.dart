import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/reporting.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/charts/trend_chart.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/states.dart';
import '../providers/report_providers.dart';
import 'report_filters.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider).value;
    final overview = ref.watch(reportOverviewProvider);
    return Scaffold(
      body: config == null
          ? const SkeletonList()
          : HeroLayout(
              title: 'Reports',
              // The period stays in view while results scroll.
              header: [PeriodFilterBar(config: config, onDark: true)],
              body: RefreshIndicator(
                onRefresh: () => ref
                    .refresh(reportOverviewProvider.future)
                    .then<void>((_) {}, onError: (_) {}),
                child: ListView(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.md,
                    bottom: AppSpacing.xl,
                  ),
                  children: [
                    ScopeFilterBar(config: config),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.page),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AsyncView(
                            value: overview,
                            onRetry: () =>
                                ref.invalidate(reportOverviewProvider),
                            loading: const Column(
                              children: [
                                ShimmerBox(height: 150, radius: 20),
                                SizedBox(height: 12),
                                ShimmerBox(height: 260, radius: 20),
                              ],
                            ),
                            builder: (data) =>
                                _Overview(data: data, config: config),
                          ),
                          const SectionHeader('Go deeper'),
                          _Link(
                            icon: Icons.category_outlined,
                            color: AppColors.tileViews,
                            title: 'Category performance',
                            subtitle: 'Compare categories and subcategories',
                            onTap: () => context.push(Routes.categoryReport),
                          ),
                          _Link(
                            icon: Icons.leaderboard_outlined,
                            color: AppColors.chartTouches,
                            title: 'Listing ranking',
                            subtitle:
                                'By views, touches, contacts or conversion',
                            onTap: () => context.push(Routes.ranking),
                          ),
                          _Link(
                            icon: Icons.trending_down_rounded,
                            color: const Color(0xFF96443A),
                            title: 'Low engagement',
                            subtitle: 'Listings that are seen but not acted on',
                            onTap: () => context.push(Routes.lowEngagement),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const OutlinedButton(
                            onPressed: null,
                            child: Text('Export (after backend connection)'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.data, required this.config});

  final Overview data;
  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    final freshness = Column(
      children: [
        FreshnessLabel(data.asOf, zoneLabel: config.reports.zoneLabel),
        TrackingNote(since: data.trackingSince, range: data.range),
      ],
    );
    if (data.totals.isEmpty) {
      return SoftCard(
        child: Column(
          children: [
            const EmptyState(
              compact: true,
              icon: Icons.query_stats_rounded,
              title: 'No activity for these filters',
              message: 'Try a longer period or reset the filters.',
            ),
            freshness,
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MetricTiles(data.totals, previous: data.previous),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Previous period: '
          '${[for (final m in Metric.values) '${Formatters.count(data.previous.of(m))} ${m.label.toLowerCase()}'].join(', ')}',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
        const SizedBox(height: AppSpacing.md),
        SoftCard(child: TrendSection(trend: data.trend)),
        const SizedBox(height: AppSpacing.md),
        RatesCard(data.totals, definitions: config.metrics),
        const SizedBox(height: AppSpacing.sm),
        freshness,
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: SoftCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        leading: IconBadge(icon, color: color),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    ),
  );
}
