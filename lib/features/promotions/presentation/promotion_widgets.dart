import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/promotion.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/jewellery.dart';

/// A banner in the 16:9 shape customers see.
class BannerPicture extends StatelessWidget {
  const BannerPicture(this.image, {super.key, this.radius = AppRadius.card});

  final ImageRef? image;
  final double radius;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 9,
    child: ListingImage(
      image,
      radius: radius,
      width: double.infinity,
      semanticLabel: 'Banner picture',
    ),
  );
}

class BannerBadge extends StatelessWidget {
  const BannerBadge(this.status, {super.key});

  final BannerStatus status;

  @override
  Widget build(BuildContext context) => StatusBadge(status.label, status.tone);
}
