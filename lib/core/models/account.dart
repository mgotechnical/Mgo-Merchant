import 'money.dart';

enum NotificationType {
  enquiry,
  listingSubmitted,
  listingApproved,
  listingRejected,
  listingAttention,
  performance,
  subscription,
  security,
  general,
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.route,
    this.readAt,
  });

  final String id;
  final NotificationType type;
  final String title;
  final String body;
  final DateTime createdAt;

  /// In-app location to open.
  final String? route;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  AppNotification markRead(DateTime at) => AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    createdAt: createdAt,
    route: route,
    readAt: readAt ?? at,
  );
}

class Plan {
  const Plan({
    required this.code,
    required this.name,
    required this.monthlyPrice,
    required this.listingLimit,
    required this.features,
    this.goldMaxG,
  });

  final String code;
  final String name;
  final Money monthlyPrice;

  /// Null means unlimited.
  final int? listingLimit;

  /// Most gold, in grams, in one listing. Null means any weight.
  final double? goldMaxG;
  final List<String> features;
}

class Quota {
  const Quota(this.label, this.used, this.limit);
  final String label;
  final int used;

  /// Null means unlimited.
  final int? limit;

  bool get isFull => limit != null && used >= limit!;
  double get fraction => switch (limit) {
    null => 0,
    0 => 1,
    final max => (used / max).clamp(0, 1).toDouble(),
  };
}

class Subscription {
  const Subscription({
    required this.plan,
    required this.active,
    required this.startsOn,
    required this.endsOn,
    required this.quotas,
    required this.listingQuota,
  });

  /// Plan code used when the merchant has no plan.
  static const noPlan = 'NONE';

  final Plan plan;
  final bool active;

  /// Null when there is no plan period, such as a plan without an end.
  final DateTime? startsOn;
  final DateTime? endsOn;
  final List<Quota> quotas;

  /// Counts Active plus Pending listings.
  final Quota listingQuota;
}
