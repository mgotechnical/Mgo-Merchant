import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/store_rules.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/tone.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../data/providers/repository_providers.dart';
import '../../auth/providers/session_controller.dart';
import '../../subscription/presentation/plan_list.dart';
import '../../subscription/providers/billing_controller.dart';

/// Permanently deletes a merchant account, or a registration that is not yet one.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  var _deleting = false;
  var _done = false;
  String? _error;

  Future<void> _delete(String what) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete $what?',
      message: 'This is permanent and cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
      if (mounted) setState(() => _done = true);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(sessionProvider).session?.isActive ?? false;
    final what = active ? 'your account' : 'your registration';
    final title = active ? 'Delete account' : 'Delete my registration';
    final removed = active
        ? const [
            'Your business profile, logo and shop location',
            'Your listings are taken down',
            'Your customer book, notes and follow-ups',
            'Customer details in your enquiries',
            'Your sign-in and notifications',
            'Your identity documents, unless your account has transaction '
                'history',
          ]
        : const [
            'The business details you sent',
            'The documents you uploaded',
            'Your sign-in for this number',
          ];
    return PopScope(
      canPop: !_deleting && !_done,
      child: Scaffold(
        appBar: _done ? null : HubAppBar(title: title),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: _done
                ? [
                    NoticeCard(
                      tone: Tone.success,
                      title: active
                          ? 'Your account has been deleted'
                          : 'Your registration has been deleted',
                      message: 'You are now signed out.',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    PrimaryButton(
                      label: 'Done',
                      onPressed: ref
                          .read(sessionProvider.notifier)
                          .finishDeletion,
                    ),
                  ]
                : [
                    const SectionHeader('What is removed'),
                    SoftCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final item in removed)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text('•  $item'),
                            ),
                        ],
                      ),
                    ),
                    if (active) ...[
                      const SectionHeader('Before you delete'),
                      const SoftCard(
                        child: Text(
                          'Complete or cancel any open reservations and refund '
                          'requests first. Records that the law requires MGO to '
                          'keep, such as transactions, are retained.',
                        ),
                      ),
                    ],
                    if (active && !StoreRules.subscriptionsRemoved)
                      const _SubscriptionWarning(),
                    const SizedBox(height: AppSpacing.xl),
                    if (_error != null) ...[
                      NoticeCard(tone: Tone.danger, title: _error!),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    PrimaryButton(
                      label: title,
                      busy: _deleting,
                      onPressed: () => _delete(what),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

/// Deleting an account does not stop a store from charging for a subscription.
class _SubscriptionWarning extends ConsumerWidget {
  const _SubscriptionWarning();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final renewing = ref.watch(billingProvider).value?.renewing;
    if (renewing == null) return const SizedBox.shrink();
    final store = ref.watch(planStoreProvider);
    final here = soldHere(renewing.source, store.kind);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: NoticeCard(
        tone: Tone.danger,
        title: 'Cancel your subscription first',
        message:
            'Deleting your account does not cancel it, and you would still be '
            'charged.${here ? '' : ' Cancel it where you bought it.'}',
        action: here ? 'Manage subscription' : null,
        onAction: here
            ? () => openStoreSubscriptions(context, store.manageUrl)
            : null,
      ),
    );
  }
}
