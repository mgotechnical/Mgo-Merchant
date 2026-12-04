import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';

/// A sentence followed by links to the two legal documents.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key, this.lead});

  final String? lead;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (lead != null)
        Text(
          lead!,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: () => context.push(Routes.privacy),
            child: const Text('Privacy policy'),
          ),
          TextButton(
            onPressed: () => context.push(Routes.terms),
            child: const Text('Terms and conditions'),
          ),
        ],
      ),
    ],
  );
}
