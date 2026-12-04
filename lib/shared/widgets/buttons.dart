import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Full-width gold gradient pill. Shows a spinner and ignores taps while
/// [busy].
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final child = busy
        ? Semantics(
            label: '$label, please wait',
            child: const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );
    final filled = enabled || busy;
    final button = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        gradient: filled ? AppColors.goldGradient : null,
        color: filled ? null : AppColors.fieldFill,
        boxShadow: enabled
            ? const [
                BoxShadow(
                  color: Color(0x52C49A25),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
        ),
        child: child,
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Outlined pill for the secondary choice.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: danger ? const Color(0xFFFBE9E7) : AppColors.card,
        foregroundColor: danger ? AppColors.danger : AppColors.ink,
        side: danger ? null : const BorderSide(color: AppColors.fieldBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.onDark = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool onDark;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: badgeCount > 0 ? '$tooltip, $badgeCount unread' : tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: onDark
            ? Colors.white.withValues(alpha: 0.14)
            : AppColors.card,
        foregroundColor: onDark ? AppColors.onDark : AppColors.ink,
      ),
      icon: Icon(icon, size: 22),
    );
    if (badgeCount == 0) return button;
    return Badge.count(
      count: badgeCount,
      backgroundColor: AppColors.danger,
      offset: const Offset(-4, 4),
      child: button,
    );
  }
}

class CircleBackButton extends StatelessWidget {
  const CircleBackButton({super.key, this.onDark = false, this.onPressed});

  final bool onDark;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CircleIconButton(
    icon: Icons.arrow_back_rounded,
    tooltip: 'Back',
    onDark: onDark,
    onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
  );
}
