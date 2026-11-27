import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/errors/app_exception.dart';
import '../../core/paging/paged_controller.dart';
import 'effects.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(compact ? 12 : 22),
              decoration: BoxDecoration(
                gradient: AppColors.goldGradient,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.goldTint, width: 6),
              ),
              child: Icon(
                icon,
                size: compact ? 24 : 36,
                color: AppColors.royal,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: compact ? text.titleSmall : text.titleMedium,
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.error,
    required this.onRetry,
    this.compact = false,
  });

  final Object error;
  final VoidCallback onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    final kind = error is AppException ? error.kind : AppErrorKind.unknown;
    final missing = kind == AppErrorKind.notFound;
    return EmptyState(
      compact: compact,
      icon: switch (kind) {
        AppErrorKind.network => Icons.wifi_off_rounded,
        AppErrorKind.notFound => Icons.search_off_rounded,
        _ => Icons.cloud_off_rounded,
      },
      title: switch (kind) {
        AppErrorKind.network => 'You’re offline',
        AppErrorKind.notFound => 'Not found',
        _ => 'Couldn’t load',
      },
      message: errorMessage(error),
      actionLabel: missing ? null : 'Try again',
      onAction: onRetry,
    );
  }
}

/// Pulsing placeholder. Still when the system disables animations.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.radius = 12,
  });

  final double height;
  final double width;
  final double radius;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, _) => Container(
      height: widget.height,
      width: widget.width,
      decoration: BoxDecoration(
        color: Color.lerp(
          const Color(0xFFE9E7DF),
          const Color(0xFFF3F2EC),
          _controller.value,
        ),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    ),
  );
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.count = 4,
    this.itemHeight = 96,
    this.padding = const EdgeInsets.all(AppSpacing.page),
  });

  final int count;
  final double itemHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: ShimmerBox(height: itemHeight, radius: AppRadius.card),
            ),
        ],
      ),
    ),
  );
}

/// Loading, error and data for one independently loaded section.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.builder,
    this.loading,
    this.compact = false,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;
  final Widget? loading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Keep showing data while it refreshes; show the skeleton when retrying
    // after a failure.
    if (value.isLoading && (value.hasError || !value.hasValue)) {
      return loading ??
          (compact
              ? const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.sm),
                  child: ShimmerBox(height: 110, radius: AppRadius.card),
                )
              : const SkeletonList());
    }
    if (value.hasError) {
      return ErrorState(
        error: value.error!,
        onRetry: onRetry,
        compact: compact,
      );
    }
    return builder(value.requireValue);
  }
}

class PagedListView<T> extends StatelessWidget {
  const PagedListView({
    super.key,
    required this.state,
    required this.itemBuilder,
    required this.onRefresh,
    required this.onLoadMore,
    required this.empty,
    this.header,
    this.columns = 1,
  });

  final PagedState<T> state;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final Future<void> Function() onRefresh;
  final VoidCallback onLoadMore;
  final Widget empty;
  final Widget? header;

  /// Items per row; rows take their natural height.
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = (state.items.length / columns).ceil();
    Widget item(BuildContext context, int index) => Reveal(
      index: index,
      child: itemBuilder(context, state.items[index], index),
    );
    if (state.isLoading) return const SkeletonList(count: 5);
    final hasItems = state.items.isNotEmpty;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          if (header != null) SliverToBoxAdapter(child: header),
          if (state.error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorState(error: state.error!, onRetry: onRefresh),
            )
          else if (!hasItems)
            SliverFillRemaining(hasScrollBody: false, child: empty)
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                96,
              ),
              sliver: SliverList.builder(
                itemCount: rows + (state.hasMore ? 1 : 0),
                itemBuilder: (context, row) {
                  if (row < rows) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: columns == 1
                          ? item(context, row)
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var c = 0; c < columns; c++) ...[
                                  if (c > 0)
                                    const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child:
                                        row * columns + c < state.items.length
                                        ? item(context, row * columns + c)
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ],
                            ),
                    );
                  }
                  if (state.loadMoreError != null) {
                    return Column(
                      children: [
                        Text(errorMessage(state.loadMoreError!)),
                        TextButton(
                          onPressed: onLoadMore,
                          child: const Text('Load more again'),
                        ),
                      ],
                    );
                  }
                  return _LoadMore(
                    key: ValueKey(state.items.length),
                    onVisible: onLoadMore,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Requests the next page once it scrolls into build range.
class _LoadMore extends StatefulWidget {
  const _LoadMore({super.key, required this.onVisible});

  final VoidCallback onVisible;

  @override
  State<_LoadMore> createState() => _LoadMoreState();
}

class _LoadMoreState extends State<_LoadMore> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onVisible();
    });
  }

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.lg),
    child: Center(child: CircularProgressIndicator()),
  );
}
