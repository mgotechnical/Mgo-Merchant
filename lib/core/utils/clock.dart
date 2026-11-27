/// Injectable time source so date rules can be tested.
class Clock {
  const Clock();

  DateTime nowUtc() => DateTime.now().toUtc();
}

class FixedClock extends Clock {
  const FixedClock(this.instant);

  final DateTime instant;

  @override
  DateTime nowUtc() => instant.toUtc();
}

/// The merchant's reporting timezone.
///
/// "Wall" times and calendar dates are held in UTC-flagged [DateTime]s so that
/// the device timezone never shifts a day boundary.
class MerchantTime {
  const MerchantTime(this.offset);

  /// India Standard Time, the proposed default until the backend supplies it.
  static const ist = MerchantTime(Duration(hours: 5, minutes: 30));

  final Duration offset;

  DateTime toWall(DateTime utc) => utc.toUtc().add(offset);

  DateTime toUtc(DateTime wall) => DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
  ).subtract(offset);

  DateTime dateOf(DateTime utc) {
    final wall = toWall(utc);
    return DateTime.utc(wall.year, wall.month, wall.day);
  }

  DateTime today(Clock clock) => dateOf(clock.nowUtc());
}

DateTime dateOnly(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);
