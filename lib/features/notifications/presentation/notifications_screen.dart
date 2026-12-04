import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/account.dart';
import '../../../core/paging/paged_controller.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../dashboard/providers/dashboard_providers.dart';

class NotificationListController extends PagedController<AppNotification> {
  @override
  void watchQuery() {
    ref
      ..watch(dataRevisionProvider)
      ..watch(notificationRepositoryProvider);
  }

  @override
  Future<PageResult<AppNotification>> fetch(int page) =>
      ref.read(notificationRepositoryProvider).fetchPage(page);
}

final notificationListProvider =
    NotifierProvider.autoDispose<
      NotificationListController,
      PagedState<AppNotification>
    >(NotificationListController.new);

IconData _icon(NotificationType type) => switch (type) {
  NotificationType.enquiry => Icons.mark_chat_unread_outlined,
  NotificationType.listingSubmitted => Icons.send_outlined,
  NotificationType.listingApproved => Icons.check_circle_outline_rounded,
  NotificationType.listingRejected => Icons.assignment_late_outlined,
  NotificationType.listingAttention => Icons.diamond_outlined,
  NotificationType.performance => Icons.insights_rounded,
  NotificationType.subscription => Icons.workspace_premium_outlined,
  NotificationType.security => Icons.shield_outlined,
  NotificationType.general => Icons.notifications_none_rounded,
};

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    AppNotification notification,
  ) async {
    final router = GoRouter.of(context);
    final revision = ref.read(dataRevisionProvider.notifier);
    if (!notification.isRead) {
      try {
        await ref
            .read(notificationRepositoryProvider)
            .markRead(notification.id);
        revision.bump();
      } catch (error) {
        if (context.mounted) showMessage(context, errorMessage(error));
      }
    }
    if (notification.route != null) router.push(notification.route!);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationListProvider);
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final now = ref.watch(clockProvider).nowUtc();
    const zone = MerchantTime.ist;
    final today = zone.dateOf(now);

    String dayLabel(DateTime utc) {
      final days = today.difference(zone.dateOf(utc)).inDays;
      if (days == 0) return 'Today';
      if (days == 1) return 'Yesterday';
      return Formatters.date(utc);
    }

    return Scaffold(
      appBar: HubAppBar(
        title: 'Notifications',
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            onPressed: unread == 0
                ? null
                : () async {
                    final revision = ref.read(dataRevisionProvider.notifier);
                    try {
                      await ref
                          .read(notificationRepositoryProvider)
                          .markAllRead();
                      revision.bump();
                    } catch (error) {
                      if (context.mounted) {
                        showMessage(context, errorMessage(error));
                      }
                    }
                  },
            icon: const Icon(Icons.done_all_rounded),
          ),
        ],
      ),
      body: PagedListView(
        state: state,
        onRefresh: ref.read(notificationListProvider.notifier).refresh,
        onLoadMore: ref.read(notificationListProvider.notifier).loadMore,
        empty: const EmptyState(
          icon: Icons.notifications_none_rounded,
          title: 'No notifications',
          message: 'Enquiries and listing updates will show here.',
        ),
        itemBuilder: (context, item, index) {
          final label = dayLabel(item.createdAt);
          final newDay =
              index == 0 || dayLabel(state.items[index - 1].createdAt) != label;
          final text = Theme.of(context).textTheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (newDay)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Semantics(
                    header: true,
                    child: Text(label, style: text.titleSmall),
                  ),
                ),
              SoftCard(
                onTap: () => _open(context, ref, item),
                color: item.isRead ? AppColors.card : const Color(0xFFFDF8E8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.goldTint,
                      child: Icon(_icon(item.type), color: AppColors.royal),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: item.isRead
                                ? text.bodyLarge
                                : text.titleMedium,
                          ),
                          Text(item.body),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.relative(item.createdAt, now),
                            style: text.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!item.isRead)
                      const Icon(
                        Icons.circle,
                        size: 10,
                        color: AppColors.danger,
                        semanticLabel: 'Unread',
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
