import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/billing/plan_store.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/promotion.dart';
import '../../../data/providers/repository_providers.dart';
import '../../auth/providers/session_controller.dart';

final promotionConfigProvider = FutureProvider.autoDispose<PromotionConfig>(
  (ref) => ref.watch(promotionRepositoryProvider).config(),
);

final campaignsProvider = FutureProvider.autoDispose<List<BannerCampaign>>((
  ref,
) {
  ref.watch(dataRevisionProvider);
  return ref.watch(promotionRepositoryProvider).list();
});

final campaignProvider = FutureProvider.autoDispose
    .family<BannerCampaign, String>((ref, id) {
      ref.watch(dataRevisionProvider);
      return ref.watch(promotionRepositoryProvider).get(id);
    });

/// The store's own price for a banner product, or null when it is not sold.
final bannerPriceProvider = FutureProvider.autoDispose.family<String?, String>((
  ref,
  productId,
) async {
  final prices = await ref.watch(planStoreProvider).prices({productId});
  return prices[productId];
});

/// What is happening with a banner payment.
class PromotionActivity {
  const PromotionActivity({
    this.busy = false,
    this.message,
    this.failed = false,
  });

  final bool busy;
  final String? message;
  final bool failed;
}

/// Pays for banners. Like plan purchases, one can finish after the screen is
/// closed, so this lives as long as the signed-in app.
class PromotionController extends Notifier<PromotionActivity> {
  /// One at a time, in the order the store sends them.
  Future<void> _queue = Future.value();

  /// The banner being paid for, and its product.
  (String, String)? _paying;

  @override
  PromotionActivity build() {
    final events = ref.watch(planStoreProvider).events.listen((event) {
      _queue = _queue.then((_) => _handle(event));
    });
    ref.onDispose(events.cancel);
    return const PromotionActivity();
  }

  Future<void> pay(String id) async {
    if (state.busy) return;
    state = const PromotionActivity(busy: true);
    var held = false;
    try {
      final hold = await ref.read(promotionRepositoryProvider).startPayment(id);
      held = true;
      final store = ref.read(planStoreProvider);
      await store.prepare(offerRazorpay: hold.razorpayOffered);
      final prices = await store.prices({hold.productId});
      if (!prices.containsKey(hold.productId)) {
        throw const AppException(
          AppErrorKind.unknown,
          'This banner is not available to buy yet.',
        );
      }
      _paying = (id, hold.productId);
      await store.buyOnce(hold.productId, accountToken: hold.accountToken);
    } catch (error) {
      if (held) await _release(id);
      _fail(errorMessage(error));
    }
  }

  /// The store may close its screen without saying anything. The slot stays
  /// held for a few minutes, in case the payment is still on its way.
  void stopWaiting() {
    if (state.busy) state = const PromotionActivity();
  }

  /// Forgets the last message, when another banner is opened.
  void clear() {
    if (!state.busy) state = const PromotionActivity();
  }

  Future<void> _release([String? id]) async {
    final target = id ?? _paying?.$1;
    _paying = null;
    if (target == null || !ref.mounted) return;
    try {
      await ref.read(promotionRepositoryProvider).cancelPayment(target);
    } catch (_) {
      // The hold ends by itself.
    }
  }

  void _fail(String message) {
    if (ref.mounted) {
      state = PromotionActivity(message: message, failed: true);
    }
  }

  void _succeed() {
    if (!ref.mounted) return;
    ref.read(dataRevisionProvider.notifier).bump();
    state = const PromotionActivity(message: 'Payment received.');
  }

  bool _isMine(StoreEvent event) => switch (event) {
    PurchaseReceived(:final productId) ||
    RazorpayChosen(:final productId) => isBannerProduct(productId),
    PurchasePending(:final productId) ||
    PurchaseCancelled(:final productId) ||
    PurchaseFailed(
      :final productId,
    ) => isBannerProduct(productId) || (productId.isEmpty && state.busy),
  };

  Future<void> _handle(StoreEvent event) async {
    if (!ref.mounted || !_isMine(event)) return;
    try {
      switch (event) {
        case PurchaseReceived():
          if (!event.quiet) state = const PromotionActivity(busy: true);
          final repository = ref.read(promotionRepositoryProvider);
          final paying = _paying;
          final id = paying?.$2 == event.productId ? paying?.$1 : null;
          if (ref.read(planStoreProvider).kind == StoreKind.google) {
            await repository.confirmGoogle(
              event.receipt,
              productId: event.productId,
              id: id,
            );
          } else {
            await repository.confirmApple(event.receipt, id: id);
          }
          await event.complete();
          _paying = null;
          if (event.quiet) {
            if (ref.mounted) ref.read(dataRevisionProvider.notifier).bump();
          } else {
            _succeed();
          }
        case PurchasePending():
          state = const PromotionActivity(
            message: 'Your banner starts when the payment is approved.',
          );
        case PurchaseCancelled():
          await _release();
          if (ref.mounted) state = const PromotionActivity();
        case PurchaseFailed(:final message):
          await _release();
          _fail(message);
        case RazorpayChosen(:final token):
          await _payWithRazorpay(token);
      }
    } catch (error) {
      if (event case PurchaseReceived(quiet: true)) return;
      _fail(errorMessage(error));
    }
  }

  Future<void> _payWithRazorpay(String token) async {
    final id = _paying?.$1;
    if (id == null) return _fail('Start the payment again.');
    state = const PromotionActivity(busy: true);
    final repository = ref.read(promotionRepositoryProvider);
    final order = await repository.startRazorpay(id, token: token);
    final receipt = await ref
        .read(razorpayCheckoutProvider)
        .pay(
          order,
          description: 'MGO banner promotion',
          phone: ref.read(sessionProvider).session?.phone ?? '',
        );
    if (receipt == null) {
      await _release();
      if (ref.mounted) state = const PromotionActivity();
      return;
    }
    await repository.confirmRazorpay(id, order.paymentId, receipt);
    _paying = null;
    _succeed();
  }
}

final promotionControllerProvider =
    NotifierProvider<PromotionController, PromotionActivity>(
      PromotionController.new,
    );
