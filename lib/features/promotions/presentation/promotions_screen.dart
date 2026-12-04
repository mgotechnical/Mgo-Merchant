import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/promotion.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/states.dart';
import '../providers/promotion_controller.dart';
import 'promotion_widgets.dart';

/// The merchant's banners and how each is doing.
class PromotionsScreen extends ConsumerWidget {
  const PromotionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salesOn = ref.watch(promotionConfigProvider).value?.salesOn;
    void create() => context.push(Routes.newPromotion);
    return Scaffold(
      appBar: const HubAppBar(title: 'Promotions'),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(campaignsProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            AsyncView(
              value: ref.watch(campaignsProvider),
              compact: true,
              onRetry: () => ref.invalidate(campaignsProvider),
              builder: (campaigns) => campaigns.isEmpty
                  ? const EmptyState(
                      icon: Icons.campaign_outlined,
                      title: 'Show your shop on the MGO home screen',
                      message:
                          'Send a banner for review. Once approved, pay to '
                          'show it to customers near you, in your state or '
                          'across India.',
                    )
                  : Column(
                      children: [
                        for (final campaign in campaigns)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: _CampaignCard(campaign),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: salesOn == true
          ? StickyActionBar(
              children: [PrimaryButton(label: 'New banner', onPressed: create)],
            )
          : null,
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard(this.campaign);

  final BannerCampaign campaign;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    final totals = campaign.totals;
    return SoftCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push(Routes.promotion(campaign.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BannerPicture(campaign.draft.image),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        campaign.draft.title,
                        style: text.titleMedium,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    BannerBadge(campaign.status),
                  ],
                ),
                Text('${campaign.place} · ${campaign.draft.days} days'),
                if (campaign.endsAt case final ends?
                    when campaign.status == BannerStatus.live)
                  Text('Until ${Formatters.date(ends)}', style: muted),
                if (campaign.status.paid)
                  Text(
                    '${Formatters.count(totals.views)} views · '
                    '${Formatters.count(totals.taps)} taps · '
                    '${Formatters.count(totals.leads)} enquiries',
                    style: muted,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
