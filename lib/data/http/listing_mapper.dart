import '../../core/models/listing.dart';
import '../../core/models/reporting.dart';
import 'http_config_repository.dart';
import 'json.dart';

/// Server names of the editable values, in both directions.
const _fields = [
  ListingField.productName,
  ListingField.productDescription,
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
  ListingField.diamondType,
  ListingField.numberOfDiamonds,
  ListingField.condition,
  ListingField.color,
  ListingField.ageValue,
  ListingField.ageUnit,
];

MetricTotals parseTotals(Object? value) {
  final data = asMap(value);
  return MetricTotals(
    views: intOf(data['views']),
    touches: intOf(data['touches']),
    contacts: intOf(data['contacts']),
  );
}

Listing parseListing(
  Map<String, dynamic> data,
  String Function(String path) mediaUrl,
) {
  final content = asMap(data['content']);
  final values = <ListingField, String>{
    for (final field in [
      ..._fields,
      ListingField.purity,
      ListingField.latitude,
      ListingField.longitude,
    ])
      if (str(content[field.wire]).isNotEmpty) field: str(content[field.wire]),
    // The server's price; the app never sends it back.
    if (data['price'] != null)
      ListingField.expectedSellingPrice: str(data['price']),
  };
  return Listing(
    id: str(data['id']),
    code: str(data['code']),
    status: ListingStatus.fromWire(str(data['status'])),
    version: intOf(data['contentVersion']),
    createdAt: date(data['createdAt']),
    updatedAt: date(data['updatedAt']),
    publishedAt: dateOrNull(data['publishedAt']),
    adminNote: data['adminNote'] as String?,
    hasBookingHistory: data['hasBookingHistory'] == true,
    content: ListingContent(
      metal: metalFromWire(content['metalType']),
      categoryId: content['categoryId'] as String?,
      subcategoryId: content['subcategoryId'] as String?,
      values: values,
      hasHallmark: content['hasHallmark'] == true,
      images: [
        for (final path in content['images'] as List? ?? const [])
          NetworkImageRef(mediaUrl(str(path)), remotePath: str(path)),
      ],
    ),
  );
}

/// What a save or price preview sends. Totals are never included.
Map<String, dynamic> listingPayload(
  ListingContent content,
  (double, double)? location,
) {
  final diamond = content.metal == MetalType.diamond;
  final values = <String, dynamic>{
    for (final field in _fields)
      if (content.value(field).isNotEmpty)
        field.wire: content.value(field).replaceAll(',', ''),
  };
  // Text may contain commas; only numbers are cleaned.
  for (final field in [
    ListingField.productName,
    ListingField.productDescription,
    ListingField.color,
  ]) {
    if (values.containsKey(field.wire)) {
      values[field.wire] = content.value(field);
    }
  }
  if (!diamond) {
    values
      ..remove(ListingField.diamondType.wire)
      ..remove(ListingField.numberOfDiamonds.wire);
  }
  // A quantity without a grade means nothing.
  if (content.value(ListingField.secondGradeId).isEmpty) {
    values.remove(ListingField.secondQuantity.wire);
  }
  final latitude =
      location?.$1 ?? double.tryParse(content.value(ListingField.latitude));
  final longitude =
      location?.$2 ?? double.tryParse(content.value(ListingField.longitude));
  return {
    ...values,
    'metalType': content.metal?.wire,
    'categoryId': content.categoryId,
    'subcategoryId': content.subcategoryId,
    'hasHallmark': content.hasHallmark,
    'latitude': latitude,
    'longitude': longitude,
  };
}
