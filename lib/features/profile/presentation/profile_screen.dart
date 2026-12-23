import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/store_rules.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/merchant.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/app_version_label.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../auth/providers/session_controller.dart';
import '../../customers/providers/customer_providers.dart';
import '../../dashboard/providers/dashboard_providers.dart';

Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final confirmed = await confirmAction(
    context,
    title: 'Sign out?',
    message: 'You will need a new code to sign in again.',
    confirmLabel: 'Sign out',
  );
  if (confirmed) await ref.read(sessionProvider.notifier).signOut();
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static List<(IconData, Color, String, String)> get _menu => [
    (
      Icons.edit_outlined,
      Color(0xFF0F4B3A),
      'Edit business profile',
      Routes.editProfile,
    ),
    (Icons.qr_code_2_rounded, Color(0xFF8A5A12), 'Store QR', Routes.storeQr),
    (
      Icons.price_change_outlined,
      Color(0xFF2F5D8A),
      'My metal rates',
      Routes.metalRates,
    ),
    (
      Icons.campaign_outlined,
      Color(0xFF7A2E3A),
      'Promotions',
      Routes.promotions,
    ),
    (
      Icons.verified_user_outlined,
      Color(0xFF1F6F5C),
      'Identity verification',
      Routes.kyc,
    ),
    if (!StoreRules.subscriptionsRemoved)
      (
        Icons.workspace_premium_outlined,
        Color(0xFF9A7B1A),
        'Subscription',
        Routes.subscription,
      ),
    (
      Icons.notifications_none_rounded,
      Color(0xFF24558F),
      'Notifications',
      Routes.notifications,
    ),
    (Icons.settings_outlined, Color(0xFF4F5D58), 'Settings', Routes.settings),
    (
      Icons.support_agent_rounded,
      Color(0xFF6A3D7C),
      'Help and support',
      Routes.support,
    ),
    (
      Icons.privacy_tip_outlined,
      Color(0xFF2F6B73),
      'Privacy policy',
      Routes.privacy,
    ),
    (
      Icons.description_outlined,
      Color(0xFF6B5B2F),
      'Terms and conditions',
      Routes.terms,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final data = profile.hasError ? null : profile.value;
    final selling =
        !StoreRules.promotionsRemoved &&
        (ref.watch(appConfigProvider).value?.promotions ?? false);
    final menu = [
      for (final item in _menu)
        if (selling || item.$4 != Routes.promotions) item,
    ];
    return Scaffold(
      body: HeroLayout(
        title: 'Profile',
        header: [if (data != null) _Identity(data)],
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.page,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          children: [
            AsyncView(
              value: profile,
              compact: true,
              onRetry: () => ref.invalidate(profileProvider),
              builder: (data) => Column(
                children: [
                  const _Stats(),
                  const SizedBox(height: AppSpacing.md),
                  _Business(data),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            // Always reachable, even when the profile fails to load.
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < menu.length; i++) ...[
                    if (i > 0) const _Hairline(),
                    _MenuRow(
                      icon: menu[i].$1,
                      color: menu[i].$2,
                      label: menu[i].$3,
                      onTap: () => context.push(menu[i].$4),
                    ),
                  ],
                  const _Hairline(),
                  _MenuRow(
                    icon: Icons.logout_rounded,
                    color: AppColors.danger,
                    label: 'Sign out',
                    danger: true,
                    onTap: () => confirmSignOut(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppVersionLabel(),
          ],
        ),
      ),
    );
  }
}

/// Logo, name and status on the green header.
class _Identity extends StatelessWidget {
  const _Identity(this.profile);

  final MerchantProfile profile;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          profile.logo == null
              ? InitialsAvatar(profile.businessName, radius: 36)
              : ListingImage(
                  profile.logo,
                  width: 72,
                  height: 72,
                  radius: 36,
                  semanticLabel: 'Business logo',
                ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.businessName,
                  style: text.titleMedium?.copyWith(color: AppColors.onDark),
                ),
                Text(
                  '${profile.ownerName} · '
                  '${Formatters.phone(profile.phone)}',
                  style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    StatusBadge(
                      profile.accountStatus.label,
                      profile.accountStatus.tone,
                    ),
                    StatusBadge(
                      profile.kycStatus.label,
                      profile.kycStatus.tone,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stats extends ConsumerWidget {
  const _Stats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(listingCountsProvider).value;
    final enquiries = ref.watch(enquiryCountsProvider).value;
    int sum(Map<Object, int> counts) => counts.values.fold(0, (a, b) => a + b);
    final stats = [
      ('Listings', listings == null ? null : sum(listings)),
      (
        'Active',
        listings == null ? null : listings[ListingStatus.approved] ?? 0,
      ),
      ('Enquiries', enquiries == null ? null : sum(enquiries)),
    ];
    final text = Theme.of(context).textTheme;
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Row(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0)
              const SizedBox(
                height: 36,
                child: VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.cardEdge,
                ),
              ),
            Expanded(
              child: MergeSemantics(
                child: Column(
                  children: [
                    Text(
                      stats[i].$2 == null
                          ? '—'
                          : Formatters.count(stats[i].$2!),
                      style: text.headlineSmall?.copyWith(
                        color: AppColors.goldInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stats[i].$1,
                      style: text.labelMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Business extends ConsumerWidget {
  const _Business(this.profile);

  final MerchantProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider).value;
    final categories = [
      for (final id in profile.categoryIds)
        if (config?.category(id) case final category?)
          '${category.metal.label} ${category.name}',
    ];
    final address = [
      profile.addressLine,
      profile.city,
      profile.state,
      profile.pincode,
    ].where((part) => part.isNotEmpty).join(', ');
    return SoftCard(
      child: Column(
        children: [
          _Pair('Email', _readable(profile.email, breakAfter: '@.')),
          const _RowDivider(),
          _Pair('Address', _readable(address)),
          const _RowDivider(),
          _Pair(
            'Categories',
            null,
            child: categories.isEmpty
                ? const _ValueText('—')
                : Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final name in categories) _CategoryChip(name),
                    ],
                  ),
          ),
          const _RowDivider(),
          _Pair('Merchant code', _readable(profile.merchantCode)),
          if (profile.gstNumber.isNotEmpty) ...[
            const _RowDivider(),
            _Pair('GST number', _readable(profile.gstNumber)),
          ],
        ],
      ),
    );
  }

  static String _readable(String value, {String breakAfter = ''}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '—';
    if (breakAfter.isEmpty) return trimmed;
    return trimmed.replaceAllMapped(
      RegExp('[${RegExp.escape(breakAfter)}]'),
      (match) => '${match[0]}\u200b',
    );
  }
}

/// Label and value share one vertical edge on every row.
class _Pair extends StatelessWidget {
  const _Pair(this.label, this.value, {this.child});

  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 108,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              style: text.labelMedium?.copyWith(color: AppColors.inkMuted),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: child ?? _ValueText(value ?? '—')),
      ],
    );
  }
}

class _ValueText extends StatelessWidget {
  const _ValueText(this.value);

  final String value;

  @override
  Widget build(BuildContext context) => Text(
    value,
    style: Theme.of(context).textTheme.titleSmall?.copyWith(height: 1.35),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.fieldFill,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      border: Border.all(color: AppColors.cardEdge),
    ),
    child: Text(label, style: Theme.of(context).textTheme.labelSmall),
  );
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: Divider(height: 1, thickness: 1, color: AppColors.cardEdge),
  );
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: AppColors.hairline);
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            IconBadge(icon, color: color, size: 36),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: text.titleSmall?.copyWith(
                  color: danger ? AppColors.danger : null,
                ),
              ),
            ),
            if (!danger)
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.inkMuted,
              ),
          ],
        ),
      ),
    );
  }
}
