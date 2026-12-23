import 'money.dart';

/// One metal grade with MGO's rate and, when set, the merchant's own.
class MetalRateEntry {
  const MetalRateEntry({
    required this.gradeId,
    required this.metalName,
    required this.gradeName,
    required this.perCarat,
    required this.globalRate,
    required this.customRate,
    required this.useCustom,
  });

  final String gradeId;
  final String metalName;
  final String gradeName;
  final bool perCarat;

  /// MGO's rate today; null until the admin has published one.
  final Money? globalRate;

  /// The merchant's own rate; kept even while switched off.
  final Money? customRate;

  /// True when [customRate] is the rate in use.
  final bool useCustom;

  String get unit => perCarat ? 'ct' : 'g';

  /// The rate that prices this merchant's listings.
  Money? get effectiveRate =>
      useCustom && customRate != null ? customRate : globalRate;
}
