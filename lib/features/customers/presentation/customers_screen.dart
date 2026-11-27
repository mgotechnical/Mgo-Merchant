import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/crm.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/states.dart';
import '../../dashboard/providers/dashboard_providers.dart';
import '../../listings/presentation/listings_screen.dart' show SearchField;
import '../providers/customer_providers.dart';
import 'crm_widgets.dart';

class CustomerTab extends Notifier<bool> {
  /// True shows the customer book, false the enquiries.
  @override
  bool build() => false;

  void select(bool book) => state = book;
}

final customerTabProvider = NotifierProvider<CustomerTab, bool>(
  CustomerTab.new,
);

class CustomersScreen extends ConsumerWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(customerTabProvider);
    final config = ref.watch(appConfigProvider).value;
    return Scaffold(
      floatingActionButton: book
          ? FloatingActionButton.extended(
              heroTag: 'add-customer',
              onPressed: () => context.push(Routes.newCustomer),
              icon: const Icon(Icons.person_add_alt_rounded),
              label: const Text('Add customer'),
            )
          : null,
      body: HeroLayout(
        title: 'Customers',
        header: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: Column(
              children: [
                SegmentedPills<bool>(
                  onDark: true,
                  selected: book,
                  onSelected: ref.read(customerTabProvider.notifier).select,
                  items: const [
                    ChoiceItem(false, 'Enquiries'),
                    ChoiceItem(true, 'Customer book'),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                book
                    ? SearchField(
                        key: const ValueKey('search-book'),
                        hint: 'Name, number or city',
                        value: ref.watch(customerQueryProvider).search,
                        onChanged: ref
                            .read(customerQueryProvider.notifier)
                            .search,
                      )
                    : SearchField(
                        key: const ValueKey('search-enquiries'),
                        hint: 'Name, number or listing',
                        value: ref.watch(enquiryQueryProvider).search,
                        onChanged: ref
                            .read(enquiryQueryProvider.notifier)
                            .search,
                      ),
              ],
            ),
          ),
        ],
        body: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: config == null
              ? const SkeletonList()
              : book
              ? _CustomerBook(config: config)
              : _Enquiries(config: config),
        ),
      ),
    );
  }
}

class _Enquiries extends ConsumerWidget {
  const _Enquiries({required this.config});

  final AppConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(enquiryQueryProvider);
    final state = ref.watch(enquiryListProvider);
    final counts = ref.watch(enquiryCountsProvider).value;
    final controller = ref.read(enquiryQueryProvider.notifier);
    final now = ref.watch(clockProvider).nowUtc();
    final due = (ref.watch(followUpsProvider).value ?? const <FollowUp>[])
        .where((f) => f.due.difference(now).inHours < 24)
        .toList();
    return Column(
      children: [
        ChipSelector<String?>(
          scroll: true,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          selected: query.status,
          onSelected: controller.status,
          items: [
            const ChoiceItem(null, 'All'),
            for (final s in config.enquiryStatuses)
              ChoiceItem(
                s.id,
                counts == null ? s.label : '${s.label} ${counts[s.id] ?? 0}',
              ),
          ],
        ),
        Expanded(
          child: PagedListView(
            state: state,
            onRefresh: ref.read(enquiryListProvider.notifier).refresh,
            onLoadMore: ref.read(enquiryListProvider.notifier).loadMore,
            header: due.isEmpty || query.isFiltered
                ? null
                : Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      AppSpacing.xs,
                      AppSpacing.page,
                      0,
                    ),
                    child: NoticeCard(
                      tone: Tone.pending,
                      title:
                          '${due.length} '
                          '${due.length == 1 ? 'follow-up is' : 'follow-ups are'} due',
                      message: due.map((f) => f.name).join(', '),
                      action: 'Open the first',
                      onAction: () => context.push(
                        due.first.kind == FollowUpKind.enquiry
                            ? Routes.enquiry(due.first.id)
                            : Routes.customer(due.first.id),
                      ),
                    ),
                  ),
            empty: query.isFiltered
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No matching enquiries',
                    actionLabel: 'Clear filters',
                    onAction: controller.clear,
                  )
                : const EmptyState(
                    icon: Icons.mark_chat_unread_outlined,
                    title: 'No enquiries yet',
                    message:
                        'When a customer contacts you about a listing, it '
                        'appears here.',
                  ),
            itemBuilder: (context, enquiry, _) => EnquiryCard(
              enquiry: enquiry,
              status: config.enquiryStatus(enquiry.status),
              now: now,
              onTap: () => context.push(Routes.enquiry(enquiry.id)),
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomerBook extends ConsumerWidget {
  const _CustomerBook({required this.config});

  final AppConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(customerQueryProvider);
    final state = ref.watch(customerListProvider);
    final controller = ref.read(customerQueryProvider.notifier);
    final now = ref.watch(clockProvider).nowUtc();
    return Column(
      children: [
        ChipSelector<String>(
          scroll: true,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          selected: query.withFollowUpOnly ? '#follow-up' : query.tag ?? '',
          onSelected: (value) => switch (value) {
            '' => controller.tag(null),
            '#follow-up' => controller.followUpsOnly(),
            _ => controller.tag(value),
          },
          items: [
            const ChoiceItem('', 'All'),
            const ChoiceItem('#follow-up', 'Follow-up'),
            for (final tag in config.customerTags) ChoiceItem(tag, tag),
          ],
        ),
        Expanded(
          child: PagedListView(
            state: state,
            onRefresh: ref.read(customerListProvider.notifier).refresh,
            onLoadMore: ref.read(customerListProvider.notifier).loadMore,
            empty: query.isFiltered
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No matching customers',
                    actionLabel: 'Clear filters',
                    onAction: controller.clear,
                  )
                : EmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'Your customer book is empty',
                    message: 'Add walk-ins and save people who enquire.',
                    actionLabel: 'Add customer',
                    onAction: () => context.push(Routes.newCustomer),
                  ),
            itemBuilder: (context, customer, _) =>
                _CustomerCard(customer: customer, now: now),
          ),
        ),
      ],
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer, required this.now});

  final Customer customer;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      onTap: () => context.push(Routes.customer(customer.id)),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InitialsAvatar(customer.name),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(customer.name, style: text.titleSmall),
                Text(
                  [
                    Formatters.maskedPhone(customer.phone),
                    if (customer.city.isNotEmpty) customer.city,
                    customer.source,
                  ].join(' · '),
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
                if (customer.tags.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final tag in customer.tags)
                        StatusBadge(tag, Tone.neutral),
                    ],
                  ),
                ],
                if (customer.followUp != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  FollowUpLine(due: customer.followUp!, now: now),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}
