import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';

/// Fades and lifts its child into place once. Later items in a list start a
/// little later. Does nothing when the system turns animations off.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = index.clamp(0, 6) * 60;
    final total = 360 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 18),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Shows a figure in place. A later change eases from the previous figure,
/// so opening or refreshing a screen does not count up from zero again.
class CountUp extends StatefulWidget {
  const CountUp(this.value, {super.key, this.style});

  final int value;
  final TextStyle? style;

  @override
  State<CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<CountUp> {
  late int _from;

  @override
  void initState() {
    super.initState();
    _from = widget.value;
  }

  @override
  void didUpdateWidget(CountUp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) _from = oldWidget.value;
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final from = reduce ? widget.value : _from;
    final base = widget.style ?? DefaultTextStyle.of(context).style;
    final style = base.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: Formatters.count(widget.value),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: from.toDouble(), end: widget.value.toDouble()),
        duration: from == widget.value
            ? Duration.zero
            : const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) =>
            Text(Formatters.count(v.round()), style: style, maxLines: 1),
      ),
    );
  }
}
