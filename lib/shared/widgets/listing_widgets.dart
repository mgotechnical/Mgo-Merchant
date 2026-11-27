import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/models/listing.dart';
import '../../core/models/reporting.dart';
import '../../core/models/tone.dart';
import '../../core/utils/formatters.dart';
import 'cards.dart';
import 'chips.dart';
import 'jewellery.dart';

/// The only mapping from listing status to its colour tone.
Tone listingTone(ListingStatus status) => switch (status) {
  ListingStatus.approved => Tone.success,
  ListingStatus.pending => Tone.pending,
  ListingStatus.rejected => Tone.danger,
  ListingStatus.shelved => Tone.paused,
  ListingStatus.hold => Tone.booked,
  ListingStatus.sold => Tone.sold,
  ListingStatus.draft ||
  ListingStatus.hidden ||
  ListingStatus.unknown => Tone.neutral,
};

class ListingStatusBadge extends StatelessWidget {
  const ListingStatusBadge(this.status, {super.key});

  final ListingStatus status;

  @override
  Widget build(BuildContext context) =>
      StatusBadge(status.label, listingTone(status));
}

IconData metricIcon(Metric metric) => switch (metric) {
  Metric.views => Icons.visibility_outlined,
  Metric.touches => Icons.touch_app_outlined,
  Metric.contacts => Icons.call_outlined,
};

/// Views, touches and contacts in one line.
class EngagementStrip extends StatelessWidget {
  const EngagementStrip(this.totals, {super.key});

  final MetricTotals totals;

  @override
  Widget build(BuildContext context) => Semantics(
    label: [
      for (final m in Metric.values) '${totals.of(m)} ${m.label}',
    ].join(', '),
    child: ExcludeSemantics(
      child: Wrap(
        spacing: AppSpacing.md,
        children: [
          for (final metric in Metric.values)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(metricIcon(metric), size: 15, color: AppColors.inkMuted),
                const SizedBox(width: 3),
                Text(
                  Formatters.compact(totals.of(metric)),
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: AppColors.inkMuted),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class ListingCard extends StatelessWidget {
  const ListingCard({
    super.key,
    required this.listing,
    required this.subtitle,
    required this.onTap,
    this.totals,
    this.footer,
  });

  final Listing listing;
  final String subtitle;
  final VoidCallback onTap;
  final MetricTotals? totals;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListingImage(listing.cover, width: 104, height: 112),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          Formatters.money(listing.expectedSellingPrice),
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldInk,
                          ),
                        ),
                        ListingStatusBadge(listing.status),
                      ],
                    ),
                    if (totals != null) ...[
                      const SizedBox(height: 6),
                      EngagementStrip(totals!),
                    ],
                  ],
                ),
              ),
            ],
          ),
          ?footer,
        ],
      ),
    );
  }
}

/// Photo-first card for the two-column catalogue.
class ListingGridCard extends StatelessWidget {
  const ListingGridCard({
    super.key,
    required this.listing,
    required this.subtitle,
    required this.onTap,
    this.totals,
  });

  final Listing listing;
  final String subtitle;
  final VoidCallback onTap;
  final MetricTotals? totals;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ListingImage(listing.cover, radius: 0),
                Positioned(
                  left: 8,
                  top: 8,
                  right: 8,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ListingStatusBadge(listing.status),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listing.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    Formatters.money(listing.expectedSellingPrice),
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldInk,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                // Keeps cards in a row the same height.
                totals == null
                    ? Text(
                        'Not published',
                        style: text.labelMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: EngagementStrip(totals!),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tall photo card with a rank, used for the best performers.
class ListingSpotlightCard extends StatelessWidget {
  const ListingSpotlightCard({
    super.key,
    required this.performance,
    required this.rank,
    required this.onTap,
  });

  final ListingPerformance performance;
  final int rank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final listing = performance.listing;
    final text = Theme.of(context).textTheme;
    final views = '${Formatters.compact(performance.totals.views)} views';
    return Semantics(
      container: true,
      button: true,
      label:
          'Number $rank, ${listing.productName}, '
          '${Formatters.money(listing.expectedSellingPrice)}, $views',
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: 200,
        height: 250,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ListingImage(listing.cover, radius: 0),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xF2011F18)],
                    stops: [0.38, 0.92],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 12,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.goldGradient,
                  ),
                  child: Text(
                    '$rank',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.royal,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing.productName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(color: Colors.white),
                      ),
                      Text(
                        Formatters.money(listing.expectedSellingPrice),
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.goldLight,
                        ),
                      ),
                      Text(
                        views,
                        style: text.labelMedium?.copyWith(
                          color: AppColors.onDarkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
