import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/models/reporting.dart';
import '../../core/utils/formatters.dart';

String bucketLabel(DateTime start, Granularity granularity) =>
    switch (granularity) {
      Granularity.day => Formatters.dayShort(start),
      Granularity.week => 'Week of ${Formatters.dayShort(start)}',
      Granularity.month => '${Formatters.month(start)} ${start.year}',
    };

/// Spoken summary of a series for screen readers.
String trendSummary(Trend trend, Metric metric) {
  if (trend.points.isEmpty) return '${metric.label} chart with no data.';
  final total = trend.points.fold(0, (sum, p) => sum + p.totals.of(metric));
  final peak = trend.points.reduce(
    (a, b) => b.totals.of(metric) > a.totals.of(metric) ? b : a,
  );
  return '${trend.granularity.label} ${metric.label} from '
      '${Formatters.day(trend.points.first.start)} to '
      '${Formatters.day(trend.points.last.start)}. Total $total. '
      'Highest ${peak.totals.of(metric)}, '
      '${bucketLabel(peak.start, trend.granularity)}.';
}

/// Each series differs by colour, dash pattern and marker shape.
class _SeriesStyle {
  const _SeriesStyle(this.color, this.dash, this.marker);
  final Color color;
  final List<int>? dash;
  final IconData marker;
}

_SeriesStyle _style(Metric metric, bool onDark) => switch (metric) {
  Metric.views => _SeriesStyle(
    onDark ? AppColors.goldLight : AppColors.chartViews,
    null,
    Icons.circle,
  ),
  Metric.touches => _SeriesStyle(
    onDark ? Colors.white : AppColors.chartTouches,
    const [8, 4],
    Icons.square,
  ),
  Metric.contacts => _SeriesStyle(
    onDark ? const Color(0xFF9CC7FF) : AppColors.chartContacts,
    const [2, 4],
    Icons.change_history,
  ),
};

/// Smooth area chart of one or more metrics over time.
class TrendLines extends StatelessWidget {
  const TrendLines({
    super.key,
    required this.trend,
    required this.metrics,
    this.onDark = false,
    this.height = 180,
    this.animate = true,
  });

  final Trend trend;
  final List<Metric> metrics;
  final bool onDark;
  final double height;

