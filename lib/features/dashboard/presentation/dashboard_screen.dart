import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/store_rules.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/account.dart';
import '../../../core/models/crm.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/merchant.dart';
import '../../../core/models/reporting.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/charts/trend_chart.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/effects.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../../shared/widgets/listing_widgets.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../customers/presentation/crm_widgets.dart';
import '../../listings/providers/listing_providers.dart';
import '../providers/dashboard_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const _periods = [
    DatePreset.today,
    DatePreset.thisWeek,
    DatePreset.thisMonth,
    DatePreset.lastMonth,
    DatePreset.thisYear,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(listingCountsProvider);
    final firstUse = counts.value?.isEmpty ?? false;
    final overview = ref.watch(dashboardOverviewProvider);
    final data = overview.hasError ? null : overview.value;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          edgeOffset: MediaQuery.paddingOf(context).top,
          onRefresh: () async {
            refreshDashboard(ref);
            await ref
                .read(dashboardOverviewProvider.future)
                .then<void>((_) {}, onError: (_) {});
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            children: [
              _Hero(overview: firstUse ? null : data),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Notices(),
                    if (firstUse)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: _FirstUse(
                          onAdd: () => context.push(Routes.newListing),
                        ),
                      )
                    else if (data == null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: AsyncView(
                          value: overview,
                          compact: true,
                          loading: const ShimmerBox(height: 300, radius: 24),
                          onRetry: () =>
                              ref.invalidate(dashboardOverviewProvider),
                          builder: (_) => const SizedBox.shrink(),
                        ),
                      ),
                    const SectionHeader('Quick actions'),
                    const _QuickActions(),
                    if (!firstUse) ...[
                      const SizedBox(height: AppSpacing.xl),
                      const _Promo(),
                      if (!StoreRules.promotionsRemoved) const _Promote(),
                      const SectionHeader('Your listings'),
                      AsyncView(
                        value: counts,
                        compact: true,
                        onRetry: () => ref.invalidate(listingCountsProvider),
                        builder: (data) => _StatusCounts(data),
                      ),
                      const _TopListings(),
                      const _Categories(),
                      const _FollowUps(),
                      const _RecentEnquiries(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Green header with the greeting and, once loaded, the performance chart and
/// the metric tiles that overlap its lower edge.
class _Hero extends ConsumerWidget {
  const _Hero({required this.overview});

  final Overview? overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = overview;
    return Stack(
      children: [
        Positioned.fill(
          // The tiles hang below the green area.
          bottom: data == null ? 0 : 64,
          child: const HeroPanel(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
            child: SizedBox.expand(),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.md,
              AppSpacing.page,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Header(),
                if (data == null)
                  const SizedBox(height: AppSpacing.xl)
                else ...[
                  const SizedBox(height: AppSpacing.xl),
                  _Performance(data),
                  const SizedBox(height: AppSpacing.lg),
                  MetricTiles(
                    data.totals,
                    previous: data.previous,
                    onTap: () => context.go(Routes.reports),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final profile = ref.watch(profileProvider).value;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final clock = ref.watch(clockProvider);
    final today = ref.watch(appConfigProvider).value?.reports.zone.today(clock);
    final muted = text.bodySmall?.copyWith(color: AppColors.onDarkMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Semantics(
              button: true,
              label: 'Profile',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => context.go(Routes.profile),
                child: profile?.logo == null
                    ? InitialsAvatar(profile?.ownerName ?? 'MGO', radius: 26)
                    : ListingImage(
                        profile!.logo,
                        width: 52,
                        height: 52,
                        radius: 26,
                        semanticLabel: 'Business logo',
                      ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (today != null)
                    Text(Formatters.weekdayLong(today), style: muted),
                  if (profile != null)
                    Text(
                      profile.businessName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(color: AppColors.onDark),
                    ),
                ],
              ),
            ),
            CircleIconButton(
              onDark: true,
              icon: Icons.notifications_none_rounded,
              tooltip: 'Notifications',
              badgeCount: unread,
              onPressed: () => context.push(Routes.notifications),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: const Text(
                'Welcome back!',
                style: TextStyle(
                  fontFamily: 'PlayfairDisplay',
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onDark,
                ),
              ),
            ),
            const SampleDataBadge(onDark: true),
          ],
        ),
      ],
    );
  }
}

class _Notices extends ConsumerWidget {
  const _Notices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final plan = ref.watch(subscriptionProvider).value;
    final notices = [
      if (profile != null && profile.accountStatus != AccountStatus.active)
        NoticeCard(
          tone: profile.accountStatus.tone,
          title: profile.accountStatus.label,
          message: profile.statusReason,
        ),
      if (profile != null && profile.kycStatus != KycStatus.approved)
        NoticeCard(
          tone: profile.kycStatus.tone,
          title: profile.kycStatus.label,
          message: 'You can save drafts, but publishing waits for KYC.',
          action: profile.kycStatus == KycStatus.pending
              ? 'View documents'
              : 'Upload documents',
          onAction: () => context.push(Routes.kyc),
        ),
      if (plan != null && !plan.active)
        NoticeCard(
          tone: Tone.danger,
          title: plan.plan.code == Subscription.noPlan
              ? 'You have no active plan'
              : 'Your ${plan.plan.name} plan has expired',
          message: 'You can save drafts. Publishing needs a plan.',
          action: StoreRules.subscriptionsRemoved ? null : 'View plan',
          onAction: StoreRules.subscriptionsRemoved
              ? null
              : () => context.push(Routes.subscription),
        ),
    ];
    return Column(
      children: [
        for (final notice in notices)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: notice,
          ),
      ],
    );
  }
}

class _Performance extends ConsumerWidget {
  const _Performance(this.data);

  final Overview data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(dashboardPeriodProvider);
    final text = Theme.of(context).textTheme;
    final range = data.range.days == 1
        ? Formatters.day(data.range.start)
        : '${Formatters.dayShort(data.range.start)} – '
              '${Formatters.day(data.range.end)}';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Listing views',
                      style: text.labelLarge?.copyWith(
                        color: AppColors.onDarkMuted,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CountUp(
                        data.totals.views,
                        style: const TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w700,
                          color: AppColors.goldLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              DropdownPill(
                onDark: true,
                label: period.label,
                semanticsLabel: 'Period: ${period.label}',
                onTap: () async {
                  final picked = await pickOption(
                    context,
                    title: 'Show performance for',
                    selected: period,
                    options: [
                      for (final p in DashboardScreen._periods)
                        ChoiceItem(p, p.label),
                    ],
                  );
                  if (picked != null) {
                    ref
                        .read(dashboardPeriodProvider.notifier)
                        .select(picked.value);
                  }
                },
              ),
            ],
          ),
          Text(
            range,
            style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          TrendLines(
            trend: data.trend,
            metrics: const [Metric.views],
            onDark: true,
            height: 150,
            animate: false,
          ),
        ],
      ),
    );
  }
}

