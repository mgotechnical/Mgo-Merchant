import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/listing.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/listing_widgets.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../dashboard/providers/dashboard_providers.dart';
import '../providers/listing_providers.dart';

/// A search box that reports changes after a short pause.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String hint;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _controller = TextEditingController(text: widget.value);
  Timer? _debounce;

  @override
  void didUpdateWidget(SearchField old) {
    super.didUpdateWidget(old);
    // Cleared from outside.
    if (widget.value != old.value && widget.value != _controller.text) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => widget.onChanged(text),
    );
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    onChanged: _changed,
    textInputAction: TextInputAction.search,
    onTapOutside: (_) => FocusScope.of(context).unfocus(),
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: const Icon(Icons.search_rounded),
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      suffixIcon: _controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear search',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _debounce?.cancel();
                setState(_controller.clear);
                widget.onChanged('');
              },
            ),
    ),
  );
}

/// Photo grid (default) or compact list.
class CatalogueLayout extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
}

final catalogueGridProvider = NotifierProvider<CatalogueLayout, bool>(
  CatalogueLayout.new,
);

class ListingsScreen extends ConsumerWidget {
  const ListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(listingQueryProvider);
    final state = ref.watch(listingListProvider);
    final config = ref.watch(appConfigProvider).value;
    final counts = ref.watch(listingCountsProvider).value;
    final controller = ref.read(listingQueryProvider.notifier);
    final total = counts?.values.fold(0, (a, b) => a + b);
    final grid = ref.watch(catalogueGridProvider);
    // Two columns need room; large text and narrow phones get one.
    final columns =
        grid &&
            MediaQuery.sizeOf(context).width >= 340 &&
            MediaQuery.textScalerOf(context).scale(10) <= 13
        ? 2
        : 1;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-listing',
        onPressed: () => context.push(Routes.newListing),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add listing'),
      ),
      body: HeroLayout(
        title: 'Listings',
        actions: [
          CircleIconButton(
            onDark: true,
            icon: grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
            tooltip: grid ? 'Show as list' : 'Show as grid',
            onPressed: ref.read(catalogueGridProvider.notifier).toggle,
          ),
          const SizedBox(width: AppSpacing.sm),
          CircleIconButton(
            onDark: true,
            icon: Icons.tune_rounded,
            tooltip: query.extraFilterCount == 0
                ? 'Filters'
                : 'Filters, ${query.extraFilterCount} applied',
            badgeCount: query.extraFilterCount,
            onPressed: config == null
                ? null
                : () => _showFilters(context, ref, config),
          ),
        ],
        header: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: SearchField(
              hint: 'Name, ID, purity or category',
              value: query.search,
              onChanged: controller.search,
            ),
          ),
        ],
        body: Column(
          children: [
            if (config != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: ChipSelector<ListingStatus?>(
                  scroll: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  selected: query.status,
                  onSelected: controller.status,
                  items: [
                    for (final tab in config.listingTabs)
                      ChoiceItem(
                        tab.status,
                        counts == null
                            ? tab.label
                            : '${tab.label} ${tab.status == null ? total : counts[tab.status] ?? 0}',
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      state.isLoading || state.error != null
                          ? ''
                          : '${state.total} '
                                '${state.total == 1 ? 'listing' : 'listings'}'
                                '${query.extraFilterCount > 0 ? ' · filtered' : ''}',
                    ),
                  ),
                  DropdownPill(
                    label: query.sort.label,
                    icon: Icons.swap_vert_rounded,
                    semanticsLabel: 'Sort: ${query.sort.label}',
                    onTap: () async {
                      final picked = await pickOption(
                        context,
                        title: 'Sort listings',
                        selected: query.sort,
                        options: [
                          for (final s in ListingSort.values)
                            ChoiceItem(s, s.label),
                        ],
                      );
                      if (picked != null) controller.sort(picked.value);
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: PagedListView(
                state: state,
                onRefresh: ref.read(listingListProvider.notifier).refresh,
                onLoadMore: ref.read(listingListProvider.notifier).loadMore,
                empty: query.isFiltered
                    ? EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No matching listings',
                        message: 'Try a different search or filter.',
                        actionLabel: 'Clear filters',
                        onAction: controller.clear,
                      )
                    : EmptyState(
                        icon: Icons.diamond_outlined,
                        title: 'No listings yet',
                        message: 'Your catalogue appears here.',
                        actionLabel: 'Add your first listing',
                        onAction: () => context.push(Routes.newListing),
                      ),
                columns: columns,
                itemBuilder: (context, row, _) {
                  final listing = row.listing;
                  final category =
                      config?.categoryName(listing.content.categoryId) ?? '';
                  final totals = listing.status.canHaveEngagement
                      ? row.totals
                      : null;
                  void open() => context.push(Routes.listing(listing.id));
                  return grid
                      ? ListingGridCard(
                          listing: listing,
                          subtitle: [
                            if (listing.purity.isNotEmpty) listing.purity,
                            category,
                          ].join(' · '),
                          totals: totals,
                          onTap: open,
                        )
                      : ListingCard(
                          listing: listing,
                          subtitle:
                              '${listing.code} · $category'
                              '${listing.purity.isEmpty ? '' : ' · ${listing.purity}'}',
                          totals: totals,
                          onTap: open,
                        );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showFilters(
    BuildContext context,
    WidgetRef ref,
    AppConfig config,
  ) {
    final query = ref.read(listingQueryProvider);
    final today = config.reports.zone.today(ref.read(clockProvider));
    var metal = query.metal;
    var category = query.categoryId;
    var since = query.createdFrom == null
        ? 0
        : today.difference(query.createdFrom!).inDays;
    return showHubSheet<void>(
      context,
      title: 'Filter listings',
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final heading = Theme.of(context).textTheme.titleSmall;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Metal', style: heading),
              ChipSelector<MetalType?>(
                unselectedColor: const Color(0xFFF1F0EA),
                selected: metal,
                onSelected: (value) => setState(() {
                  metal = value;
                  category = null;
                }),
                items: [
                  const ChoiceItem(null, 'All'),
                  for (final m in MetalType.values) ChoiceItem(m, m.label),
                ],
              ),
              if (metal != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Category', style: heading),
                ChipSelector<String?>(
                  unselectedColor: const Color(0xFFF1F0EA),
                  selected: category,
                  onSelected: (value) => setState(() => category = value),
                  items: [
                    const ChoiceItem(null, 'All'),
                    for (final c in config.categoriesFor(metal))
                      ChoiceItem(c.id, c.name),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Text('Created', style: heading),
              ChipSelector<int>(
                unselectedColor: const Color(0xFFF1F0EA),
                selected: since,
                onSelected: (value) => setState(() => since = value),
                items: const [
                  ChoiceItem(0, 'Any time'),
                  ChoiceItem(7, 'Last 7 days'),
                  ChoiceItem(30, 'Last 30 days'),
                  ChoiceItem(90, 'Last 90 days'),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'Show listings',
                onPressed: () {
                  ref
                      .read(listingQueryProvider.notifier)
                      .filters(
                        metal: metal,
                        categoryId: category,
                        createdFrom: since == 0
                            ? null
                            : today.subtract(Duration(days: since)),
                      );
                  Navigator.pop(context);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    metal = null;
                    category = null;
                    since = 0;
                  }),
                  child: const Text('Reset'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
