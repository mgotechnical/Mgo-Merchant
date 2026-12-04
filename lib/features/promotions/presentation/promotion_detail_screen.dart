import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/promotion.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/promotion_controller.dart';
import 'promotion_widgets.dart';

/// One banner: what to do next, or how it is doing.
class PromotionDetailScreen extends ConsumerStatefulWidget {
  const PromotionDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<PromotionDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<PromotionDetailScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(promotionControllerProvider.notifier).clear();
    });
  }

  Future<void> _delete() async {
    final sure = await confirmAction(
      context,
      title: 'Delete this banner?',
      message: 'Its picture and details are removed.',
      confirmLabel: 'Delete banner',
      destructive: true,
    );
    if (!sure || !mounted) return;
    try {
      await ref.read(promotionRepositoryProvider).delete(widget.id);
      if (!mounted) return;
      context.pop();
      ref.read(dataRevisionProvider.notifier).bump();
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(campaignProvider(widget.id));
    final campaign = value.value;
    return Scaffold(
      appBar: const HubAppBar(title: 'Banner'),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(campaignProvider(widget.id).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            AsyncView(
              value: value,
              compact: true,
              onRetry: () => ref.invalidate(campaignProvider(widget.id)),
              builder: (data) => _Body(data, onDelete: _delete),
            ),
          ],
        ),
      ),
      bottomNavigationBar: campaign == null ? null : _actions(campaign),
    );
  }

  Widget? _actions(BannerCampaign campaign) {
    if (campaign.status == BannerStatus.approved) {
      return _PayBar(campaign);
    }
    if (!campaign.status.editable) return null;
    return StickyActionBar(
      children: [
        PrimaryButton(
          label: 'Change and send for review',
          onPressed: () => context.push(Routes.editPromotion(campaign.id)),
        ),
      ],
    );
  }
}

class _PayBar extends ConsumerWidget {
  const _PayBar(this.campaign);

  final BannerCampaign campaign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(promotionControllerProvider);
    final controller = ref.read(promotionControllerProvider.notifier);
    final rate = ref
        .watch(promotionConfigProvider)
        .value
        ?.rate(campaign.draft.reach, campaign.draft.days);
    final price = rate == null
        ? null
        : ref.watch(bannerPriceProvider(rate.productId));
    final label = price?.value;
    return StickyActionBar(
      children: [
        if (activity.busy)
          SecondaryButton(
            label: 'Stop waiting',
            onPressed: controller.stopWaiting,
          ),
        PrimaryButton(
          label: label == null
              ? price?.isLoading ?? true
                    ? 'Checking price…'
                    : 'Not available to buy yet'
              : 'Pay $label',
          busy: activity.busy,
          onPressed: label == null || activity.busy
              ? null
              : () => controller.pay(campaign.id),
        ),
      ],
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body(this.campaign, {required this.onDelete});

  final BannerCampaign campaign;
  final VoidCallback onDelete;

  /// What the status means for the merchant.
  (String, String?) get _explanation => switch (campaign.status) {
    BannerStatus.draft => ('Not sent yet', 'Send it for review when ready.'),
    BannerStatus.pending => (
      'MGO is reviewing it',
      'You will be told when it is approved. You pay only after that.',
    ),
    BannerStatus.approved => (
      'Approved',
      'Pay to start it'
          '${campaign.payBy == null ? '.' : ' by ${Formatters.date(campaign.payBy!)}.'}',
    ),
    BannerStatus.rejected => ('Not approved', campaign.reviewNote),
    BannerStatus.scheduled => (
      'Paid and waiting for a slot',
      campaign.startsAt == null
          ? null
          : 'Starts on ${Formatters.date(campaign.startsAt!)}.',
    ),
    BannerStatus.live => (
      'Customers can see it',
      campaign.endsAt == null
          ? null
          : 'Runs until ${Formatters.date(campaign.endsAt!)}.',
    ),
    BannerStatus.ended => ('Finished', null),
    BannerStatus.stopped => ('MGO stopped it', campaign.reviewNote),
    BannerStatus.refunded => ('Refunded', 'It is no longer shown.'),
    BannerStatus.expired => (
      'Not paid in time',
      'Send it for review again to use it.',
    ),
    BannerStatus.unknown => ('Update the app to see this banner', null),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final activity = ref.watch(promotionControllerProvider);
    final (title, message) = _explanation;
    final draft = campaign.draft;
    final radius = ref.watch(promotionConfigProvider).value?.localRadiusKm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activity.message != null) ...[
          NoticeCard(
            tone: activity.failed ? Tone.danger : Tone.success,
            title: activity.message!,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        BannerPicture(draft.image),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(child: Text(draft.title, style: text.titleLarge)),
            BannerBadge(campaign.status),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        NoticeCard(tone: campaign.status.tone, title: title, message: message),
        if (campaign.status.paid) ...[
          const SectionHeader('Performance'),
          Row(
            children: [
              _Figure('Views', campaign.totals.views),
              const SizedBox(width: AppSpacing.sm),
              _Figure('Taps', campaign.totals.taps),
              const SizedBox(width: AppSpacing.sm),
              _Figure('Enquiries', campaign.totals.leads),
            ],
          ),
          if (campaign.daily.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final day in campaign.daily.reversed)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: AppSpacing.md,
                        children: [
                          Text(Formatters.dayShort(day.day)),
                          Text(
                            '${day.totals.views} views · '
                            '${day.totals.taps} taps · '
                            '${day.totals.leads} enquiries',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
        const SectionHeader('Details'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Detail(
                'Shown in',
                draft.reach == BannerReach.local && radius != null
                    ? '${campaign.place}, within $radius km'
                    : campaign.place,
              ),
              _Detail('Runs for', '${draft.days} days'),
              _Detail('A tap opens', campaign.productName ?? 'Your shop'),
            ],
          ),
        ),
        if (campaign.status.deletable)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: TextButton(
              onPressed: activity.busy ? null : onDelete,
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: const Text('Delete banner'),
            ),
          ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: SoftCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: MergeSemantics(
          child: Column(
            children: [
              FittedBox(
                child: Text(Formatters.count(value), style: text.headlineSmall),
              ),
              FittedBox(child: Text(label, style: text.labelMedium)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
        Text(value),
      ],
    ),
  );
}
