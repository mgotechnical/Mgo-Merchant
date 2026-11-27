import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/models/listing.dart';

/// MGO artwork standing in for product photos in sample data.
class SamplePhoto extends StatelessWidget {
  const SamplePhoto(this.image, {super.key});

  final SampleImage image;

  String get _asset {
    final name = switch (image.kind) {
      JewelleryKind.ring => 'ring',
      JewelleryKind.necklace =>
        image.metal == MetalType.gold ? 'necklace_gold' : 'necklace_diamond',
      JewelleryKind.bangle => 'bangle',
      JewelleryKind.earring => 'earrings',
      JewelleryKind.coin => 'coins',
    };
    return 'assets/images/samples/$name.jpg';
  }

  /// Removes the gold cast for white metals.
  static ColorFilter _desaturate(double keep, double blue) {
    const r = 0.2126, g = 0.7152, b = 0.0722;
    final drop = 1 - keep;
    return ColorFilter.matrix([
      drop * r + keep, drop * g, drop * b, 0, 0, //
      drop * r, drop * g + keep, drop * b, 0, 0, //
      drop * r, drop * g, drop * b + keep, 0, blue, //
      0, 0, 0, 1, 0,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // Later photos of the same piece are shown closer up.
    final (zoom, focus) = switch (image.variant) {
      1 => (1.45, Alignment.center),
      2 => (1.25, Alignment.bottomRight),
      _ => (1.0, Alignment.center),
    };
    Widget photo = Transform.scale(
      scale: zoom,
      alignment: focus,
      child: Image.asset(_asset, fit: BoxFit.cover, gaplessPlayback: true),
    );
    photo = switch (image.metal) {
      MetalType.silver => ColorFiltered(
        colorFilter: _desaturate(0.12, 4),
        child: photo,
      ),
      MetalType.platinum => ColorFiltered(
        colorFilter: _desaturate(0.22, 10),
        child: photo,
      ),
      _ => photo,
    };
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(child: photo),
          if (constraints.maxWidth > 220)
            const Positioned(
              left: 14,
              bottom: 40,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xCC011F18),
                  borderRadius: BorderRadius.all(Radius.circular(6)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  child: Text(
                    'Sample photo',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Any listing photo, whatever its source.
class ListingImage extends StatelessWidget {
  const ListingImage(
    this.image, {
    super.key,
    this.width,
    this.height,
    this.radius = 16,
    this.semanticLabel,
  });

  final ImageRef? image;
  final double? width;
  final double? height;
  final double radius;
  final String? semanticLabel;

  static const _placeholder = ColoredBox(
    color: Color(0xFFEDEBE3),
    child: Center(child: Icon(Icons.image_outlined, color: Color(0xFF5F6C67))),
  );

  @override
  Widget build(BuildContext context) {
    final content = switch (image) {
      final SampleImage sample => SamplePhoto(sample),
      final FileImageRef file => Image.file(
        File(file.path),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder,
      ),
      final NetworkImageRef network => Image.network(
        network.url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder,
      ),
      null => _placeholder,
    };
    return Semantics(
      image: true,
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(width: width, height: height, child: content),
      ),
    );
  }
}
