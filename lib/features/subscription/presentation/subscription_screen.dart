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
import 'plan_list.dart';

/// The current plan, how much of it is used, and the plans on sale through the
/// phone's app store.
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
        const PlanList(),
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
                    subscription.active
                        ? 'Active'
                        : subscription.plan.code == Subscription.noPlan
                        ? 'Inactive'
                        : 'Expired',
                    subscription.active ? Tone.success : Tone.danger,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${subscription.plan.name} plan',
                    style: text.displaySmall?.copyWith(color: AppColors.onDark),
                  ),
                  if (subscription.plan.features.firstOrNull case final limit?)
                    Text(limit, style: onDark),
                  if ((subscription.startsOn, subscription.endsOn) case (
                    final from?,
                    final to,
                  ))
                    Text(
                      to == null
                          ? 'Since ${Formatters.day(from)}'
                          : '${Formatters.day(from)} – ${Formatters.day(to)}',
                      style: onDark,
                    ),
                ],
              ),
            ),
          ),
        ),
        // The server counts usage only against a plan.
        if (subscription.quotas.isNotEmpty) ...[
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
                              quota.limit == null
                                  ? '${quota.used} · no limit'
                                  : '${quota.used} of ${quota.limit}',
                              style: text.titleSmall,
                            ),
                          ],
                        ),
                        // Nothing to fill when there is no limit.
                        if (quota.limit != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          LinearProgressIndicator(
                            value: quota.fraction,
                            minHeight: 10,
                            borderRadius: BorderRadius.circular(8),
                            color: quota.isFull ? AppColors.danger : null,
                          ),
                        ],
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
      ],
    );
  }
}
