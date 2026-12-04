import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/models/tone.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.tone, {super.key});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: tone.foreground),
    ),
  );
}

class ChoiceItem<T> {
  const ChoiceItem(this.value, this.label);
  final T value;
  final String label;
}

/// Rounded single-choice chips: dark when selected.
class ChipSelector<T> extends StatelessWidget {
  const ChipSelector({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.scroll = false,
    this.padding = EdgeInsets.zero,
    this.unselectedColor = AppColors.card,
    this.onDark = false,
  });

  final List<ChoiceItem<T>> items;
  final T? selected;
  final ValueChanged<T> onSelected;

  /// One horizontally scrolling line instead of wrapping.
  final bool scroll;
  final EdgeInsetsGeometry padding;
  final Color unselectedColor;

  /// Placed on the green header.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final item in items)
        _Chip(
          label: item.label,
          selected: item.value == selected,
          color: onDark
              ? Colors.white.withValues(alpha: 0.12)
              : unselectedColor,
          onDark: onDark,
          onTap: () => onSelected(item.value),
        ),
    ];
    if (!scroll) {
      return Padding(
        padding: padding,
        child: Wrap(spacing: AppSpacing.sm, children: chips),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final (index, chip) in chips.indexed) ...[
            if (index > 0) const SizedBox(width: AppSpacing.sm),
            chip,
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final bool onDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(12));
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        // 48 high hit area around a slimmer chip.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: selected ? (onDark ? null : AppColors.royal) : color,
                gradient: selected && onDark ? AppColors.goldGradient : null,
                borderRadius: radius,
                border: selected || onDark
                    ? null
                    : Border.all(color: AppColors.fieldBorder),
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected
                      ? (onDark ? AppColors.royal : AppColors.onDark)
                      : (onDark ? AppColors.onDark : AppColors.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Equal-width pill switcher between a few views.
class SegmentedPills<T> extends StatelessWidget {
  const SegmentedPills({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.onDark = false,
  });

  final List<ChoiceItem<T>> items;
  final bool onDark;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: onDark
          ? Colors.white.withValues(alpha: 0.12)
          : AppColors.fieldFill,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      children: [
        for (final item in items)
          Expanded(
            child: Semantics(
              button: true,
              selected: item.value == selected,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                onTap: () => onSelected(item.value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: item.value == selected
                        ? (onDark ? null : AppColors.royal)
                        : Colors.transparent,
                    gradient: item.value == selected && onDark
                        ? AppColors.goldGradient
                        : null,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    item.label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: item.value == selected
                          ? (onDark ? AppColors.royal : AppColors.onDark)
                          : (onDark ? AppColors.onDark : AppColors.inkMuted),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
