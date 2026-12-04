import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/billing/plan_store.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/billing.dart';
import '../../../data/providers/repository_providers.dart';
import '../../auth/providers/session_controller.dart';

/// What is happening with a purchase, for the plan screen to show.
class BillingActivity {
  const BillingActivity({this.busy = false, this.message, this.failed = false});

  final bool busy;
  final String? message;
  final bool failed;
}

final billingProvider = FutureProvider.autoDispose<BillingOverview>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(billingRepositoryProvider).overview();
});

/// The store's price for each plan on offer.
final storePricesProvider = FutureProvider.autoDispose<Map<String, String>>((
  ref,
) async {
  final billing = await ref.watch(billingProvider.future);
  if (!billing.enabled || billing.plans.isEmpty) return const {};
  final store = ref.watch(planStoreProvider);
  await store.prepare(offerRazorpay: billing.razorpayOffered);
  return store.prices({
    for (final plan in billing.plans)
      for (final option in plan.options) option.productId,
  });
});

/// Delivers purchases to the server. It lives as long as the signed-in app, as
/// a purchase can finish after the plan screen is closed.
class BillingController extends Notifier<BillingActivity> {
  /// One at a time, in the order the store sends them.
  Future<void> _queue = Future.value();

  @override
  BillingActivity build() {
    final events = ref.watch(planStoreProvider).events.listen((event) {
      _queue = _queue.then((_) => _handle(event));
    });
    ref.onDispose(events.cancel);
    return const BillingActivity();
  }

  /// Sends the server anything bought while it could not be told.
  Future<void> start() => ref.read(planStoreProvider).catchUp();

  Future<void> buy(PlanOption option) async {
    if (state.busy) return;
    state = const BillingActivity(busy: true);
    try {
      final billing = await ref.read(billingProvider.future);
      await ref
          .read(planStoreProvider)
          .buy(
            option.productId,
            accountToken: billing.accountToken,
            replacing: billing.renewing?.productId,
          );
    } catch (error) {
      _fail(errorMessage(error));
    }
  }

  Future<void> restore() async {
    if (state.busy) return;
    state = const BillingActivity(busy: true);
    try {
      await ref.read(planStoreProvider).restore();
      await _queue;
      if (ref.mounted && state.busy) {
        state = const BillingActivity(
          message: 'Your store purchases have been checked.',
        );
      }
    } catch (error) {
      _fail(errorMessage(error));
    }
  }

  /// The store may close its screen without saying anything.
  void stopWaiting() {
    if (state.busy) state = const BillingActivity();
  }

  void _fail(String message) {
    if (ref.mounted) state = BillingActivity(message: message, failed: true);
  }

  void _succeed() {
    if (!ref.mounted) return;
    ref.read(dataRevisionProvider.notifier).bump();
    state = const BillingActivity(message: 'Your plan is active.');
  }

  /// Banner purchases are the promotions screen's.
  bool _ignores(StoreEvent event) => switch (event) {
    PurchaseReceived(:final productId) ||
    RazorpayChosen(:final productId) => isBannerProduct(productId),
    PurchasePending(:final productId) ||
    PurchaseCancelled(:final productId) ||
    PurchaseFailed(
      :final productId,
    ) => isBannerProduct(productId) || (productId.isEmpty && !state.busy),
  };

  Future<void> _handle(StoreEvent event) async {
    if (!ref.mounted || _ignores(event)) return;
    try {
      switch (event) {
        case PurchaseReceived():
          if (!event.quiet) state = const BillingActivity(busy: true);
          final repository = ref.read(billingRepositoryProvider);
          if (ref.read(planStoreProvider).kind == StoreKind.google) {
            await repository.confirmGoogle(event.receipt);
          } else {
            await repository.confirmApple(event.receipt);
          }
          await event.complete();
          if (event.quiet) {
            if (ref.mounted) ref.read(dataRevisionProvider.notifier).bump();
          } else {
            _succeed();
          }
        case PurchasePending():
          state = const BillingActivity(
            message: 'Your plan starts when the payment is approved.',
          );
        case PurchaseCancelled():
          state = const BillingActivity();
        case PurchaseFailed(:final message):
          _fail(message);
        case RazorpayChosen(:final token, :final productId):
          await _payWithRazorpay(token, productId);
      }
    } catch (error) {
      if (event case PurchaseReceived(quiet: true)) return;
      _fail(errorMessage(error));
    }
  }

  Future<void> _payWithRazorpay(String token, String productId) async {
    state = const BillingActivity(busy: true);
    final repository = ref.read(billingRepositoryProvider);
    final billing = await ref.read(billingProvider.future);
    final found = billing.find(productId);
    if (found == null) {
      return _fail('That plan is no longer offered.');
    }
    final (plan, option) = found;
    final order = await repository.startRazorpay(
      planId: plan.id,
      cycle: option.cycle,
      token: token,
    );
    final receipt = await ref
        .read(razorpayCheckoutProvider)
        .pay(
          order,
          description: '${plan.name} plan, ${option.cycle.label.toLowerCase()}',
          phone: ref.read(sessionProvider).session?.phone ?? '',
        );
    if (receipt == null) {
      if (ref.mounted) state = const BillingActivity();
      return;
    }
    await repository.confirmRazorpay(order.paymentId, receipt);
    _succeed();
  }
}

final billingControllerProvider =
    NotifierProvider<BillingController, BillingActivity>(BillingController.new);