  /// Draws a new line in place. The home header turns this off so a refresh
  /// does not replay the curve and shift the card.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final axis = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: onDark ? AppColors.onDarkMuted : AppColors.inkMuted,
    );
    final points = trend.points;
    var highest = 0;
    for (final p in points) {
      for (final m in metrics) {
        highest = math.max(highest, p.totals.of(m));
      }
    }
    if (points.isEmpty || highest == 0) {
      return SizedBox(
        height: height,
        child: Center(child: Text('No activity in this period', style: axis)),
      );
    }
    final step = _niceStep(highest / 4);
    final top = (highest / step).ceil() * step;
    final labelEvery = math.max(1, (points.length / 5).ceil());

    return Semantics(
      label: metrics.map((m) => trendSummary(trend, m)).join(' '),
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: LineChart(
            duration: !animate || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 250),
            LineChartData(
              minY: 0,
              maxY: top.toDouble(),
              minX: points.length == 1 ? -1 : 0,
              maxX: points.length == 1 ? 1 : points.length - 1,
              clipData: const FlClipData.horizontal(),
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step.toDouble(),
                getDrawingHorizontalLine: (_) => FlLine(
                  color: onDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : AppColors.hairline,
                  strokeWidth: 1,
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    interval: step.toDouble(),
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        Formatters.compact(value.round()),
                        style: axis,
                        textScaler: TextScaler.noScaling,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final index = value.round();
                      if (index != value ||
                          index < 0 ||
                          index >= points.length ||
                          index % labelEvery != 0) {
                        return const SizedBox.shrink();
                      }
                      final start = points[index].start;
                      return SideTitleWidget(
                        meta: meta,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                        child: Text(
                          trend.granularity == Granularity.month
                              ? Formatters.month(start)
                              : points.length > 8
                              ? Formatters.dayShort(start)
                              : '${start.day}',
                          style: axis,
                          textScaler: TextScaler.noScaling,
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) =>
                      onDark ? Colors.white : AppColors.royal,
                  getTooltipItems: (spots) => [
                    for (final (i, spot) in spots.indexed)
                      LineTooltipItem(
                        '${i == 0 ? '${bucketLabel(points[spot.x.round()].start, trend.granularity)}\n' : ''}'
                        '${metrics[spot.barIndex].label}: ${spot.y.round()}',
                        TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: onDark ? AppColors.royal : Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                for (final metric in metrics)
                  LineChartBarData(
                    spots: [
                      for (final (i, p) in points.indexed)
                        FlSpot(i.toDouble(), p.totals.of(metric).toDouble()),
                    ],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    barWidth: 2.5,
                    color: _style(metric, onDark).color,
                    dashArray: _style(metric, onDark).dash,
                    dotData: FlDotData(show: points.length == 1),
                    belowBarData: BarAreaData(
                      show: metrics.length == 1,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          _style(metric, onDark).color.withValues(alpha: 0.35),
                          _style(metric, onDark).color.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 1, 2, 5, 10, 20, 50 …
  static int _niceStep(double raw) {
    if (raw <= 1) return 1;
    final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor()).toInt();
    for (final factor in [1, 2, 5, 10]) {
      if (factor * magnitude >= raw) return factor * magnitude;
    }
    return 10 * magnitude;
  }
}

class ChartDataTable extends StatelessWidget {
  const ChartDataTable({super.key, required this.trend});

  final Trend trend;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget row(List<String> cells, TextStyle? style) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: MergeSemantics(
        child: Row(
          children: [
            Expanded(flex: 4, child: Text(cells.first, style: style)),
            for (final cell in cells.skip(1))
              Expanded(
                flex: 3,
                child: Text(cell, textAlign: TextAlign.end, style: style),
              ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        row([
          'Period',
          for (final m in Metric.values) m.label,
        ], text.labelMedium?.copyWith(color: AppColors.inkMuted)),
        const Divider(),
        for (final p in trend.points.reversed)
          row([
            bucketLabel(p.start, trend.granularity),
            for (final m in Metric.values) Formatters.count(p.totals.of(m)),
          ], text.bodySmall),
      ],
    );
  }
}

/// Trend chart with metric toggles, legend and a table alternative.
class TrendSection extends StatefulWidget {
  const TrendSection({super.key, required this.trend});

  final Trend trend;

  @override
  State<TrendSection> createState() => _TrendSectionState();
}

class _TrendSectionState extends State<TrendSection> {
  var _table = false;
  final _visible = {Metric.views, Metric.touches, Metric.contacts};

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final metrics = [
      for (final m in Metric.values)
        if (_visible.contains(m)) m,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${widget.trend.granularity.label} trend',
                style: text.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _table = !_table),
              icon: Icon(
                _table ? Icons.show_chart_rounded : Icons.table_rows_outlined,
                size: 18,
              ),
              label: Text(_table ? 'Chart' : 'Table'),
            ),
          ],
        ),
        if (_table)
          ChartDataTable(trend: widget.trend)
        else ...[
          const SizedBox(height: AppSpacing.sm),
          TrendLines(trend: widget.trend, metrics: metrics),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final metric in Metric.values)
                FilterChip(
                  showCheckmark: false,
                  selected: _visible.contains(metric),
                  selectedColor: AppColors.fieldFill,
                  backgroundColor: AppColors.card,
                  tooltip: 'Show or hide ${metric.label}',
                  avatar: Icon(
                    _style(metric, false).marker,
                    size: 12,
                    color: _visible.contains(metric)
                        ? _style(metric, false).color
                        : AppColors.hairline,
                  ),
                  label: Text(switch (metric) {
                    Metric.views => 'Views (solid)',
                    Metric.touches => 'Touches (dashed)',
                    Metric.contacts => 'Contacts (dotted)',
                  }),
                  onSelected: (on) => setState(() {
                    // At least one series stays visible.
                    if (on) {
                      _visible.add(metric);
                    } else if (_visible.length > 1) {
                      _visible.remove(metric);
                    }
                  }),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Labelled horizontal bars; the numbers carry the meaning.
class ComparisonBars extends StatelessWidget {
  const ComparisonBars({super.key, required this.rows});

  final List<(String label, int value)> rows;

  @override
  Widget build(BuildContext context) {
    final highest = rows.fold(1, (m, r) => math.max(m, r.$2));
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: MergeSemantics(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(label, style: text.bodyMedium)),
                      Text(Formatters.count(value), style: text.titleSmall),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ExcludeSemantics(child: _Bar(value / highest)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.fraction);

  final double fraction;

  @override
  Widget build(BuildContext context) => Container(
    height: 10,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: AppColors.fieldFill,
      borderRadius: BorderRadius.circular(8),
    ),
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraction),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => FractionallySizedBox(
        widthFactor: value.clamp(0, 1),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: const LinearGradient(
              colors: [AppColors.royalHigh, Color(0xFF2C9A73)],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}
