import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/crm.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/metrics.dart';

IconData contactIcon(ContactMethod method) => switch (method) {
  ContactMethod.call => Icons.call_outlined,
  ContactMethod.whatsapp => Icons.chat_outlined,
  ContactMethod.form => Icons.description_outlined,
  ContactMethod.chat => Icons.forum_outlined,
};

class EnquiryCard extends StatelessWidget {
  const EnquiryCard({
    super.key,
    required this.enquiry,
    required this.status,
    required this.now,
    required this.onTap,
  });

  final Enquiry enquiry;
  final EnquiryStatusDef status;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    final followUp = enquiry.followUp;
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InitialsAvatar(enquiry.customerName),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(enquiry.customerName, style: text.titleSmall),
                    ),
                    Text(
                      Formatters.relative(enquiry.createdAt, now),
                      style: muted,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  enquiry.listingName ?? 'General enquiry',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(status.label, status.tone),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          contactIcon(enquiry.method),
                          size: 14,
                          color: AppColors.inkMuted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${enquiry.method.label} · '
                            '${Formatters.maskedPhone(enquiry.phone)}',
                            style: muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (followUp != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  FollowUpLine(due: followUp, now: now),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Due time with a warning when it has passed.
class FollowUpLine extends StatelessWidget {
  const FollowUpLine({super.key, required this.due, required this.now});

  final DateTime due;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final late = due.isBefore(now);
    final color = late ? AppColors.danger : AppColors.goldInk;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          late ? Icons.warning_amber_rounded : Icons.alarm_rounded,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            'Follow up: ${Formatters.due(due, now)}',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
