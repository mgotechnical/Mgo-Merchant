import 'money.dart';

/// Wire values match the backend Prisma enums.
enum MetalType {
  gold('GOLD', 'Gold'),
  silver('SILVER', 'Silver'),
  diamond('DIAMOND', 'Diamond'),
  platinum('PLATINUM', 'Platinum');

  const MetalType(this.wire, this.label);
  final String wire;
  final String label;
}

/// Backend `ProductStatus`.
enum ListingStatus {
  draft('DRAFT', 'Draft'),
  pending('PENDING', 'Pending review'),
  approved('APPROVED', 'Active'),
  rejected('REJECTED', 'Rejected'),
  shelved('SHELVED', 'Paused'),
  hold('HOLD', 'Booked'),
  sold('SOLD', 'Sold'),
  hidden('HIDDEN', 'Hidden by MGO'),
  unknown('', 'Unknown');

  const ListingStatus(this.wire, this.label);
  final String wire;
  final String label;

  static ListingStatus fromWire(String value) => values.firstWhere(
    (s) => s.wire == value,
    orElse: () => ListingStatus.unknown,
  );

  /// Whether the listing has ever been visible to customers.
  bool get canHaveEngagement =>
      this == approved ||
      this == shelved ||
      this == hold ||
      this == sold ||
      this == hidden;
}

/// Editable listing fields. Names follow the backend request body.
enum ListingField {
  productName('productName', 'Product name'),
  productDescription('productDescription', 'Description'),
  purity('purity', 'Purity'),
  weight('weight', 'Weight (grams)'),
  condition('condition', 'Condition'),
  color('color', 'Colour'),
  ageValue('ageValue', 'Age'),
  ageUnit('ageUnit', 'Age unit'),
  diamondType('diamondType', 'Diamond type'),
  shape('shape', 'Shape'),
  clarity('clarity', 'Clarity'),
  carat('carat', 'Carat'),
  numberOfDiamonds('numberOfDiamonds', 'Number of diamonds'),
  ornamentPrice('ornamentPrice', 'Ornament price'),
  stoneCost('stoneCost', 'Stone cost'),
  makingCharges('makingCharges', 'Making charges'),
  wastageCharges('wastageCharges', 'Wastage (%)'),
  gstCharges('gstCharges', 'GST amount'),
  overallCost('overallCost', 'Overall cost'),
  expectedSellingPrice('expectedSellingPrice', 'Selling price'),
  exchangeType('exchangeType', 'Exchange for'),
  // Used with live-rate pricing, where the server works out the price.
  gradeId('metal1GradeId', 'Grade'),
  secondGradeId('metal2GradeId', 'Second metal grade'),
  secondQuantity('metal2Qty', 'Second metal quantity'),
  diamondMakingCharges('diamondMakingCharges', 'Diamond making charges'),
  wastagePercent('wastagePercent', 'Wastage (%)'),
  gstPercent('gstPercent', 'GST (%)'),
  extraAmount('extraAmount', 'Extra amount'),
  latitude('latitude', 'Latitude'),
  longitude('longitude', 'Longitude');

  const ListingField(this.wire, this.label);
  final String wire;
  final String label;
}

enum JewelleryKind { ring, necklace, bangle, earring, coin }

/// A listing photo. Sample listings use painted artwork instead of real photos.
sealed class ImageRef {
  const ImageRef();
}

class SampleImage extends ImageRef {
  const SampleImage(this.kind, this.metal, [this.variant = 0]);
  final JewelleryKind kind;
  final MetalType metal;
  final int variant;
}

class FileImageRef extends ImageRef {
  const FileImageRef(this.path, this.sizeBytes);
  final String path;
  final int sizeBytes;
}

class NetworkImageRef extends ImageRef {
  const NetworkImageRef(this.url, {this.remotePath});
  final String url;

  /// How the server refers to this photo when it is kept in a save.
  final String? remotePath;
}

/// What the merchant typed. Text is kept raw so nothing is lost after a
/// validation error; typed getters parse on demand.
class ListingContent {
  const ListingContent({
    this.metal,
    this.categoryId,
    this.subcategoryId,
    this.values = const {},
    this.hasHallmark = false,
    this.openForExchange = false,
    this.images = const [],
  });

  final MetalType? metal;
  final String? categoryId;
  final String? subcategoryId;
  final Map<ListingField, String> values;
  final bool hasHallmark;
  final bool openForExchange;

  /// First image is the cover.
  final List<ImageRef> images;

