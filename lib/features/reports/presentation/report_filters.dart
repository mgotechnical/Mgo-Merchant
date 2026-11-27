import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/reporting.dart';
import '../../../core/rules/report_rules.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/sheets.dart';
import '../providers/report_providers.dart';

String rangeLabel(DateRange range) => range.days == 1
    ? Formatters.day(range.start)
    : '${Formatters.day(range.start)} – ${Formatters.day(range.end)}';

/// Date presets plus the visible, resolved date range.
class PeriodFilterBar extends ConsumerWidget {
  const PeriodFilterBar({super.key, required this.config, this.onDark = false});

  final AppConfig config;
  final bool onDark;

  Future<void> _custom(BuildContext context, WidgetRef ref) async {
    final reports = config.reports;
    final today = reports.zone.today(ref.read(clockProvider));
    final filter = ref.read(reportFilterProvider);
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final current = filter.customRange;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 3),
      lastDate: local(today),
      currentDate: local(today),
      initialDateRange: current == null
          ? null
          : DateTimeRange(start: local(current.start), end: local(current.end)),
      helpText: 'Report dates (${reports.zoneLabel})',
    );
    if (picked == null || !context.mounted) return;
    final range = DateRange(dateOnlyOf(picked.start), dateOnlyOf(picked.end));
    final problem = DateRangeResolver.validateCustom(
      range,
      today,
      maxDays: reports.maxCustomDays,
    );
    if (problem != null) {
      showMessage(context, problem);
      return;
    }
    ref
        .read(reportFilterProvider.notifier)
        .set(
          ref.read(reportFilterProvider).withPeriod(DatePreset.custom, range),
        );
  }

  static DateTime dateOnlyOf(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(reportFilterProvider);
    final reports = config.reports;
    final range = DateRangeResolver.resolve(
      filter.preset,
      reports.zone.today(ref.watch(clockProvider)),
      weekStartsOn: reports.weekStartsOn,
      custom: filter.customRange,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChipSelector<DatePreset>(
          scroll: true,
          onDark: onDark,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          selected: filter.preset,
          items: [for (final p in DatePreset.values) ChoiceItem(p, p.label)],
          onSelected: (preset) {
            if (preset == DatePreset.custom) {
              _custom(context, ref);
            } else {
              ref
                  .read(reportFilterProvider.notifier)
                  .set(filter.withPeriod(preset));
            }
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Text(
            '${rangeLabel(range)} (${reports.zoneLabel})',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: onDark ? AppColors.onDarkMuted : AppColors.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

/// Narrows reports to a metal, category, subcategory, listing or status.
class ScopeFilterBar extends ConsumerWidget {
  const ScopeFilterBar({super.key, required this.config});

  final AppConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(reportFilterProvider);
    final controller = ref.read(reportFilterProvider.notifier);
    final category = config.category(filter.categoryId);

    Widget pill<T>(
      String name,
      String? current,
      List<ChoiceItem<T?>> Function() options,
      T? selected,
      void Function(T? value) apply,
    ) => DropdownPill(
      label: current ?? name,
      semanticsLabel: '$name filter: ${current ?? 'all'}',
      onTap: () async {
        final picked = await pickOption<T?>(
          context,
          title: name,
          selected: selected,
          options: [ChoiceItem<T?>(null, 'All'), ...options()],
        );
        if (picked != null) apply(picked.value);
      },
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Row(
        children: [
          pill<MetalType>(
            'Metal',
            filter.metal?.label,
            () => [for (final m in MetalType.values) ChoiceItem(m, m.label)],
            filter.metal,
            (metal) => controller.set(
              filter.withScope(metal: metal, status: filter.status),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          pill<String>(
            'Category',
            category == null
                ? null
                : '${category.metal.label} ${category.name}',
            () => [
              for (final c in config.categoriesFor(filter.metal))
                ChoiceItem(c.id, '${c.metal.label} · ${c.name}'),
            ],
            filter.categoryId,
            (id) => controller.set(
              filter.withScope(
                metal: config.category(id)?.metal ?? filter.metal,
                categoryId: id,
                status: filter.status,
              ),
            ),
          ),
          if (category != null) ...[
            const SizedBox(width: AppSpacing.sm),
            pill<String>(
              'Subcategory',
              config.subcategoryName(category.id, filter.subcategoryId),
              () => [
                for (final s in category.subcategories)
                  ChoiceItem(s.id, s.name),
              ],
              filter.subcategoryId,
              (id) => controller.set(
                filter.withScope(
                  metal: filter.metal,
                  categoryId: filter.categoryId,
                  subcategoryId: id,
                  status: filter.status,
                ),
              ),
            ),
          ],
          const SizedBox(width: AppSpacing.sm),
          _ListingPill(filter: filter),
          const SizedBox(width: AppSpacing.sm),
          pill<ListingStatus>(
            'Status',
            filter.status?.label,
            () => [
              for (final s in ListingStatus.values)
                if (s.canHaveEngagement) ChoiceItem(s, s.label),
            ],
            filter.status,
            (status) => controller.set(
              filter.withScope(
                metal: filter.metal,
                categoryId: filter.categoryId,
                subcategoryId: filter.subcategoryId,
                listingId: filter.listingId,
                status: status,
              ),
            ),
          ),
          if (filter.hasScope)
            TextButton(
              onPressed: () => controller.set(filter.withScope()),
              child: const Text('Reset'),
            ),
        ],
      ),
    );
  }
}

class _ListingPill extends ConsumerWidget {
  const _ListingPill({required this.filter});

  final ReportFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DropdownPill(
    label: filter.listingId == null ? 'Listing' : 'One listing',
    semanticsLabel:
        'Listing filter: ${filter.listingId == null ? 'all' : 'one listing'}',
    onTap: () async {
      final repository = ref.read(listingRepositoryProvider);
      final published = <ChoiceItem<String?>>[const ChoiceItem(null, 'All')];
      try {
        var page = 1;
        while (true) {
          final result = await repository.fetchPage(
            const ListingQuery(sort: ListingSort.performance),
            page++,
          );
          published.addAll([
            for (final row in result.items)
              if (row.listing.status.canHaveEngagement)
                ChoiceItem(row.listing.id, row.listing.productName),
          ]);
          if (!result.hasMore) break;
        }
      } catch (_) {
        if (context.mounted) {
          showMessage(context, 'Listings could not be loaded.');
        }
        return;
      }
      if (!context.mounted) return;
      final picked = await pickOption<String?>(
        context,
        title: 'Listing',
        selected: filter.listingId,
        options: published,
      );
      if (picked == null) return;
      ref
          .read(reportFilterProvider.notifier)
          .set(
            filter.withScope(
              metal: filter.metal,
              categoryId: filter.categoryId,
              subcategoryId: filter.subcategoryId,
              listingId: picked.value,
              status: filter.status,
            ),
          );
    },
  );
}
