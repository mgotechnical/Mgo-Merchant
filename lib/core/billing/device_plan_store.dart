import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import '../errors/app_exception.dart';
import '../models/billing.dart';
import 'plan_store.dart';

const _unavailable = AppException(
  AppErrorKind.unknown,
  'The app store is not available. Try again later.',
);

/// Apple In-App Purchase on iPhone, Google Play Billing on Android.
class DevicePlanStore implements PlanStore {
  DevicePlanStore() {
    // Listening from the start catches purchases that finish later.
    _subscriptions.add(
      _store.purchaseStream.listen(
        _received,
        onError: (_) => _events.add(const PurchaseFailed(_failed)),
      ),
    );
  }

  static const _failed = 'The purchase did not go through.';

  final _store = InAppPurchase.instance;
  final _events = StreamController<StoreEvent>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _products = <String, ProductDetails>{};
  bool? _choice;
  var _hearsChoices = false;

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  InAppPurchaseAndroidPlatformAddition get _play =>
      _store.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();

  @override
  StoreKind get kind => _android ? StoreKind.google : StoreKind.apple;

  @override
  Stream<StoreEvent> get events => _events.stream;

  @override
  Uri get manageUrl => _android
      ? Uri.https('play.google.com', '/store/account/subscriptions', {
          'package': 'com.mgo.merchant',
        })
      : Uri.https('apps.apple.com', '/account/subscriptions');

  @override
  Future<void> prepare({required bool offerRazorpay}) async {
    if (!_android || _choice == offerRazorpay) return;
    try {
      if (!offerRazorpay) {
        if (_choice == true) {
          await _play.setBillingChoice(BillingChoiceMode.playBillingOnly);
        }
      } else {
        await _play.setBillingChoice(BillingChoiceMode.userChoiceBilling);
      }
      // Heard once, however often the choice is switched.
      if (offerRazorpay && !_hearsChoices) {
        _hearsChoices = true;
        _subscriptions.add(
          _play.userChoiceDetailsStream.listen((details) {
            if (details.products.isEmpty) return;
            _events.add(
              RazorpayChosen(
                token: details.externalTransactionToken,
                productId: details.products.first.id,
              ),
            );
          }),
        );
      }
      _choice = offerRazorpay;
    } on PlatformException {
      // Google Play billing alone still works.
      _choice = false;
    }
  }

  @override
  Future<Map<String, String>> prices(Set<String> productIds) async {
    try {
      if (!await _store.isAvailable()) throw _unavailable;
      final response = await _store.queryProductDetails(productIds);
      final found = <String, ProductDetails>{};
      for (final product in response.productDetails) {
        // Play lists each offer separately; the first is the plain price.
        found.putIfAbsent(product.id, () => product);
      }
      // Plans and banners ask separately; neither forgets the other's.
      _products
        ..removeWhere((id, _) => productIds.contains(id))
        ..addAll(found);
      return {for (final p in found.values) p.id: p.price};
    } on PlatformException {
      throw _unavailable;
    }
  }

  @override
  Future<void> buyOnce(String productId, {required String accountToken}) async {
    final product = _products[productId];
    if (product == null) throw _unavailable;
    final request = _android
        ? GooglePlayPurchaseParam(
            productDetails: product,
            applicationUserName: accountToken,
          )
        : PurchaseParam(
            productDetails: product,
            applicationUserName: accountToken,
          );
    try {
      // On Android it is consumed after the server has accepted it.
      if (!await _store.buyConsumable(
        purchaseParam: request,
        autoConsume: !_android,
      )) {
        _events.add(PurchaseCancelled(productId));
      }
    } on PlatformException catch (error) {
      _events.add(
        error.code.toLowerCase().contains('cancel')
            ? PurchaseCancelled(productId)
            : PurchaseFailed(_failed, productId),
      );
    }
  }

  /// Tells the store a purchase was delivered. A banner on Android is also
  /// consumed, so that another can be bought.
  Future<void> _finish(PurchaseDetails purchase) async {
    if (_android && isBannerProduct(purchase.productID)) {
      // Already consumed by the server in the usual case.
      await _play.consumePurchase(purchase);
    } else if (purchase.pendingCompletePurchase) {
      await _store.completePurchase(purchase);
    }
  }

