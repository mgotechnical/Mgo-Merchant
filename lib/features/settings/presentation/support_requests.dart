import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/support.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/states.dart';
import '../providers/support_providers.dart';

/// "Your requests" on the help screen; nothing until one has been sent.
class SupportRequestList extends ConsumerWidget {
  const SupportRequestList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(supportRequestsProvider);
    if (requests.value?.isEmpty ?? false) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Your requests'),
        AsyncView(
          value: requests,
          compact: true,
          onRetry: () => ref.invalidate(supportRequestsProvider),
          builder: (requests) => Column(
            children: [
              for (final request in requests)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _RequestCard(request),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard(this.request);

  final SupportRequest request;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    return SoftCard(
      onTap: () => context.push(Routes.supportRequest(request.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(request.subject, style: text.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(Formatters.date(request.createdAt), style: muted),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusBadge(request.status.label, request.status.tone),
              Text(
                request.replySummary,
                style: request.replies.isEmpty
                    ? muted
                    : text.labelLarge?.copyWith(color: AppColors.royal),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One request and what MGO answered.
class SupportRequestScreen extends ConsumerWidget {
  const SupportRequestScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    return Scaffold(
      appBar: const HubAppBar(title: 'Support request'),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(supportRequestProvider(id).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            AsyncView(
              value: ref.watch(supportRequestProvider(id)),
              compact: true,
              onRetry: () => ref.invalidate(supportRequestProvider(id)),
              builder: (request) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(request.subject, style: text.titleMedium),
                        const SizedBox(height: AppSpacing.sm),
                        StatusBadge(request.status.label, request.status.tone),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          '${request.reference} · '
                          '${Formatters.dateTime(request.createdAt)}',
                          style: muted,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(request.message),
                      ],
                    ),
                  ),
                  const SectionHeader('Replies from MGO'),
                  if (request.replies.isEmpty)
                    Text(
                      'No reply yet. MGO’s answer will appear here.',
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  for (final reply in request.replies)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: SoftCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SelectableText(reply.message),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              Formatters.dateTime(reply.sentAt),
                              style: muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
