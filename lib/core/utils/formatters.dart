import 'package:intl/intl.dart';

import '../models/money.dart';
import 'clock.dart';

/// Indian locale formatting. Timestamps are shown in the merchant timezone.
abstract final class Formatters {
  static const _zone = MerchantTime.ist;

  static final _rupees = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );
  static final _rupeesPaise = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );
  static final _count = NumberFormat.decimalPattern('en_IN');

  static String money(Money? value) {
    if (value == null) return '—';
    final format = value.paise % 100 == 0 ? _rupees : _rupeesPaise;
    return format.format(value.paise / 100);
  }

  static String count(int value) => _count.format(value);

  /// Short form for tight spaces: 950, 12.4k, 3.1L.
  static String compact(int value) {
    String trim(double v) =>
        v.toStringAsFixed(v >= 100 ? 0 : 1).replaceFirst(RegExp(r'\.0$'), '');
    if (value < 1000) return '$value';
    if (value < 100000) return '${trim(value / 1000)}k';
    return '${trim(value / 100000)}L';
  }

  static String weight(Weight? value) =>
      value == null ? '—' : '${value.toDecimalString()} g';

  static String percent(double? value) =>
      value == null ? '—' : '${value.toStringAsFixed(1)}%';

  /// For calendar dates (already in the merchant timezone).
  static String day(DateTime date) => DateFormat('d MMM yyyy').format(date);

  static String dayShort(DateTime date) => DateFormat('d MMM').format(date);

  static String month(DateTime date) => DateFormat('MMM').format(date);

  static String weekdayLong(DateTime date) =>
      DateFormat('EEE, d MMM yyyy').format(date);

  /// For UTC instants.
  static String date(DateTime utc) => day(_zone.toWall(utc));

  static String dateTime(DateTime utc) =>
      DateFormat('d MMM yyyy, h:mm a').format(_zone.toWall(utc));

  static String time(DateTime utc) =>
      DateFormat('h:mm a').format(_zone.toWall(utc));

  static String relative(DateTime utc, DateTime nowUtc) {
    final diff = nowUtc.difference(utc);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    final days = _zone.dateOf(nowUtc).difference(_zone.dateOf(utc)).inDays;
    if (days == 0) return '${diff.inHours} h ago';
    if (days == 1) return 'Yesterday';
    if (days < 7) return '$days days ago';
    return date(utc);
  }

  /// "Today", "Tomorrow", "Overdue by 2 days" for follow-ups.
  static String due(DateTime utc, DateTime nowUtc) {
    final days = _zone.dateOf(utc).difference(_zone.dateOf(nowUtc)).inDays;
    if (days == 0) return 'Today, ${time(utc)}';
    if (days == 1) return 'Tomorrow, ${time(utc)}';
    if (days == -1) return 'Overdue by 1 day';
    if (days < -1) return 'Overdue by ${-days} days';
    return dateTime(utc);
  }

  /// "+91 90000 00001".
  static String phone(String digits) => digits.length == 10
      ? '+91 ${digits.substring(0, 5)} ${digits.substring(5)}'
      : digits;

  /// Keeps the last four digits only.
  static String maskedPhone(String digits) => digits.length < 4
      ? '••••'
      : '+91 ••••• •${digits.substring(digits.length - 4)}';

  static String initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        // Words such as "(Sample)" or "&" give no initial.
        .where((p) => p.startsWith(RegExp(r'[\p{L}\p{N}]', unicode: true)))
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.substring(0, 1);
    final last = parts.length > 1 ? parts.last.substring(0, 1) : '';
    return '$first$last'.toUpperCase();
  }
}

/// How much gold one listing may have on a plan.
String goldLimitLabel(double? maxG) {
  if (maxG == null) return 'Gold items of any weight';
  final grams = maxG == maxG.roundToDouble() ? '${maxG.round()}' : '$maxG';
  return 'Gold items up to $grams g each';
}