class _StatusCounts extends ConsumerWidget {
  const _StatusCounts(this.counts);

  final Map<ListingStatus, int> counts;

  static const _shown = [
    (ListingStatus.approved, Icons.check_circle_rounded),
    (ListingStatus.pending, Icons.hourglass_top_rounded),
    (ListingStatus.rejected, Icons.error_rounded),
    (ListingStatus.draft, Icons.edit_note_rounded),
    (ListingStatus.shelved, Icons.pause_circle_filled_rounded),
    (ListingStatus.sold, Icons.sell_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (status, icon) in _shown)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 112),
                  child: Semantics(
                    container: true,
                    button: true,
                    label: '${counts[status] ?? 0} ${status.label} listings',
                    excludeSemantics: true,
                    onTap: () => _open(context, ref, status),
                    child: SoftCard(
                      onTap: () => _open(context, ref, status),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconBadge(
                            icon,
                            color: listingTone(status).foreground,
                            size: 36,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            '${counts[status] ?? 0}',
                            style: text.headlineSmall,
                          ),
                          Text(
                            status.label,
                            style: text.labelMedium?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, ListingStatus status) {
    ref.read(listingQueryProvider.notifier).showStatus(status);
    context.go(Routes.listings);
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final actions = [
      ('listings', 'Add listing', () => context.push(Routes.newListing)),
      (
        'request_product',
        'Add customer',
        () => context.push(Routes.newCustomer),
      ),
      ('transactions', 'Reports', () => context.go(Routes.reports)),
      if (!StoreRules.subscriptionsRemoved)
        ('passport', 'My plan', () => context.push(Routes.subscription)),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (icon, label, onTap) in actions)
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              label: label,
              excludeSemantics: true,
              onTap: onTap,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(18),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 76),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Image.asset(
                              'assets/images/icons/$icon.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Leads to paid banners, while MGO sells them.
class _Promote extends ConsumerWidget {
  const _Promote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(appConfigProvider).value?.promotions ?? false)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: SoftCard(
        onTap: () => context.push(Routes.promotions),
        child: Row(
          children: [
            const Icon(Icons.campaign_rounded, color: AppColors.goldInk),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Promote your shop',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const Text('Show a banner on the MGO home screen.'),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

/// Banner inviting the merchant to add to the catalogue.
class _Promo extends StatelessWidget {
  const _Promo();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    void add() => context.push(Routes.newListing);
    return Semantics(
      container: true,
      button: true,
      label: 'Showcase your new arrivals. Add a listing',
      excludeSemantics: true,
      onTap: add,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: const Color(0xFF0B2A20),
          child: InkWell(
            onTap: add,
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: 180,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [Colors.transparent, Colors.black],
                      stops: [0, 0.5],
                    ).createShader(bounds),
                    child: Image.asset(
                      'assets/images/art/pendant.jpg',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: FractionallySizedBox(
                    widthFactor: 0.68,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Showcase your new arrivals',
                          style: TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onDark,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.goldGradient,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            'Add a listing',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.royal,
                            ),
                          ),
                        ),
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
}

class _FirstUse extends StatelessWidget {
  const _FirstUse({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: EmptyState(
      icon: Icons.diamond_outlined,
      title: 'Publish your first listing',
      message:
          'Add photos, details and a price. Views, touches and contacts appear '
          'here once customers see it.',
      actionLabel: 'Add listing',
      onAction: onAdd,
    ),
  );
}

/// A titled section that hides itself when there is nothing to show.
class _Section<T> extends StatelessWidget {
  const _Section({
    required this.title,
    required this.value,
    required this.onRetry,
    required this.isEmpty,
    required this.emptyTitle,
    required this.builder,
    this.action,
    this.onAction,
  });

  final String title;
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final bool Function(T data) isEmpty;
  final String emptyTitle;
  final Widget Function(T data) builder;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title, action: action, onAction: onAction),
      AsyncView(
        value: value,
        compact: true,
        onRetry: onRetry,
        builder: (data) => isEmpty(data)
            ? SoftCard(
                child: Text(
                  emptyTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.inkMuted),
                ),
              )
            : builder(data),
      ),
    ],
  );
}

class _Categories extends ConsumerWidget {
  const _Categories();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Section(
    title: 'Category views',
    action: 'See all',
    onAction: () => context.push(Routes.categoryReport),
    value: ref.watch(dashboardCategoriesProvider),
    onRetry: () => ref.invalidate(dashboardCategoriesProvider),
    isEmpty: (rows) => rows.every((r) => r.totals.views == 0),
    emptyTitle: 'No category activity in this period.',
    builder: (rows) => SoftCard(
      child: ComparisonBars(
        rows: [for (final r in rows.take(4)) (r.name, r.totals.views)],
      ),
    ),
  );
}

class _TopListings extends ConsumerWidget {
  const _TopListings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section(
      title: 'Top listings',
      action: 'Ranking',
      onAction: () => context.push(Routes.ranking),
      value: ref.watch(dashboardTopListingsProvider),
      onRetry: () => ref.invalidate(dashboardTopListingsProvider),
      isEmpty: (rows) => rows.isEmpty,
      emptyTitle: 'No listing was viewed in this period.',
      builder: (rows) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (final (index, row) in rows.indexed)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: Reveal(
                  index: index,
                  child: ListingSpotlightCard(
                    performance: row,
                    rank: index + 1,
                    onTap: () =>
                        context.push(Routes.listingAnalytics(row.listing.id)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FollowUps extends ConsumerWidget {
  const _FollowUps();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).nowUtc();
    return _Section(
      title: 'Follow-ups',
      value: ref.watch(followUpsProvider),
      onRetry: () => ref.invalidate(followUpsProvider),
      isEmpty: (rows) => rows.isEmpty,
      emptyTitle: 'Nothing to follow up.',
      builder: (rows) => SoftCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final item in rows.take(3))
              ListTile(
                leading: InitialsAvatar(item.name),
                title: Text(item.name),
                subtitle: FollowUpLine(due: item.due, now: now),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(
                  item.kind == FollowUpKind.enquiry
                      ? Routes.enquiry(item.id)
                      : Routes.customer(item.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecentEnquiries extends ConsumerWidget {
  const _RecentEnquiries();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider).value;
    final now = ref.watch(clockProvider).nowUtc();
    return _Section(
      title: 'Recent enquiries',
      action: 'View all',
      onAction: () => context.go(Routes.customers),
      value: ref.watch(recentEnquiriesProvider),
      onRetry: () => ref.invalidate(recentEnquiriesProvider),
      isEmpty: (rows) => rows.isEmpty || config == null,
      emptyTitle: 'No enquiries yet.',
      builder: (rows) => Column(
        children: [
          for (final enquiry in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: EnquiryCard(
                enquiry: enquiry,
                status: config!.enquiryStatus(enquiry.status),
                now: now,
                onTap: () => context.push(Routes.enquiry(enquiry.id)),
              ),
            ),
        ],
      ),
    );
  }
}
