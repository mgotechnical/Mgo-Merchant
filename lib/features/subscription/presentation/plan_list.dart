import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/billing/plan_store.dart';
import '../../../core/models/billing.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../legal/presentation/legal_links.dart';
import '../providers/billing_controller.dart';

Future<void> openStoreSubscriptions(BuildContext context, Uri url) async {
  var opened = false;
  try {
    opened = await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    showMessage(context, 'This device cannot open that page.');
  }
}

/// True when [source] is the app store on this phone.
bool soldHere(PlanSource source, StoreKind store) => switch (store) {
  StoreKind.google => source == PlanSource.google,
  StoreKind.apple || StoreKind.sample => source == PlanSource.apple,
};

/// The plans that can be bought, with the store's own prices.
class PlanList extends ConsumerWidget {
  const PlanList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView(
    value: ref.watch(billingProvider),
    compact: true,
    onRetry: () => ref.invalidate(billingProvider),
    builder: (billing) => !billing.enabled || billing.plans.isEmpty
        ? const SizedBox.shrink()
        : _Plans(billing),
  );
}

class _Plans extends ConsumerStatefulWidget {
  const _Plans(this.billing);

  final BillingOverview billing;

  @override
  ConsumerState<_Plans> createState() => _PlansState();
}

class _PlansState extends ConsumerState<_Plans> {
  BillingCycle? _chosen;

  /// The periods on sale, in order.
  List<BillingCycle> get _cycles => [
    for (final cycle in BillingCycle.values)
      if (widget.billing.plans.any(
        (p) => p.options.any((o) => o.cycle == cycle),
      ))
        cycle,
  ];

  /// What was tapped, else the period being paid for, else the shortest.
  BillingCycle get _cycle {
    final renewing = widget.billing.renewing?.productId;
    final paying = renewing == null
        ? null
        : widget.billing.find(renewing)?.$2.cycle;
    return _chosen ?? paying ?? _cycles.first;
  }

  @override
  Widget build(BuildContext context) {
    final billing = widget.billing;
    final cycles = _cycles;
    final cycle = _cycle;
    final store = ref.watch(planStoreProvider);
    final activity = ref.watch(billingControllerProvider);
    final controller = ref.read(billingControllerProvider.notifier);
    final prices = ref.watch(storePricesProvider);
    final renewing = billing.renewing;
    // A second subscription elsewhere would charge the merchant twice. Other
    // stores are not named: each app may speak only of its own.
    final elsewhere =
        renewing != null && !soldHere(renewing.source, store.kind);
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted);
    final storeName = store.kind == StoreKind.google
        ? 'Google Play'
        : 'your Apple Account';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Plans'),
        if (activity.message != null) ...[
          NoticeCard(
            tone: activity.failed ? Tone.danger : Tone.success,
            title: activity.message!,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (elsewhere) ...[
          const NoticeCard(
            tone: Tone.pending,
            title: 'Your plan renews where you bought it',
            message: 'Cancel it there before buying a plan here.',
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (prices.hasError) ...[
          NoticeCard(
            tone: Tone.danger,
            title: 'Prices are not available right now.',
            action: 'Try again',
            onAction: () => ref.invalidate(storePricesProvider),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (cycles.length > 1) ...[
          SegmentedButton<BillingCycle>(
            showSelectedIcon: false,
            segments: [
              for (final option in cycles)
                ButtonSegment(
                  value: option,
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(option.label),
                  ),
                ),
            ],
            selected: {cycle},
            onSelectionChanged: (next) => setState(() => _chosen = next.single),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        for (final plan in billing.plans)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _PlanCard(
              plan: plan,
              cycle: cycle,
              tier: billing.tiers,
              // A store that cannot answer offers nothing; null is "asking".
              prices: prices.hasError ? const {} : prices.value,
              current: billing.current,
              renewingProduct: renewing?.productId,
              onBuy: elsewhere || activity.busy ? null : controller.buy,
            ),
          ),
        if (billing.tiers) ...[
          const _Included(),
          const SizedBox(height: AppSpacing.md),
        ],
        if (activity.busy) ...[
          const LinearProgressIndicator(),
          TextButton(
            onPressed: controller.stopWaiting,
            child: const Text('Stop waiting'),
          ),
        ],
        Text(
          'Subscriptions renew automatically at the price shown until you '
          'cancel. Payment is taken from $storeName. Cancel at least 24 hours '
          'before the period ends to avoid the next charge.'
          '${billing.razorpayOffered && store.kind == StoreKind.google ? ' '
                    'If you choose Razorpay instead, you pay once for the '
                    'period and it does not renew.' : ''}',
          style: muted,
        ),
        if (store.kind == StoreKind.sample)
          Text('Sample plans and prices. Nothing is charged.', style: muted),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: activity.busy ? null : controller.restore,
          child: const Text('Restore purchases'),
        ),
        if (renewing != null && !elsewhere)
          TextButton(
            onPressed: () => openStoreSubscriptions(context, store.manageUrl),
            child: const Text('Manage or cancel subscription'),
          ),
        const LegalLinks(),
      ],
    );
  }
}

/// What a merchant gets on any tier.
class _Included extends StatelessWidget {
  const _Included();

  static const _items = [
    'Create and manage your listings',
    'See views, taps and wishlist activity',
    'Receive enquiries from interested buyers',
    'Reports and analytics',
    'Verified merchant profile and support',
  ];

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Every plan includes',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: AppColors.chartViews,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(item)),
              ],
            ),
          ),
      ],
    ),
  );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.cycle,
    required this.tier,
    required this.prices,
    required this.current,
    required this.renewingProduct,
    required this.onBuy,
  });

  final SalePlan plan;

  /// The period chosen above the cards.
  final BillingCycle cycle;
  final bool tier;

  /// Null while the store is being asked.
  final Map<String, String>? prices;
  final CurrentPlan? current;
  final String? renewingProduct;
  final void Function(PlanOption option)? onBuy;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    final limit = plan.listingLimit;
    final option = plan.options.where((o) => o.cycle == cycle).firstOrNull;
    final price = option == null ? null : prices?[option.productId];
    final mine = current?.planCode == plan.code;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(plan.name, style: text.titleMedium)),
              if (mine) const StatusBadge('Your plan', Tone.success),
            ],
          ),
          Text(
            tier
                ? goldLimitLabel(plan.goldMaxG)
                : limit == null
                ? 'Unlimited live or pending listings'
                : '$limit live or pending listings',
          ),
          if (plan.description.isNotEmpty) Text(plan.description),
          if (option != null && option.savingPercent > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusBadge('Save ${option.savingPercent}%', Tone.success),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (option != null && prices == null)
            const ShimmerBox(height: 48, radius: AppRadius.pill)
          else if (option != null && price != null) ...[
            renewingProduct == option.productId
                ? OutlinedButton(
                    onPressed: null,
                    child: Text('$price per ${option.cycle.per} · Active'),
                  )
                : FilledButton(
                    onPressed: onBuy == null ? null : () => onBuy!(option),
                    child: Text(
                      'Subscribe · $price per ${option.cycle.per}',
                      textAlign: TextAlign.center,
                    ),
                  ),
            if (tier)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  'Price includes GST.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
              ),
          ] else
            Text('Not available to buy yet.', style: muted),
        ],
      ),
    );
  }
}
