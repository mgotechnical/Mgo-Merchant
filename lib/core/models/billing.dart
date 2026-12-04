/// A period a plan can be bought for.
enum BillingCycle {
  monthly('MONTHLY', 'Monthly', 'month'),
  quarterly('QUARTERLY', 'Quarterly', '3 months'),
  yearly('YEARLY', 'Yearly', 'year');

  const BillingCycle(this.wire, this.label, this.per);
  final String wire;
  final String label;

  /// Completes "price per …".
  final String per;
}

/// Where the plan in use was bought.
enum PlanSource { apple, google, razorpay, free }

class PlanOption {
  const PlanOption({
    required this.cycle,
    required this.productId,
    this.savingPercent = 0,
  });

  final BillingCycle cycle;

  /// Off the price of the same months bought one at a time; 0 for none.
  final int savingPercent;

  /// The subscription's id in the app stores.
  final String productId;
}

class SalePlan {
  const SalePlan({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.listingLimit,
    required this.options,
    this.goldMaxG,
  });

  final String id;
  final String code;
  final String name;
  final String description;

  /// Null means unlimited.
  final int? listingLimit;

  /// Most gold, in grams, in one listing. Null means any weight.
  final double? goldMaxG;
  final List<PlanOption> options;
}

class CurrentPlan {
  const CurrentPlan({
    required this.planCode,
    required this.cycle,
    required this.source,
  });

  final String planCode;

  /// Null for a plan without a paid period.
  final BillingCycle? cycle;
  final PlanSource source;
}

/// A plan an app store is still charging for.
class RenewingPlan {
  const RenewingPlan({required this.source, required this.productId});

  final PlanSource source;
  final String productId;
}

class BillingOverview {
  const BillingOverview({
    required this.enabled,
    required this.accountToken,
    required this.razorpayOffered,
    required this.plans,
    this.current,
    this.renewing,
    this.tiers = false,
  });

  /// True when the plans are the merchant tiers, which limit the gold in a
  /// listing rather than the number of listings. Their prices include GST.
  final bool tiers;

  /// False when MGO has plans switched off: nothing is needed or sold.
  final bool enabled;

  /// Goes to the store with a purchase, tying it to this merchant.
  final String accountToken;
  final bool razorpayOffered;
  final List<SalePlan> plans;
  final CurrentPlan? current;
  final RenewingPlan? renewing;

  (SalePlan, PlanOption)? find(String productId) {
    for (final plan in plans) {
      for (final option in plan.options) {
        if (option.productId == productId) return (plan, option);
      }
    }
    return null;
  }
}

/// A Razorpay order made by the server.
class RazorpayOrder {
  const RazorpayOrder({
    required this.paymentId,
    required this.keyId,
    required this.orderId,
    required this.amountPaise,
    required this.currency,
  });

  final String paymentId;
  final String keyId;
  final String orderId;
  final int amountPaise;
  final String currency;
}

/// What Razorpay returns after a payment; the server checks the signature.
class RazorpayReceipt {
  const RazorpayReceipt({
    required this.paymentId,
    required this.orderId,
    required this.signature,
  });

  final String paymentId;
  final String orderId;
  final String signature;
}
