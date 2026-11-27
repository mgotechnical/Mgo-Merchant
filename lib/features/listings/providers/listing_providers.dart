import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/listing.dart';
import '../../../core/models/reporting.dart';
import '../../../core/paging/paged_controller.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';

class ListingQueryController extends Notifier<ListingQuery> {
  @override
  ListingQuery build() => const ListingQuery();

  void search(String text) => _set(search: text);

  void status(ListingStatus? status) => state = ListingQuery(
    search: state.search,
    status: status,
    metal: state.metal,
    categoryId: state.categoryId,
    createdFrom: state.createdFrom,
    sort: state.sort,
  );

  /// Used by shortcuts: show one status with no other filters.
  void showStatus(ListingStatus status) =>
      state = ListingQuery(status: status, sort: state.sort);

  void sort(ListingSort sort) => _set(sort: sort);

  void filters({MetalType? metal, String? categoryId, DateTime? createdFrom}) =>
      state = ListingQuery(
        search: state.search,
        status: state.status,
        metal: metal,
        categoryId: categoryId,
        createdFrom: createdFrom,
        sort: state.sort,
      );

  void clear() => state = ListingQuery(sort: state.sort);

  void _set({String? search, ListingSort? sort}) => state = ListingQuery(
    search: search ?? state.search,
    status: state.status,
    metal: state.metal,
    categoryId: state.categoryId,
    createdFrom: state.createdFrom,
    sort: sort ?? state.sort,
  );
}

final listingQueryProvider =
    NotifierProvider<ListingQueryController, ListingQuery>(
      ListingQueryController.new,
    );

class ListingListController extends PagedController<ListingPerformance> {
  @override
  void watchQuery() {
    ref
      ..watch(listingQueryProvider)
      ..watch(dataRevisionProvider)
      ..watch(listingRepositoryProvider);
  }

  @override
  Future<PageResult<ListingPerformance>> fetch(int page) => ref
      .read(listingRepositoryProvider)
      .fetchPage(ref.read(listingQueryProvider), page);
}

final listingListProvider =
    NotifierProvider<ListingListController, PagedState<ListingPerformance>>(
      ListingListController.new,
    );

final listingDetailProvider = FutureProvider.autoDispose
    .family<ListingDetail, String>((ref, id) {
      ref.watch(dataRevisionProvider);
      return ref.watch(listingRepositoryProvider).getById(id);
    });
