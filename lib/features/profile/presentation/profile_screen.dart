import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/merchant.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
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

  static const _menu = [
    (
      Icons.edit_outlined,
      Color(0xFF0F4B3A),
      'Edit business profile',
      Routes.editProfile,
    ),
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
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final data = profile.hasError ? null : profile.value;
    return Scaffold(
      body: HeroLayout(
        title: 'Profile',
        header: [if (data != null) _Identity(data)],
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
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
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final (icon, color, label, route) in _menu)
                    ListTile(
                      leading: IconBadge(icon, color: color, size: 38),
                      title: Text(label),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(route),
                    ),
                  ListTile(
                    leading: const IconBadge(
                      Icons.logout_rounded,
                      color: AppColors.danger,
                      size: 38,
                    ),
                    title: const Text('Sign out'),
                    textColor: AppColors.danger,
                    onTap: () => confirmSignOut(context, ref),
                  ),
                ],
              ),
            ),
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
        crossAxisAlignment: CrossAxisAlignment.start,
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
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          for (final (label, value) in stats)
            Expanded(
              child: MergeSemantics(
                child: Column(
                  children: [
                    Text(
                      value == null ? '—' : Formatters.count(value),
                      style: text.headlineSmall?.copyWith(
                        color: AppColors.goldInk,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: text.labelMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
    return SoftCard(
      child: Column(
        children: [
          KeyValueRow('Email', profile.email),
          KeyValueRow(
            'Address',
            [
              profile.addressLine,
              profile.city,
              profile.state,
              profile.pincode,
            ].where((p) => p.isNotEmpty).join(', '),
          ),
          KeyValueRow(
            'Categories',
            categories.isEmpty ? '—' : categories.join(', '),
          ),
          KeyValueRow('Merchant code', profile.merchantCode),
        ],
      ),
    );
  }
}
