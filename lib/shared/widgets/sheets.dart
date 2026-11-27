import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import 'buttons.dart';
import 'chips.dart';

/// Bottom sheet with a title; grows with the keyboard and scrolls.
Future<T?> showHubSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext context) builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            const SizedBox(height: AppSpacing.md),
            builder(context),
          ],
        ),
      ),
    ),
  ),
);

/// States the consequence before a change is made. True when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final confirmed = await showHubSheet<bool>(
    context,
    title: title,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(message, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.xl),
        if (destructive)
          SecondaryButton(
            label: confirmLabel,
            danger: true,
            onPressed: () => Navigator.pop(context, true),
          )
        else
          PrimaryButton(
            label: confirmLabel,
            onPressed: () => Navigator.pop(context, true),
          ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Single choice from a list. Returns null when dismissed.
Future<ChoiceItem<T>?> pickOption<T>(
  BuildContext context, {
  required String title,
  required List<ChoiceItem<T>> options,
  T? selected,
}) => showHubSheet<ChoiceItem<T>>(
  context,
  title: title,
  builder: (context) => Column(
    children: [
      for (final option in options)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(option.label),
          trailing: option.value == selected
              ? const Icon(Icons.check_rounded, color: AppColors.royal)
              : null,
          selected: option.value == selected,
          onTap: () => Navigator.pop(context, option),
        ),
    ],
  ),
);

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Compact pill that opens a list of choices, like the chart period selector.
class DropdownPill extends StatelessWidget {
  const DropdownPill({
    super.key,
    required this.label,
    required this.onTap,
    this.onDark = false,
    this.icon,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback onTap;
  final bool onDark;
  final IconData? icon;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final foreground = onDark ? AppColors.onDark : AppColors.ink;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              decoration: BoxDecoration(
                color: onDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : AppColors.card,
                borderRadius: radius,
                border: onDark ? null : Border.all(color: AppColors.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: foreground),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: foreground,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
