import '../../core/models/money.dart';

// Small readers for server responses.

Map<String, dynamic> asMap(Object? value) =>
    value is Map ? value.cast<String, dynamic>() : <String, dynamic>{};

List<Map<String, dynamic>> asMaps(Object? value) =>
    value is List ? [for (final v in value.whereType<Map>()) asMap(v)] : [];

String str(Object? value) => value?.toString() ?? '';

int intOf(Object? value) => value is num ? value.toInt() : 0;

DateTime? dateOrNull(Object? value) =>
    value == null ? null : DateTime.tryParse('$value')?.toUtc();

DateTime date(Object? value) =>
    dateOrNull(value) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

/// A calendar date such as `2026-11-27`, held as UTC midnight.
DateTime day(Object? value) {
  final parsed = DateTime.parse('$value');
  return DateTime.utc(parsed.year, parsed.month, parsed.day);
}

/// `2026-11-27`.
String dayText(DateTime value) => value.toIso8601String().substring(0, 10);

Money money(Object? value) => Money.tryParse(str(value)) ?? Money.zero;
