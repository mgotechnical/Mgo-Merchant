import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/crm.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/customer_providers.dart';
import 'contact_actions.dart';
import 'crm_widgets.dart';

class CustomerDetailScreen extends ConsumerStatefulWidget {
  const CustomerDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<CustomerDetailScreen> createState() =>
      _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends ConsumerState<CustomerDetailScreen> {
  var _busy = false;
  var _deleted = false;

  Future<void> _change(
    Future<Object?> Function(CustomerRepository repository) action,
    String done,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action(ref.read(customerRepositoryProvider));
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) showMessage(context, done);
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Customer customer) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete ${customer.name}?',
      message:
          'Their details and notes are removed from your customer book. '
          'Enquiries stay in the enquiry list.',
      confirmLabel: 'Delete customer',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final revision = ref.read(dataRevisionProvider.notifier);
    try {
      await ref.read(customerRepositoryProvider).delete(customer.id);
      if (!mounted) return;
      setState(() => _deleted = true);
      showMessage(context, 'Customer deleted.');
      context.pop();
      revision.bump();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_deleted) return const Scaffold();
    final value = ref.watch(customerProvider(widget.id));
    final config = ref.watch(appConfigProvider).value;
    return Scaffold(
      appBar: HubAppBar(
        title: 'Customer',
        actions: [
          if (value.hasValue && !value.hasError)
            IconButton(
              tooltip: 'Edit customer',
              onPressed: () => context.push(Routes.editCustomer(widget.id)),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(customerProvider(widget.id)),
        builder: (customer) =>
            config == null ? const SkeletonList() : _body(customer, config),
      ),
    );
  }

  Widget _body(Customer customer, AppConfig config) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    final now = ref.watch(clockProvider).nowUtc();
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        SoftCard(
          child: Column(
            children: [
              InitialsAvatar(customer.name, radius: 36),
              const SizedBox(height: AppSpacing.md),
              Text(
                customer.name,
                textAlign: TextAlign.center,
                style: text.titleLarge,
              ),
              Text(Formatters.phone(customer.phone)),
              if (customer.tags.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final tag in customer.tags)
                      StatusBadge(tag, Tone.neutral),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              ContactButtons(
                phone: customer.phone,
                isSample: customer.isSample,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SoftCard(
          child: Column(
            children: [
              if (customer.email.isNotEmpty)
                KeyValueRow('Email', customer.email),
              if (customer.city.isNotEmpty) KeyValueRow('City', customer.city),
              KeyValueRow('Source', customer.source),
              KeyValueRow('Added', Formatters.date(customer.createdAt)),
            ],
          ),
        ),
        const SectionHeader('Follow-up'),
        FollowUpCard(
          followUp: customer.followUp,
          now: now,
          onSet: _busy
              ? null
              : () async {
                  final at = await pickFollowUp(
                    context,
                    ref,
                    current: customer.followUp,
                  );
                  if (at == null || !mounted) return;
                  await _change(
                    (r) => r.setFollowUp(customer.id, at),
                    'Follow-up scheduled.',
                  );
                },
          onClear: _busy
              ? null
              : () => _change(
                  (r) => r.setFollowUp(customer.id, null),
                  'Follow-up marked done.',
                ),
        ),
        SectionHeader(
          'Notes',
          action: 'Add note',
          onAction: _busy
              ? null
              : () async {
                  final note = await askForNote(context, title: 'Add note');
                  if (note == null) return;
                  await _change(
                    (r) => r.addNote(customer.id, note),
                    'Note added.',
                  );
                },
        ),
        SoftCard(
          child: customer.notes.isEmpty
              ? const Text('No notes yet.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final note in customer.notes)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(note.text),
                            Text(Formatters.dateTime(note.at), style: muted),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SectionHeader('Enquiries'),
        AsyncView(
          value: ref.watch(customerEnquiriesProvider(customer.id)),
          compact: true,
          onRetry: () => ref.invalidate(customerEnquiriesProvider(customer.id)),
          builder: (rows) => rows.isEmpty
              ? const SoftCard(child: Text('No enquiries from this number.'))
              : Column(
                  children: [
                    for (final enquiry in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: EnquiryCard(
                          enquiry: enquiry,
                          status: config.enquiryStatus(enquiry.status),
                          now: now,
                          onTap: () => context.push(Routes.enquiry(enquiry.id)),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.xl),
        SecondaryButton(
          label: 'Delete customer',
          icon: Icons.delete_outline_rounded,
          danger: true,
          onPressed: _busy ? null : () => _delete(customer),
        ),
      ],
    );
  }
}
