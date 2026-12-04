import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/crm.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/customer_providers.dart';

class BlockedCustomersScreen extends ConsumerStatefulWidget {
  const BlockedCustomersScreen({super.key});

  @override
  ConsumerState<BlockedCustomersScreen> createState() =>
      _BlockedCustomersScreenState();
}

class _BlockedCustomersScreenState
    extends ConsumerState<BlockedCustomersScreen> {
  var _busy = false;

  Future<void> _unblock(BlockedCustomer customer) async {
    if (_busy) return;
    final confirmed = await confirmAction(
      context,
      title: 'Unblock ${customer.name}?',
      message: 'Their enquiries will show again, and you will be notified.',
      confirmLabel: 'Unblock customer',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(enquiryRepositoryProvider).unblock(customer.id);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) showMessage(context, '${customer.name} is unblocked.');
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    return Scaffold(
      appBar: const HubAppBar(title: 'Blocked customers'),
      body: AsyncView(
        value: ref.watch(blockedCustomersProvider),
        onRetry: () => ref.invalidate(blockedCustomersProvider),
        builder: (customers) => ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            if (customers.isEmpty)
              const SoftCard(child: Text('You have not blocked anyone.'))
            else
              for (final customer in customers)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: SoftCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(customer.name, style: text.titleSmall),
                              Text(Formatters.maskedPhone(customer.phone)),
                              Text(
                                'Blocked ${Formatters.dateTime(customer.blockedAt)}',
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _unblock(customer),
                          child: const Text('Unblock'),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
