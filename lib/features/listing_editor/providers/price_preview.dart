import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/listing.dart';
import '../../../core/models/pricing.dart';
import '../../../data/providers/repository_providers.dart';

/// Identifies a price by the values that change it, so typing a name does not
/// ask the server again.
class PriceKey {
  const PriceKey._(this.content, this._signature);

  /// Null until there is enough to price.
  static PriceKey? of(ListingContent content) {
    if (content.metal == null ||
        content.categoryId == null ||
        content.value(ListingField.gradeId).isEmpty ||
        content.value(ListingField.weight).isEmpty) {
      return null;
    }
    const priced = [
      ListingField.gradeId,
      ListingField.weight,
      ListingField.secondGradeId,
      ListingField.secondQuantity,
      ListingField.stoneCost,
      ListingField.makingCharges,
      ListingField.diamondMakingCharges,
      ListingField.wastagePercent,
      ListingField.gstPercent,
      ListingField.extraAmount,
    ];
    return PriceKey._(
      content,
      [
        content.metal!.name,
        content.categoryId,
        for (final field in priced) content.value(field),
      ].join('|'),
    );
  }

  final ListingContent content;
  final String _signature;

  @override
  bool operator ==(Object other) =>
      other is PriceKey && other._signature == _signature;

  @override
  int get hashCode => _signature.hashCode;
}

/// How long typing must pause before the price is asked for.
const priceDelay = Duration(milliseconds: 500);

final pricePreviewProvider = FutureProvider.autoDispose
    .family<PricePreview?, PriceKey>((ref, key) async {
      final repository = ref.watch(listingRepositoryProvider);
      await Future<void>.delayed(priceDelay);
      // Replaced by newer input while waiting.
      if (!ref.mounted) return null;
      return repository.previewPrice(key.content);
    });
