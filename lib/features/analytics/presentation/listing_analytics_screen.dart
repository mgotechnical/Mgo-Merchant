import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/crm.dart';
import '../../../core/models/reporting.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../shared/charts/trend_chart.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../customers/presentation/crm_widgets.dart';
import '../../reports/presentation/report_filters.dart';

final _analyticsProvider = FutureProvider.autoDispose
    .family<ListingAnalytics, (String, DatePreset)>((ref, key) {
      ref.watch(dataRevisionProvider);
      return ref
          .watch(analyticsRepositoryProvider)
          .listingAnalytics(key.$1, ReportFilter(preset: key.$2));
    });

final _listingEnquiriesProvider = FutureProvider.autoDispose
    .family<List<Enquiry>, String>((ref, listingId) async {
      ref.watch(dataRevisionProvider);
      final page = await ref
          .watch(enquiryRepositoryProvider)
          .fetchPage(EnquiryQuery(listingId: listingId), 1);
      return page.items;
    });

enum _Tab { overview, interactions, enquiries }

/// Green chart header with a draggable sheet of detail.
class ListingAnalyticsScreen extends ConsumerStatefulWidget {
  const ListingAnalyticsScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ListingAnalyticsScreen> createState() =>
      _ListingAnalyticsScreenState();
}

