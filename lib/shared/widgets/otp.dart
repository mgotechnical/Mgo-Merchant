import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

class OtpBoxes extends StatelessWidget {
  const OtpBoxes({
    super.key,
    required this.code,
    this.length = 6,
    this.hasError = false,
  });

  final String code;
  final int length;
  final bool hasError;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Verification code, ${code.length} of $length digits entered',
    child: ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < length; i++)
            Flexible(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 52),
                height: 58,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: hasError
                        ? AppColors.danger
                        : i == code.length
                        ? AppColors.royal
                        : AppColors.hairline,
                    width: i == code.length || hasError ? 1.5 : 1,
                  ),
                ),
                child: FittedBox(
                  child: Text(
                    i < code.length ? code[i] : '–',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: i < code.length
                          ? AppColors.ink
                          : AppColors.inkHint,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// On-screen digits in a soft panel.
class NumericKeypad extends StatelessWidget {
  const NumericKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    Widget key(String digit) => _Key(
      label: digit,
      onTap: () => onDigit(digit),
      child: Text(digit, style: Theme.of(context).textTheme.headlineSmall),
    );
    final rows = [
      [key('1'), key('2'), key('3')],
      [key('4'), key('5'), key('6')],
      [key('7'), key('8'), key('9')],
      [
        const SizedBox.shrink(),
        key('0'),
        _Key(
          label: 'Delete digit',
          flat: true,
          onTap: onBackspace,
          child: const Icon(Icons.backspace_outlined),
        ),
      ],
    ];
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          for (final row in rows)
            Row(
              children: [
                for (final child in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: SizedBox(height: 52, child: child),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.onTap,
    required this.child,
    this.flat = false,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool flat;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: flat ? Colors.transparent : AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        splashColor: AppColors.goldTint,
        highlightColor: AppColors.goldTint,
        onTap: onTap,
        child: Center(child: FittedBox(child: child)),
      ),
    ),
  );
}
