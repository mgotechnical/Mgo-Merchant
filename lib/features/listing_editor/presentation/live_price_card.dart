import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/cards.dart';
import '../providers/price_preview.dart';

/// The price customers will see, as the server works it out from today's rates.
class LivePriceCard extends ConsumerWidget {
  const LivePriceCard(this.content, {super.key});

  final ListingContent content;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = PriceKey.of(content);
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    if (key == null) {
      return const SoftCard(
        child: Text('Choose a grade and enter the weight to see the price.'),
      );
    }
    final preview = ref.watch(pricePreviewProvider(key));
    if (preview.hasError && !preview.isLoading) {
      return NoticeCard(
        tone: Tone.danger,
        title: errorMessage(preview.error!),
        action: 'Try again',
        onAction: () => ref.invalidate(pricePreviewProvider(key)),
      );
    }
    final price = preview.isLoading ? null : preview.value;
    if (price == null) {
      return const SoftCard(
        child: Row(
          children: [
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: AppSpacing.md),
            Expanded(child: Text('Working out today’s price…')),
          ],
        ),
      );
    }
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Customer price today', style: text.labelLarge),
          Text(
            Formatters.money(price.price),
            style: text.headlineSmall?.copyWith(color: AppColors.goldInk),
          ),
          const Divider(height: AppSpacing.xl),
          for (final (label, amount) in price.lines)
            KeyValueRow(label, Formatters.money(amount)),
          const SizedBox(height: AppSpacing.sm),
          for (final rate in price.rates)
            Text(
              rate.custom
                  ? '${rate.gradeName} · your rate ${Formatters.money(rate.rate)}/'
                        '${rate.perCarat ? 'ct' : 'g'}'
                  : '${rate.gradeName} rate ${Formatters.money(rate.rate)}/'
                        '${rate.perCarat ? 'ct' : 'g'} · ${Formatters.day(rate.date)}',
              style: muted,
            ),
          Text(
            price.rates.any((r) => r.custom)
                ? 'Your own rate is used where you set one. Change it in '
                      'Profile → My metal rates.'
                : 'The price follows MGO’s rates each day.',
            style: muted,
          ),
        ],
      ),
    );
  }
}