class _ListingAnalyticsScreenState
    extends ConsumerState<ListingAnalyticsScreen> {
  static const _presets = [
    DatePreset.today,
    DatePreset.yesterday,
    DatePreset.thisWeek,
    DatePreset.lastWeek,
    DatePreset.thisMonth,
    DatePreset.lastMonth,
    DatePreset.thisYear,
    DatePreset.lastYear,
  ];

  var _preset = DatePreset.thisMonth;
  var _tab = _Tab.overview;

  @override
  Widget build(BuildContext context) {
    final key = (widget.id, _preset);
    final value = ref.watch(_analyticsProvider(key));
    final config = ref.watch(appConfigProvider).value;
    final data = value.hasError ? null : value.value;

    if (data == null || config == null) {
      return Scaffold(
        appBar: const HubAppBar(title: 'Analytics'),
        body: AsyncView(
          value: value,
          onRetry: () => ref.invalidate(_analyticsProvider(key)),
          builder: (_) => const SkeletonList(),
        ),
      );
    }
    if (!data.listing.status.canHaveEngagement) {
      return const Scaffold(
        appBar: HubAppBar(title: 'Analytics'),
        body: EmptyState(
          icon: Icons.insights_rounded,
          title: 'Not published yet',
          message:
              'Views, touches and contacts appear after MGO approves the '
              'listing.',
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final topInset = MediaQuery.paddingOf(context).top;
            // Leave room for the title block and chart above the sheet.
            final chartHeight = (constraints.maxHeight * 0.2).clamp(
              110.0,
              200.0,
            );
            final headerHeight = topInset + 215 + chartHeight;
            final resting = (1 - headerHeight / constraints.maxHeight).clamp(
              0.28,
              0.6,
            );
            final full = (1 - (topInset + 64) / constraints.maxHeight).clamp(
              resting,
              1.0,
            );
            return Stack(
              children: [
                Positioned.fill(
                  child: HeroPanel(
                    child: SafeArea(
                      bottom: false,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SingleChildScrollView(
                          physics: const NeverScrollableScrollPhysics(),
                          child: _header(data, config, chartHeight),
                        ),
                      ),
                    ),
                  ),
                ),
                DraggableScrollableSheet(
                  initialChildSize: resting,
                  minChildSize: resting,
                  maxChildSize: full,
                  snap: true,
                  builder: (context, scroll) => Material(
                    color: AppColors.background,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.sheet),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListView(
                      controller: scroll,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.page,
                        AppSpacing.md,
                        AppSpacing.page,
                        AppSpacing.xxl,
                      ),
                      children: [
                        Center(
                          child: Container(
                            width: 48,
                            height: 5,
                            decoration: BoxDecoration(
                              color: AppColors.hairline,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SegmentedPills<_Tab>(
                          selected: _tab,
                          onSelected: (tab) => setState(() => _tab = tab),
                          items: const [
                            ChoiceItem(_Tab.overview, 'Overview'),
                            ChoiceItem(_Tab.interactions, 'Actions'),
                            ChoiceItem(_Tab.enquiries, 'Enquiries'),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ...switch (_tab) {
                          _Tab.overview => _overview(data, config),
                          _Tab.interactions => _interactions(data),
                          _Tab.enquiries => [_enquiries(config)],
                        },
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(ListingAnalytics data, AppConfig config, double chartHeight) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.onDarkMuted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleBackButton(onDark: true),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'Analytics',
                      style: text.titleMedium?.copyWith(
                        color: AppColors.onDark,
                      ),
                    ),
                    const SampleDataBadge(onDark: true),
                  ],
                ),
              ),
              CircleIconButton(
                onDark: true,
                icon: Icons.info_outline_rounded,
                tooltip: 'What these numbers mean',
                onPressed: () => showMetricDefinitions(context, config.metrics),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            data.listing.productName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall?.copyWith(color: AppColors.onDark),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${Formatters.count(data.totals.views)} views',
                      style: text.headlineSmall?.copyWith(
                        fontSize: 30,
                        color: Colors.white,
                      ),
                    ),
                    Text(rangeLabel(data.range), style: muted),
                  ],
                ),
              ),
              DropdownPill(
                onDark: true,
                label: _preset.label,
                semanticsLabel: 'Period: ${_preset.label}',
                onTap: () async {
                  final picked = await pickOption(
                    context,
                    title: 'Period',
                    selected: _preset,
                    options: [for (final p in _presets) ChoiceItem(p, p.label)],
                  );
                  if (picked != null && mounted) {
                    setState(() => _preset = picked.value);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TrendLines(
            trend: data.trend,
            metrics: const [Metric.views],
            onDark: true,
            height: chartHeight,
          ),
        ],
      ),
    );
  }

  List<Widget> _overview(ListingAnalytics data, AppConfig config) => [
    MetricTiles(data.totals),
    const SizedBox(height: AppSpacing.md),
    RatesCard(data.totals, definitions: config.metrics),
    const SizedBox(height: AppSpacing.md),
    SoftCard(child: TrendSection(trend: data.trend)),
    const SizedBox(height: AppSpacing.md),
    FreshnessLabel(data.asOf, zoneLabel: config.reports.zoneLabel),
    TrackingNote(since: data.trackingSince, range: data.range),
    TextButton(
      onPressed: () => context.push(Routes.listing(widget.id)),
      child: const Text('Open listing'),
    ),
  ];

  List<Widget> _interactions(ListingAnalytics data) {
    Widget card(String title, Map<String, int> values) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            ComparisonBars(
              rows: [for (final e in values.entries) (e.key, e.value)],
            ),
          ],
        ),
      ),
    );
    return [
      card('Touches', data.touchBreakdown),
      card('Contacts', data.contactBreakdown),
    ];
  }

  Widget _enquiries(AppConfig config) {
    final now = ref.watch(clockProvider).nowUtc();
    return AsyncView(
      value: ref.watch(_listingEnquiriesProvider(widget.id)),
      compact: true,
      onRetry: () => ref.invalidate(_listingEnquiriesProvider(widget.id)),
      builder: (rows) => rows.isEmpty
          ? const EmptyState(
              compact: true,
              icon: Icons.mark_chat_unread_outlined,
              title: 'No enquiries for this listing',
            )
          : Column(
              children: [
                for (final enquiry in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: EnquiryCard(
                      enquiry: enquiry,
                      status: config.enquiryStatus(enquiry.status),
                      now: now,
                      onTap: () => context.push(Routes.enquiry(enquiry.id)),
                    ),
                  ),
              ],
            ),
    );
  }
}
