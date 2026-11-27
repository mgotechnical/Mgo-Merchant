import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/account.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/states.dart';

final _plansProvider = FutureProvider.autoDispose<List<Plan>>(
  (ref) => ref.watch(subscriptionRepositoryProvider).plans(),
);

class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const HubAppBar(title: 'Subscription'),
    body: ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        AsyncView(
          value: ref.watch(subscriptionProvider),
          compact: true,
          onRetry: () => ref.invalidate(subscriptionProvider),
          builder: (data) => _Current(data),
        ),
        const SectionHeader('Plans'),
        AsyncView(
          value: ref.watch(_plansProvider),
          compact: true,
          onRetry: () => ref.invalidate(_plansProvider),
          builder: (plans) => Column(
            children: [
              for (final plan in plans)
                _PlanCard(
                  plan: plan,
                  current:
                      ref.watch(subscriptionProvider).value?.plan.code ==
                      plan.code,
                ),
            ],
          ),
        ),
        Text(
          'Sample plans and prices. MGO sets the real ones. Renewal and '
          'upgrades become available after the backend is connected.',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
      ],
    ),
  );
}

class _Current extends StatelessWidget {
  const _Current(this.subscription);

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final onDark = text.bodyMedium?.copyWith(color: AppColors.onDarkMuted);
    return Column(
      children: [
        HeroPanel(
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusBadge(
                    subscription.active ? 'Active' : 'Expired',
                    subscription.active ? Tone.success : Tone.danger,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${subscription.plan.name} plan',
                    style: text.displaySmall?.copyWith(color: AppColors.onDark),
                  ),
                  Text(
                    '${Formatters.day(subscription.startsOn)} – '
                    '${Formatters.day(subscription.endsOn)}',
                    style: onDark,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SectionHeader('Usage'),
        SoftCard(
          child: Column(
            children: [
              for (final quota in subscription.quotas)
                MergeSemantics(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(quota.label)),
                          Text(
                            '${quota.used} of ${quota.limit}',
                            style: text.titleSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      LinearProgressIndicator(
                        value: quota.fraction,
                        minHeight: 10,
                        borderRadius: BorderRadius.circular(8),
                        color: quota.isFull ? AppColors.danger : null,
                      ),
                      if (quota.isFull)
                        const Padding(
                          padding: EdgeInsets.only(top: AppSpacing.sm),
                          child: Text('Limit reached.'),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.current});

  final Plan plan;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(plan.name, style: text.titleMedium)),
                if (current) const StatusBadge('Your plan', Tone.success),
              ],
            ),
            Text(
              '${Formatters.money(plan.monthlyPrice)} per month',
              style: text.titleSmall?.copyWith(color: AppColors.goldInk),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final feature in plan.features)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppColors.chartViews,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(feature)),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: null,
              child: Text(current ? 'Renew' : 'Upgrade'),
            ),
          ],
        ),
      ),
    );
  }
}
