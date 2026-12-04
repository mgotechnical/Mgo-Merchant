import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/reporting.dart';
import '../../core/models/tone.dart';
import '../../core/rules/report_rules.dart';
import '../../core/utils/formatters.dart';
import 'cards.dart';
import 'effects.dart';
import 'listing_widgets.dart';
import 'sheets.dart';

/// Views, Touches and Contacts, with the change on the previous period when
/// known.
class MetricTiles extends StatelessWidget {
  const MetricTiles(this.totals, {super.key, this.previous, this.onTap});

  final MetricTotals totals;
  final MetricTotals? previous;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, metric) in Metric.values.indexed) ...[
          if (index > 0) const SizedBox(width: 10),
          Expanded(
            child: _Tile(
              metric: metric,
              value: totals.of(metric),
              before: previous?.of(metric),
              onTap: onTap,
            ),
          ),
        ],
      ],
    ),
  );
}

Color metricColor(Metric metric) => switch (metric) {
  Metric.views => AppColors.tileViews,
  Metric.touches => AppColors.chartTouches,
  Metric.contacts => AppColors.tileContacts,
};

class _Tile extends StatelessWidget {
  const _Tile({
    required this.metric,
    required this.value,
    this.before,
    this.onTap,
  });

  final Metric metric;
  final int value;
  final int? before;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final change = Conversion.rate(value - (before ?? 0), before ?? 0);
    final up = (change ?? 0) >= 0;
    final changeText = change == null
        ? null
        : '${up ? '▲' : '▼'} ${change.abs().toStringAsFixed(1)}%';
    return Semantics(
      container: true,
      label:
          '${metric.label}: $value'
          '${change == null ? '' : ', ${up ? 'up' : 'down'} ${change.abs().toStringAsFixed(1)} percent'}',
      button: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(metricIcon(metric), color: metricColor(metric), size: 36),
            const SizedBox(height: AppSpacing.md),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: CountUp(
                value,
                style: text.headlineSmall?.copyWith(fontSize: 23),
              ),
            ),
            Text(
              metric.label,
              style: text.labelMedium?.copyWith(color: AppColors.inkMuted),
            ),
            if (changeText != null) ...[
              const SizedBox(height: AppSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  changeText,
                  style: text.labelSmall?.copyWith(
                    color: up
                        ? Tone.success.foreground
                        : Tone.danger.foreground,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Conversion rates, showing a dash when there is nothing to divide by.
class RatesCard extends StatelessWidget {
  const RatesCard(this.totals, {super.key, this.definitions = const []});

  final MetricTotals totals;
  final List<MetricDefinition> definitions;

  @override
  Widget build(BuildContext context) {
    final rates = [
      ('Touch rate', Conversion.touchRate(totals)),
      ('View to contact', Conversion.viewToContact(totals)),
      ('Touch to contact', Conversion.touchToContact(totals)),
    ];
    final text = Theme.of(context).textTheme;
    return SoftCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('Conversion', style: text.titleSmall)),
              if (definitions.isNotEmpty)
                IconButton(
                  tooltip: 'What these numbers mean',
                  onPressed: () => showMetricDefinitions(context, definitions),
                  icon: const Icon(Icons.info_outline_rounded, size: 20),
                ),
            ],
          ),
          for (final (label, rate) in rates)
            Semantics(
              label:
                  '$label: ${rate == null ? 'not available' : Formatters.percent(rate)}',
              excludeSemantics: true,
              child: KeyValueRow(label, Formatters.percent(rate)),
            ),
        ],
      ),
    );
  }
}

void showMetricDefinitions(
  BuildContext context,
  List<MetricDefinition> definitions,
) {
  showHubSheet<void>(
    context,
    title: 'What these numbers mean',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final d in definitions) ...[
          Text(d.name, style: Theme.of(context).textTheme.titleSmall),
          Text(d.description),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          'Counts are totals, not unique customers. These definitions are '
          'proposed and await MGO approval.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
      ],
    ),
  );
}

/// "Updated 2:15 pm IST" so delayed analytics are visible.
class FreshnessLabel extends StatelessWidget {
  const FreshnessLabel(this.asOf, {super.key, this.zoneLabel = 'IST'});

  final DateTime asOf;
  final String zoneLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.update_rounded, size: 14, color: AppColors.inkMuted),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          'Updated ${Formatters.time(asOf)} $zoneLabel',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
      ),
    ],
  );
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.radius = 22});

  final String name;
  final double radius;

  static const _shades = [
    [Color(0xFF1E6B52), Color(0xFF0A3226)],
    [Color(0xFF7A5A12), Color(0xFF3F2E06)],
    [Color(0xFF6A3D7C), Color(0xFF341B40)],
    [Color(0xFF2C619F), Color(0xFF132F52)],
    [Color(0xFF96443A), Color(0xFF4A1D17)],
  ];

  @override
  Widget build(BuildContext context) {
    // The same name always gets the same colour.
    final shade =
        _shades[name.codeUnits.fold(0, (a, b) => a + b) % _shades.length];
    return ExcludeSemantics(
      child: Container(
        width: radius * 2,
        height: radius * 2,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: shade,
          ),
          border: Border.all(color: AppColors.goldLight, width: 1.5),
        ),
        child: Text(
          Formatters.initials(name),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: AppColors.onDark,
            fontWeight: FontWeight.w700,
            fontSize: radius * 0.68,
          ),
        ),
      ),
    );
  }
}

/// Says when counting began, if that is after the period starts, so empty
/// early days are not read as no interest.
class TrackingNote extends StatelessWidget {
  const TrackingNote({super.key, required this.since, required this.range});

  final DateTime? since;
  final DateRange range;

  @override
  Widget build(BuildContext context) {
    final from = since;
    if (from == null || !from.isAfter(range.start)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        'Counting began on ${Formatters.day(from)}. Earlier days show no '
        'activity.',
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
      ),
    );
  }
}
