import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/crm.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/customer_providers.dart';
import 'contact_actions.dart';

class EnquiryDetailScreen extends ConsumerStatefulWidget {
  const EnquiryDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<EnquiryDetailScreen> createState() =>
      _EnquiryDetailScreenState();
}

class _EnquiryDetailScreenState extends ConsumerState<EnquiryDetailScreen> {
  var _busy = false;

  Future<void> _change(
    Future<Object?> Function(EnquiryRepository repository) action,
    String done,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action(ref.read(enquiryRepositoryProvider));
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) showMessage(context, done);
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveTo(EnquiryStatusDef status) async {
    final note = await askForNote(
      context,
      title: 'Mark as ${status.label}?',
      confirmLabel: 'Update status',
      allowEmpty: true,
    );
    if (note == null) return;
    await _change(
      (r) => r.updateStatus(widget.id, status.id, note: note),
      'Status updated to ${status.label}.',
    );
  }

  Future<void> _block(Enquiry enquiry) async {
    if (_busy) return;
    final confirmed = await confirmAction(
      context,
      title: 'Block ${enquiry.customerName}?',
      message:
          'You will no longer see their enquiries or be notified about them. '
          'MGO is told so it can review. You can unblock them in Settings.',
      confirmLabel: 'Block',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(enquiryRepositoryProvider).blockSender(enquiry.id);
      if (!mounted) return;
      showMessage(context, '${enquiry.customerName} is blocked.');
      // Leave first: this enquiry is no longer there to reload.
      final revision = ref.read(dataRevisionProvider.notifier);
      context.canPop() ? context.pop() : context.go(Routes.customers);
      revision.bump();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(enquiryProvider(widget.id));
    final config = ref.watch(appConfigProvider).value;
    return Scaffold(
      appBar: const HubAppBar(title: 'Enquiry'),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(enquiryProvider(widget.id)),
        builder: (enquiry) =>
            config == null ? const SkeletonList() : _body(enquiry, config),
      ),
    );
  }

  Widget _body(Enquiry enquiry, AppConfig config) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    final now = ref.watch(clockProvider).nowUtc();
    final status = config.enquiryStatus(enquiry.status);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        SoftCard(
          child: Column(
            children: [
              Row(
                children: [
                  InitialsAvatar(enquiry.customerName, radius: 28),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(enquiry.customerName, style: text.titleLarge),
                        Text(Formatters.maskedPhone(enquiry.phone)),
                        Text(
                          '${enquiry.method.label} · '
                          '${Formatters.dateTime(enquiry.createdAt)}',
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ContactButtons(phone: enquiry.phone, isSample: enquiry.isSample),
            ],
          ),
        ),
        if (enquiry.listingId != null) ...[
          const SectionHeader('About this listing'),
          SoftCard(
            onTap: () => context.push(Routes.listing(enquiry.listingId!)),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                ListingImage(enquiry.listingImage, width: 56, height: 56),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    enquiry.listingName ?? 'Listing',
                    style: text.titleSmall,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ],
        if (enquiry.message != null) ...[
          const SectionHeader('Message'),
          SoftCard(child: Text(enquiry.message!, style: text.bodyLarge)),
        ],
        const SectionHeader('Status'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusBadge(status.label, status.tone),
              if (status.next.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Move to', style: muted),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final id in status.next)
                      ActionChip(
                        backgroundColor: AppColors.fieldFill,
                        side: BorderSide.none,
                        label: Text(config.enquiryStatus(id).label),
                        onPressed: _busy
                            ? null
                            : () => _moveTo(config.enquiryStatus(id)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SectionHeader('Follow-up'),
        FollowUpCard(
          followUp: enquiry.followUp,
          now: now,
          onSet: _busy
              ? null
              : () async {
                  final at = await pickFollowUp(
                    context,
                    ref,
                    current: enquiry.followUp,
                  );
                  if (at == null || !mounted) return;
                  await _change(
                    (r) => r.setFollowUp(enquiry.id, at),
                    'Follow-up scheduled.',
                  );
                },
          onClear: _busy
              ? null
              : () => _change(
                  (r) => r.setFollowUp(enquiry.id, null),
                  'Follow-up marked done.',
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (enquiry.customerId == null)
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _change(
                    (r) => r.saveToCustomerBook(enquiry.id),
                    'Saved to your customer book.',
                  ),
            icon: const Icon(Icons.person_add_alt_rounded),
            label: const Text('Save to customer book'),
          )
        else
          OutlinedButton.icon(
            onPressed: () => context.push(Routes.customer(enquiry.customerId!)),
            icon: const Icon(Icons.person_outline_rounded),
            label: const Text('View customer'),
          ),
        SectionHeader(
          'History',
          action: 'Add note',
          onAction: _busy
              ? null
              : () async {
                  final note = await askForNote(context, title: 'Add note');
                  if (note == null) return;
                  await _change(
                    (r) => r.addNote(enquiry.id, note),
                    'Note added.',
                  );
                },
        ),
        SoftCard(
          child: Column(
            children: [
              for (final event in enquiry.history.reversed)
                _HistoryRow(event: event, config: config),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton.icon(
          onPressed: () =>
              context.push(Routes.supportAbout('Report enquiry ${enquiry.id}')),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Report this enquiry'),
        ),
        // A deleted account has no number left to block.
        if (enquiry.phone.isNotEmpty)
          TextButton.icon(
            onPressed: _busy ? null : () => _block(enquiry),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.block_rounded),
            label: const Text('Block this customer'),
          ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.event, required this.config});

  final EnquiryEvent event;
  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final to = event.toStatus;
    final from = event.fromStatus;
    final title = to == null
        ? 'Note'
        : from == null
        ? 'Enquiry received'
        : '${config.enquiryStatus(from).label} → '
              '${config.enquiryStatus(to).label}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Icon(Icons.circle, size: 10, color: AppColors.gold),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall),
                  if (event.note != null) Text(event.note!),
                  Text(
                    '${event.actor} · ${Formatters.dateTime(event.at)}',
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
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
