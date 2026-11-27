import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/merchant.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../providers/session_controller.dart';

class AccountStatusScreen extends ConsumerStatefulWidget {
  const AccountStatusScreen({super.key});

  @override
  ConsumerState<AccountStatusScreen> createState() =>
      _AccountStatusScreenState();
}

class _AccountStatusScreenState extends ConsumerState<AccountStatusScreen> {
  var _checking = false;

  Future<void> _checkAgain() async {
    setState(() => _checking = true);
    try {
      await ref.read(sessionProvider.notifier).refresh();
      if (mounted) showMessage(context, 'Status is up to date.');
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider.select((s) => s.session));
    if (session == null) return const Scaffold();
    final status = session.accountStatus;
    final text = Theme.of(context).textTheme;
    final (icon, title) = switch (status) {
      AccountStatus.registered => (
        Icons.person_add_alt_1_rounded,
        'Not a merchant yet',
      ),
      AccountStatus.pendingApproval => (
        Icons.hourglass_top_rounded,
        'Approval in progress',
      ),
      AccountStatus.suspended => (
        Icons.pause_circle_outline_rounded,
        'Account suspended',
      ),
      AccountStatus.rejected => (
        Icons.assignment_late_outlined,
        'Application not approved',
      ),
      AccountStatus.deactivated => (
        Icons.no_accounts_outlined,
        'Account deactivated',
      ),
      AccountStatus.active => (Icons.check_circle_outline_rounded, 'Active'),
    };
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - AppSpacing.xl * 2,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: SampleDataBadge()),
                  const SizedBox(height: AppSpacing.xl),
                  Center(
                    child: CircleAvatar(
                      radius: 48,
                      backgroundColor: AppColors.royal,
                      child: Icon(icon, size: 44, color: AppColors.goldLight),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(child: StatusBadge(status.label, status.tone)),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    session.statusReason ?? '',
                    textAlign: TextAlign.center,
                    style: text.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    Formatters.phone(session.phone),
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  if (status == AccountStatus.registered)
                    PrimaryButton(
                      label: 'Request merchant access',
                      onPressed: () async {
                        final router = GoRouter.of(context);
                        await ref.read(sessionProvider.notifier).signOut();
                        router.go(Routes.register);
                      },
                    )
                  else if (status != AccountStatus.deactivated)
                    PrimaryButton(
                      label: 'Check status again',
                      busy: _checking,
                      onPressed: _checkAgain,
                    ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton(
                    onPressed: () => context.push(Routes.support),
                    child: const Text('Contact support'),
                  ),
                  TextButton(
                    onPressed: ref.read(sessionProvider.notifier).signOut,
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
