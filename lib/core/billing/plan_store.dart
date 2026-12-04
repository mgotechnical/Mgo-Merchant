import '../models/billing.dart';

/// Banner purchases are paid once; everything else is a subscription.
bool isBannerProduct(String productId) =>
    productId.startsWith('merchant.banner.');

/// The app store on this phone.
enum StoreKind { apple, google, sample }

sealed class StoreEvent {
  const StoreEvent();
}

/// Paid for, or already owned. [complete] tells the store it was delivered, so
/// call it only after the server has accepted [receipt].
class PurchaseReceived extends StoreEvent {
  const PurchaseReceived({
    required this.receipt,
    required this.productId,
    required this.complete,
    this.quiet = false,
  });

  final String receipt;
  final String productId;
  final Future<void> Function() complete;

  /// Found while catching up, so there is nothing to announce.
  final bool quiet;
}

/// [productId] is empty when the store does not say which purchase it means.
class PurchasePending extends StoreEvent {
  const PurchasePending([this.productId = '']);
  final String productId;
}

class PurchaseCancelled extends StoreEvent {
  const PurchaseCancelled([this.productId = '']);
  final String productId;
}

class PurchaseFailed extends StoreEvent {
  const PurchaseFailed(this.message, [this.productId = '']);
  final String message;
  final String productId;
}

/// Android only: on Google Play's choice screen the merchant picked Razorpay.
class RazorpayChosen extends StoreEvent {
  const RazorpayChosen({required this.token, required this.productId});

  /// Google's token, which the server reports back with the payment.
  final String token;
  final String productId;
}

/// Buying through the phone's app store. Failures are `AppException`.
abstract interface class PlanStore {
  StoreKind get kind;
  Stream<StoreEvent> get events;

  /// Call before [prices]. [offerRazorpay] turns on Google's choice screen.
  Future<void> prepare({required bool offerRazorpay});

  /// The store's own price text for each product it can sell.
  Future<Map<String, String>> prices(Set<String> productIds);

  /// [replacing] is the product this one takes the place of.
  Future<void> buy(
    String productId, {
    required String accountToken,
    String? replacing,
  });

  /// Pays once for [productId], which can be bought again later.
  Future<void> buyOnce(String productId, {required String accountToken});

  /// Looks for purchases the server has not accepted yet.
  Future<void> catchUp();

  /// The merchant asked to restore.
  Future<void> restore();

  /// The store's page where a subscription is changed or cancelled.
  Uri get manageUrl;
}

/// Android's Razorpay screen.
abstract interface class RazorpayCheckout {
  /// Null when the merchant closes it without paying.
  Future<RazorpayReceipt?> pay(
    RazorpayOrder order, {
    required String description,
    required String phone,
  });
}
