import 'package:flutter_riverpod/flutter_riverpod.dart';

class PageResult<T> {
  const PageResult({
    required this.items,
    required this.page,
    required this.total,
    required this.hasMore,
  });

  /// Slices an in-memory list into the requested page.
  factory PageResult.slice(List<T> all, int page, int size) {
    final start = (page - 1) * size;
    final items = start >= all.length
        ? <T>[]
        : all.sublist(start, (start + size).clamp(0, all.length));
    return PageResult(
      items: items,
      page: page,
      total: all.length,
      hasMore: start + items.length < all.length,
    );
  }

  final List<T> items;
  final int page;
  final int total;
  final bool hasMore;
}

class PagedState<T> {
  const PagedState({
    this.items = const [],
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.loadMoreError,
  });

  final List<T> items;
  final int page;
  final int total;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;

  /// First page failure.
  final Object? error;

  /// Later page failure; shown as a retry footer.
  final Object? loadMoreError;
}

/// Paged list with a generation counter so a slow response for an old query can
/// never overwrite newer results.
abstract class PagedController<T> extends Notifier<PagedState<T>> {
  int _generation = 0;

  /// Watch the providers whose changes should reload the list.
  void watchQuery();

  Future<PageResult<T>> fetch(int page);

  @override
  PagedState<T> build() {
    watchQuery();
    final generation = ++_generation;
    Future.microtask(() => _loadFirst(generation));
    return PagedState<T>(isLoading: true);
  }

  bool _isStale(int generation) => !ref.mounted || generation != _generation;

  Future<void> _loadFirst(int generation) async {
    if (_isStale(generation)) return;
    try {
      final result = await fetch(1);
      if (_isStale(generation)) return;
      state = PagedState<T>(
        items: result.items,
        page: result.page,
        total: result.total,
        hasMore: result.hasMore,
      );
    } catch (error) {
      if (_isStale(generation)) return;
      state = PagedState<T>(error: error);
    }
  }

  Future<void> refresh() {
    final generation = ++_generation;
    state = PagedState<T>(
      items: state.items,
      page: state.page,
      total: state.total,
      isLoading: state.items.isEmpty,
    );
    return _loadFirst(generation);
  }

  Future<void> loadMore() async {
    final current = state;
    if (current.isLoading || current.isLoadingMore || !current.hasMore) return;
    final generation = _generation;
    state = PagedState<T>(
      items: current.items,
      page: current.page,
      total: current.total,
      hasMore: true,
      isLoadingMore: true,
    );
    try {
      final result = await fetch(current.page + 1);
      if (_isStale(generation)) return;
      state = PagedState<T>(
        items: [...current.items, ...result.items],
        page: result.page,
        total: result.total,
        hasMore: result.hasMore,
      );
    } catch (error) {
      if (_isStale(generation)) return;
      state = PagedState<T>(
        items: current.items,
        page: current.page,
        total: current.total,
        hasMore: true,
        loadMoreError: error,
      );
    }
  }
}
