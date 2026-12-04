import 'listing.dart';
import 'money.dart';
import 'tone.dart';

/// Where a paid banner is shown.
enum BannerReach {
  local('LOCAL', 'Local area'),
  state('STATE', 'State'),
  india('INDIA', 'All India');

  const BannerReach(this.wire, this.label);
  final String wire;
  final String label;
}

enum BannerStatus {
  draft('Draft', Tone.neutral),
  pending('In review', Tone.pending),
  approved('Pay to start', Tone.pending),
  rejected('Not approved', Tone.danger),
  scheduled('Scheduled', Tone.booked),
  live('Live', Tone.success),
  ended('Finished', Tone.sold),
  stopped('Stopped', Tone.danger),
  refunded('Refunded', Tone.neutral),
  expired('Expired', Tone.neutral),
  unknown('Unknown', Tone.neutral);

  const BannerStatus(this.label, this.tone);
  final String label;
  final Tone tone;

  /// Its picture and reach can still be changed.
  bool get editable => switch (this) {
    draft || rejected || expired => true,
    _ => false,
  };

  /// Nothing has been paid, so it may be deleted.
  bool get deletable => editable || this == pending || this == approved;

  /// Customers have seen it, or will.
  bool get paid => switch (this) {
    scheduled || live || ended || stopped || refunded => true,
    _ => false,
  };
}

class BannerRate {
  const BannerRate({
    required this.reach,
    required this.days,
    required this.price,
    required this.productId,
  });

  final BannerReach reach;
  final int days;

  /// GST included. The app store shows its own price when paying.
  final Money price;
  final String productId;
}

class PromotionConfig {
  const PromotionConfig({
    required this.salesOn,
    required this.localRadiusKm,
    required this.states,
    required this.rates,
    required this.payWithinDays,
  });

  final bool salesOn;
  final int localRadiusKm;

  /// Where state banners are sold, as the server spells them.
  final List<String> states;
  final List<BannerRate> rates;
  final int payWithinDays;

  List<int> daysFor(BannerReach reach) => [
    for (final rate in rates)
      if (rate.reach == reach) rate.days,
  ];

  BannerRate? rate(BannerReach reach, int days) {
    for (final rate in rates) {
      if (rate.reach == reach && rate.days == days) return rate;
    }
    return null;
  }
}

class BannerTotals {
  const BannerTotals({this.views = 0, this.taps = 0, this.leads = 0});

  final int views;
  final int taps;

  /// Enquiries from customers who came through the banner.
  final int leads;
}

class BannerDay {
  const BannerDay(this.day, this.totals);

  final DateTime day;
  final BannerTotals totals;
}

/// What the merchant chooses for a banner.
class BannerDraft {
  const BannerDraft({
    this.title = '',
    this.image,
    this.reach = BannerReach.local,
    this.days = 7,
    this.state,
    this.areaName,
    this.latitude,
    this.longitude,
    this.productId,
  });

  final String title;

  /// A newly chosen picture, or the saved one.
  final ImageRef? image;
  final BannerReach reach;
  final int days;
  final String? state;
  final String? areaName;
  final double? latitude;
  final double? longitude;

  /// A tap opens this listing, or the shop when null.
  final String? productId;
}

class BannerCampaign {
  const BannerCampaign({
    required this.id,
    required this.draft,
    required this.status,
    required this.createdAt,
    this.productName,
    this.reviewNote,
    this.payBy,
    this.startsAt,
    this.endsAt,
    this.totals = const BannerTotals(),
    this.daily = const [],
  });

  final String id;
  final BannerDraft draft;
  final BannerStatus status;
  final DateTime createdAt;
  final String? productName;

  /// Why MGO rejected or stopped it.
  final String? reviewNote;
  final DateTime? payBy;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final BannerTotals totals;

  /// Filled when one banner is opened.
  final List<BannerDay> daily;

  /// "Miyapur · 10 km", "Telangana" or "All India".
  String get place => switch (draft.reach) {
    BannerReach.local => draft.areaName ?? 'Local area',
    BannerReach.state => stateLabel(draft.state ?? ''),
    BannerReach.india => 'All India',
  };
}

/// "ANDHRA PRADESH" as "Andhra Pradesh".
String stateLabel(String wire) => wire
    .split(' ')
    .map(
      (w) => w.isEmpty || w == 'AND'
          ? w.toLowerCase()
          : w[0] + w.substring(1).toLowerCase(),
    )
    .join(' ');

/// Whether a place has a free slot, and from when if not.
class SlotAvailability {
  const SlotAvailability({required this.freeNow, this.startsAt});

  final bool freeNow;
  final DateTime? startsAt;
}

/// A chosen area and its centre.
class AreaPoint {
  const AreaPoint({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;
}

/// A slot kept while the merchant pays.
class PaymentHold {
  const PaymentHold({
    required this.productId,
    required this.accountToken,
    required this.razorpayOffered,
  });

  final String productId;

  /// Goes to the store with the purchase, tying it to this merchant.
  final String accountToken;
  final bool razorpayOffered;
}
