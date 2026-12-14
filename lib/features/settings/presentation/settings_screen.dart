import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/store_rules.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_mode.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/mock/sample_scenario.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../auth/providers/session_controller.dart';
import '../../profile/presentation/profile_screen.dart' show confirmSignOut;

/// Kept in memory only until the backend stores preferences.
class NotificationPreferences extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() => {
    'New enquiries': true,
    'Listing review results': true,
    if (!StoreRules.subscriptionsRemoved) 'Plan and renewal': true,
    'Performance highlights': false,
  };

  void set(String key, bool on) => state = {...state, key: on};
}

final notificationPreferencesProvider =
    NotifierProvider<NotificationPreferences, Map<String, bool>>(
      NotificationPreferences.new,
    );

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(notificationPreferencesProvider);
    final live = ref.watch(appModeProvider) == AppMode.live;
    final phone = ref.watch(sessionProvider).session?.phone;
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted);
    return Scaffold(
      appBar: const HubAppBar(title: 'Settings'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const SectionHeader('Notification preferences'),
          if (live)
            const SoftCard(
              child: Text(
                'Allow or block notifications for MGO Merchant in your phone '
                'settings. Your inbox in the app always shows everything.',
              ),
            )
          else ...[
            for (final entry in preferences.entries)
              ToggleCard(
                title: entry.key,
                subtitle: entry.value ? 'On' : 'Off',
                value: entry.value,
                onChanged: (on) => ref
                    .read(notificationPreferencesProvider.notifier)
                    .set(entry.key, on),
              ),
            Text(
              'Remembered until the app closes. Push notifications are not '
              'connected yet.',
              style: muted,
            ),
          ],
          const SectionHeader('Security'),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (phone != null)
                  KeyValueRow('Signed in as', Formatters.phone(phone)),
                const SizedBox(height: AppSpacing.sm),
                SecondaryButton(
                  label: 'Sign out',
                  icon: Icons.logout_rounded,
                  onPressed: () => confirmSignOut(context, ref),
                ),
              ],
            ),
          ),
          const SectionHeader('Help'),
          SoftCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.support_agent_rounded),
              title: const Text('Help and support'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(Routes.support),
            ),
          ),
          const SectionHeader('Privacy and safety'),
          SoftCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.block_rounded),
              title: const Text('Blocked customers'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(Routes.blockedCustomers),
            ),
          ),
          const SectionHeader('Legal'),
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (icon, label, route) in const [
                  (
                    Icons.privacy_tip_outlined,
                    'Privacy policy',
                    Routes.privacy,
                  ),
                  (
                    Icons.description_outlined,
                    'Terms and conditions',
                    Routes.terms,
                  ),
                ])
                  ListTile(
                    leading: Icon(icon),
                    title: Text(label),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(route),
                  ),
              ],
            ),
          ),
          const SectionHeader('Account'),
          SoftCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(
                Icons.delete_forever_outlined,
                color: AppColors.danger,
              ),
              title: const Text(
                'Delete account',
                style: TextStyle(color: AppColors.danger),
              ),
              subtitle: const Text('Permanently removes your merchant account'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(Routes.deleteAccount),
            ),
          ),
          if (!live) ...[
            const SectionHeader('Sample data scenarios'),
            Text(
              'For reviewing screen states. Switching between some scenarios '
              'resets sample edits.',
              style: muted,
            ),
            const SizedBox(height: AppSpacing.sm),
            SoftCard(
              padding: EdgeInsets.zero,
              child: RadioGroup<SampleScenario>(
                groupValue: ref.watch(scenarioProvider),
                onChanged: (picked) {
                  if (picked == null) return;
                  ref.read(scenarioProvider.notifier).select(picked);
                  ref.read(dataRevisionProvider.notifier).bump();
                  showMessage(context, 'Scenario: ${picked.label}');
                },
                child: Column(
                  children: [
                    for (final s in SampleScenario.values)
                      RadioListTile(
                        value: s,
                        title: Text(s.label),
                        subtitle: Text(s.description),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          Text(
            live ? 'MGO Merchant 1.0.0' : 'MGO Merchant 1.0.0 (sample build)',
            textAlign: TextAlign.center,
            style: muted,
          ),
        ],
      ),
    );
  }
}
