import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/reporting.dart';
import '../../../core/rules/report_rules.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/charts/trend_chart.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/listing_widgets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/report_providers.dart';
import 'report_filters.dart';

class CategoryReportScreen extends ConsumerStatefulWidget {
  const CategoryReportScreen({super.key});

  @override
  ConsumerState<CategoryReportScreen> createState() =>
      _CategoryReportScreenState();
}

class _CategoryReportScreenState extends ConsumerState<CategoryReportScreen> {
  var _metric = Metric.views;

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider).value;
    final filter = ref.watch(reportFilterProvider);
    final rows = ref.watch(categoryReportProvider);
    final drilled = filter.categoryId != null;

    void drill(CategoryRow row) {
      final controller = ref.read(reportFilterProvider.notifier);
      if (!drilled) {
        controller.set(
          filter.withScope(
            metal: config?.category(row.id)?.metal,
            categoryId: row.id,
            status: filter.status,
          ),
        );
        return;
      }
      controller.set(
        filter.withScope(
          metal: filter.metal,
          categoryId: filter.categoryId,
          subcategoryId: row.id.isEmpty ? null : row.id,
          status: filter.status,
        ),
      );
      context.push(Routes.ranking);
    }

    return Scaffold(
      appBar: const HubAppBar(title: 'Category performance'),
      body: config == null
          ? const SkeletonList()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PeriodFilterBar(config: config),
                ScopeFilterBar(config: config),
                const Divider(),
                Expanded(
                  child: AsyncView(
                    value: rows,
                    onRetry: () => ref.invalidate(categoryReportProvider),
                    builder: (data) => data.isEmpty
                        ? const EmptyState(
                            icon: Icons.category_outlined,
                            title: 'Nothing to compare',
                            message: 'No published listings match the filters.',
                          )
                        : ListView(
                            padding: const EdgeInsets.all(AppSpacing.page),
                            children: [
                              SegmentedPills<Metric>(
                                selected: _metric,
                                onSelected: (m) => setState(() => _metric = m),
                                items: [
                                  for (final m in Metric.values)
                                    ChoiceItem(m, m.label),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              SoftCard(
                                child: ComparisonBars(
                                  rows: [
                                    for (final r in data)
                                      (r.name, r.totals.of(_metric)),
                                  ],
                                ),
                              ),
                              SectionHeader(
                                drilled ? 'Subcategories' : 'Categories',
                              ),
                              for (final row in data)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.md,
                                  ),
                                  child: _RowCard(
                                    row: row,
                                    hint: drilled
                                        ? 'See listings'
                                        : 'See subcategories',
                                    onTap: () => drill(row),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _RowCard extends StatelessWidget {
  const _RowCard({required this.row, required this.hint, required this.onTap});

  final CategoryRow row;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    return SoftCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(row.name, style: text.titleSmall)),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
          Text(
            '${row.listings} ${row.listings == 1 ? 'listing' : 'listings'} · '
            'contact rate '
            '${Formatters.percent(Conversion.viewToContact(row.totals))}',
            style: muted,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: EngagementStrip(row.totals)),
              Text(hint, style: muted),
            ],
          ),
        ],
      ),
    );
  }
}
