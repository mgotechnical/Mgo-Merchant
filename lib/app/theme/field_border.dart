import 'package:flutter/material.dart';

/// A rounded outline whose label floats inside the box, above the value, instead
/// of cutting through the top edge.
class FieldBorder extends OutlineInputBorder {
  const FieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => FieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  /// The label is inside, so the edge is never broken for it.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);

  FieldBorder _between(FieldBorder a, FieldBorder b, double t) => FieldBorder(
    borderSide: BorderSide.lerp(a.borderSide, b.borderSide, t),
    borderRadius: BorderRadius.lerp(a.borderRadius, b.borderRadius, t)!,
  );

  // Without these, the focus animation would turn into a plain outline.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is FieldBorder ? _between(a, this, t) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is FieldBorder ? _between(this, b, t) : super.lerpTo(b, t);
}
