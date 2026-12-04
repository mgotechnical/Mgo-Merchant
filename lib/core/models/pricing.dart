import 'money.dart';

/// Today's selling rate for one metal grade used in a price.
class RateUsed {
  const RateUsed({
    required this.gradeName,
    required this.rate,
    required this.perCarat,
    required this.date,
  });

  final String gradeName;
  final Money rate;
  final bool perCarat;

  /// The day MGO published the rate.
  final DateTime date;
}

/// The price customers will see, worked out by the server from live rates.
class PricePreview {
  const PricePreview({
    required this.price,
    required this.lines,
    required this.rates,
  });

  final Money price;

  /// Label and amount, in the order they add up. Zero lines are left out.
  final List<(String, Money)> lines;
  final List<RateUsed> rates;
}