  String value(ListingField field) => values[field]?.trim() ?? '';

  /// Loose diamonds are weighed in carats when priced from a grade.
  String get weightUnit =>
      metal == MetalType.diamond && value(ListingField.gradeId).isNotEmpty
      ? 'ct'
      : 'g';

  /// The gold in the piece, in milligrams, which merchant plans limit. Loose
  /// diamonds carry it as their second metal; silver and platinum have none.
  int get goldMilligrams {
    final field = switch (metal) {
      MetalType.gold => ListingField.weight,
      MetalType.diamond when value(ListingField.secondGradeId).isNotEmpty =>
        ListingField.secondQuantity,
      _ => null,
    };
    if (field == null) return 0;
    return Weight.tryParse(value(field))?.milligrams ?? 0;
  }

  ListingContent withValue(ListingField field, String value) =>
      copyWith(values: {...values, field: value});

  /// Changing metal clears the category and metal-specific fields.
  ListingContent withMetal(MetalType next) {
    if (next == metal) return this;
    final kept = Map.of(values)
      ..remove(ListingField.purity)
      ..remove(ListingField.diamondType)
      ..remove(ListingField.shape)
      ..remove(ListingField.clarity)
      ..remove(ListingField.carat)
      ..remove(ListingField.numberOfDiamonds)
      ..remove(ListingField.gradeId)
      ..remove(ListingField.secondGradeId)
      ..remove(ListingField.secondQuantity)
      ..remove(ListingField.diamondMakingCharges);
    return ListingContent(
      metal: next,
      values: kept,
      hasHallmark: hasHallmark,
      openForExchange: openForExchange,
      images: images,
    );
  }

  ListingContent withCategory(String id) => ListingContent(
    metal: metal,
    categoryId: id,
    subcategoryId: id == categoryId ? subcategoryId : null,
    values: values,
    hasHallmark: hasHallmark,
    openForExchange: openForExchange,
    images: images,
  );

  ListingContent copyWith({
    String? subcategoryId,
    Map<ListingField, String>? values,
    bool? hasHallmark,
    bool? openForExchange,
    List<ImageRef>? images,
  }) => ListingContent(
    metal: metal,
    categoryId: categoryId,
    subcategoryId: subcategoryId ?? this.subcategoryId,
    values: values ?? this.values,
    hasHallmark: hasHallmark ?? this.hasHallmark,
    openForExchange: openForExchange ?? this.openForExchange,
    images: images ?? this.images,
  );

  /// Equality of the user-visible content, used for unsaved-change prompts.
  bool sameAs(ListingContent other) {
    if (metal != other.metal ||
        categoryId != other.categoryId ||
        subcategoryId != other.subcategoryId ||
        hasHallmark != other.hasHallmark ||
        openForExchange != other.openForExchange ||
        images.length != other.images.length) {
      return false;
    }
    for (var i = 0; i < images.length; i++) {
      if (!identical(images[i], other.images[i])) return false;
    }
    return ListingField.values.every((f) => value(f) == other.value(f));
  }
}

class Listing {
  const Listing({
    required this.id,
    required this.code,
    required this.status,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.publishedAt,
    this.adminNote,
    this.hasBookingHistory = false,
    this.version = 0,
  });

  /// The server's edit counter; a save based on an older one is refused.
  final int version;

  final String id;

  /// Human readable listing ID shown to the merchant.
  final String code;
  final ListingStatus status;
  final ListingContent content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? publishedAt;

  /// Moderation feedback from MGO.
  final String? adminNote;
  final bool hasBookingHistory;

  String get productName {
    final name = content.value(ListingField.productName);
    return name.isEmpty ? 'Untitled listing' : name;
  }

  Money? get expectedSellingPrice =>
      Money.tryParse(content.value(ListingField.expectedSellingPrice));

  Weight? get weight => Weight.tryParse(content.value(ListingField.weight));

  String get purity => content.value(ListingField.purity);

  ImageRef? get cover => content.images.isEmpty ? null : content.images.first;

  Listing copyWith({
    ListingStatus? status,
    ListingContent? content,
    DateTime? updatedAt,
    DateTime? publishedAt,
    String? adminNote,
    bool clearAdminNote = false,
  }) => Listing(
    id: id,
    code: code,
    status: status ?? this.status,
    content: content ?? this.content,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    publishedAt: publishedAt ?? this.publishedAt,
    adminNote: clearAdminNote ? null : adminNote ?? this.adminNote,
    hasBookingHistory: hasBookingHistory,
    version: version,
  );
}