  @override
  Future<void> buy(
    String productId, {
    required String accountToken,
    String? replacing,
  }) async {
    final product = _products[productId];
    if (product == null) throw _unavailable;
    try {
      final PurchaseParam request;
      if (_android) {
        final old = replacing == null || replacing == productId
            ? null
            : (await _play.queryPastPurchases()).pastPurchases
                  .where((p) => p.productID == replacing)
                  .firstOrNull;
        request = GooglePlayPurchaseParam(
          productDetails: product,
          applicationUserName: accountToken,
          changeSubscriptionParam: old == null
              ? null
              : ChangeSubscriptionParam(
                  oldPurchaseDetails: old,
                  replacementMode: ReplacementMode.withTimeProration,
                ),
        );
      } else {
        request = PurchaseParam(
          productDetails: product,
          applicationUserName: accountToken,
        );
      }
      // Subscriptions use this call on both stores.
      if (!await _store.buyNonConsumable(purchaseParam: request)) {
        _events.add(const PurchaseCancelled());
      }
    } on PlatformException catch (error) {
      _events.add(
        error.code.toLowerCase().contains('cancel')
            ? const PurchaseCancelled()
            : const PurchaseFailed(_failed),
      );
    }
  }

  void _received(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      Future<void> discard() async {
        if (purchase.pendingCompletePurchase) {
          await _store.completePurchase(purchase);
        }
      }

      switch (purchase.status) {
        case PurchaseStatus.pending:
          _events.add(PurchasePending(purchase.productID));
        case PurchaseStatus.canceled:
          unawaited(discard());
          _events.add(PurchaseCancelled(purchase.productID));
        case PurchaseStatus.error:
          unawaited(discard());
          _events.add(
            PurchaseFailed(
              purchase.error?.message.trim() ?? _failed,
              purchase.productID,
            ),
          );
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          _events.add(
            PurchaseReceived(
              receipt: purchase.verificationData.serverVerificationData,
              productId: purchase.productID,
              complete: () => _finish(purchase),
            ),
          );
      }
    }
  }

  @override
  Future<void> catchUp() async {
    try {
      if (_android) {
        for (final p in (await _play.queryPastPurchases()).pastPurchases) {
          if (p.status == PurchaseStatus.pending) continue;
          _events.add(
            PurchaseReceived(
              receipt: p.verificationData.serverVerificationData,
              productId: p.productID,
              quiet: true,
              complete: () => _finish(p),
            ),
          );
        }
      } else {
        for (final t in await SK2Transaction.unfinishedTransactions()) {
          final receipt = t.receiptData;
          if (receipt == null) continue;
          _events.add(
            PurchaseReceived(
              receipt: receipt,
              productId: t.productId,
              quiet: true,
              complete: () => SK2Transaction.finish(int.parse(t.id)),
            ),
          );
        }
      }
    } catch (error) {
      // It will be tried again the next time the app opens.
      debugPrint('Store purchases could not be read: ${error.runtimeType}');
    }
  }

  @override
  Future<void> restore() async {
    try {
      await _store.restorePurchases();
    } catch (_) {
      throw _unavailable;
    }
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _events.close();
  }
}

/// Opens Razorpay through the Android activity. It is not built into the iPhone
/// app, where only Apple's billing may be used.
class AndroidRazorpayCheckout implements RazorpayCheckout {
  const AndroidRazorpayCheckout();

  static const _channel = MethodChannel('com.mgo.merchant/razorpay');

  @override
  Future<RazorpayReceipt?> pay(
    RazorpayOrder order, {
    required String description,
    required String phone,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, String>('pay', {
        'keyId': order.keyId,
        'orderId': order.orderId,
        'amount': order.amountPaise,
        'currency': order.currency,
        'description': description,
        'phone': phone,
      });
      if (result == null) return null;
      return RazorpayReceipt(
        paymentId: result['paymentId']!,
        orderId: result['orderId']!,
        signature: result['signature']!,
      );
    } on PlatformException {
      throw const AppException(
        AppErrorKind.unknown,
        'The payment did not go through. You have not been given the plan.',
      );
    }
  }
}
