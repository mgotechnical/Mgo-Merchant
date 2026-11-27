/// Parses a non-negative decimal string into an integer scaled by 10^[places]
/// without going through floating point. Returns null for invalid input.
int? parseScaledDecimal(String input, int places) {
  final text = input.replaceAll(',', '').trim();
  if (text.isEmpty) return null;
  final match = RegExp(r'^(\d{1,12})(?:\.(\d*))?$').firstMatch(text);
  if (match == null) return null;
  final fraction = match.group(2) ?? '';
  if (fraction.length > places) return null;
  var scale = 1;
  for (var i = 0; i < places; i++) {
    scale *= 10;
  }
  final whole = int.parse(match.group(1)!);
  final part = places == 0 ? 0 : int.parse(fraction.padRight(places, '0'));
  return whole * scale + part;
}

/// Money in integer paise.
class Money implements Comparable<Money> {
  const Money(this.paise);

  const Money.rupees(int rupees) : paise = rupees * 100;

  static const zero = Money(0);

  final int paise;

  static Money? tryParse(String input) {
    final value = parseScaledDecimal(input, 2);
    return value == null ? null : Money(value);
  }

  /// "1250.50", or "1250" when there are no paise.
  String toDecimalString() {
    final rupees = paise ~/ 100;
    final rest = paise % 100;
    return rest == 0 ? '$rupees' : '$rupees.${rest.toString().padLeft(2, '0')}';
  }

  Money operator +(Money other) => Money(paise + other.paise);

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => 'Money($paise)';
}

/// Weight in integer milligrams (backend `Decimal(10,3)` grams).
class Weight {
  const Weight(this.milligrams);

  final int milligrams;

  static Weight? tryParse(String input) {
    final value = parseScaledDecimal(input, 3);
    return value == null ? null : Weight(value);
  }

  /// Grams with up to three decimals, trailing zeros removed.
  String toDecimalString() {
    final grams = milligrams ~/ 1000;
    final rest = (milligrams % 1000)
        .toString()
        .padLeft(3, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return rest.isEmpty ? '$grams' : '$grams.$rest';
  }

  @override
  bool operator ==(Object other) =>
      other is Weight && other.milligrams == milligrams;

  @override
  int get hashCode => milligrams.hashCode;
}
