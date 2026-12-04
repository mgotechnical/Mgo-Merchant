import 'dart:async';

import '../../core/billing/plan_store.dart';
import '../../core/errors/app_exception.dart';
import '../../core/models/billing.dart';
import '../repositories/repositories.dart';

/// Sample plans. Real plans come from the server and real prices from the
/// stores.
const _sampleTiers = [
  ('SAMPLE_BASIC', 'MGO Basic', 50.0, ['₹1,769', '₹4,778', '₹18,041']),
  ('SAMPLE_PREMIUM', 'MGO Premium', 150.0, ['₹3,539', '₹9,554', '₹36,095']),
  ('SAMPLE_ROYAL', 'MGO Royal', null, ['₹7,079', '₹19,112', '₹72,203']),
];

/// Banner prices of sample mode, GST included.
const sampleBannerPrices = {
  'merchant.banner.local.7d': '₹589',
  'merchant.banner.local.30d': '₹1,769',
  'merchant.banner.state.7d': '₹1,769',
  'merchant.banner.state.30d': '₹5,309',
  'merchant.banner.india.7d': '₹5,899',
  'merchant.banner.india.30d': '₹17,699',
};

const _savings = {
  BillingCycle.monthly: 0,
  BillingCycle.quarterly: 10,
  BillingCycle.yearly: 15,
};

String _productId(String code, BillingCycle cycle) =>
    'merchant.${code.toLowerCase()}.${cycle.name}';

final _samplePrices = {
  for (final (code, _, _, prices) in _sampleTiers)
    for (final cycle in BillingCycle.values)
      _productId(code, cycle): prices[cycle.index],
};

final _plans = [
  for (final (code, name, goldMaxG, _) in _sampleTiers)
    SalePlan(
      id: code,
      code: code,
      name: name,
      description: '',
      listingLimit: null,
      goldMaxG: goldMaxG,
      options: [
        for (final cycle in BillingCycle.values)
          PlanOption(
            cycle: cycle,
            productId: _productId(code, cycle),
            savingPercent: _savings[cycle]!,
          ),
      ],
    ),
];

class MockBillingRepository implements BillingRepository {
  /// What was "bought" while the app has been open.
  String? _bought;

  @override
  Future<BillingOverview> overview() async {
    final product = _bought;
    final overview = BillingOverview(
      enabled: true,
      accountToken: 'sample',
      razorpayOffered: false,
      plans: _plans,
    );
    final found = product == null ? null : overview.find(product);
    return BillingOverview(
      enabled: true,
      accountToken: 'sample',
      razorpayOffered: false,
      tiers: true,
      plans: _plans,
      current: CurrentPlan(
        planCode: found?.$1.code ?? 'SAMPLE_PREMIUM',
        cycle: found?.$2.cycle ?? BillingCycle.monthly,
        source: found == null ? PlanSource.free : PlanSource.apple,
      ),
      renewing: product == null
          ? null
          : RenewingPlan(source: PlanSource.apple, productId: product),
    );
  }

  @override
  Future<void> confirmApple(String signedTransaction) async =>
      _bought = signedTransaction;

  @override
  Future<void> confirmGoogle(String purchaseToken) async =>
      _bought = purchaseToken;

  Never _none() => throw const AppException(
    AppErrorKind.forbidden,
    'Sample mode takes no payments.',
  );

  @override
  Future<RazorpayOrder> startRazorpay({
    required String planId,
    required BillingCycle cycle,
    required String token,
  }) async => _none();

  @override
  Future<void> confirmRazorpay(
    String paymentId,
    RazorpayReceipt receipt,
  ) async => _none();
}

/// Pretends to be an app store: nothing is charged.
class SamplePlanStore implements PlanStore {
  final _events = StreamController<StoreEvent>.broadcast();

  @override
  StoreKind get kind => StoreKind.sample;

  @override
  Stream<StoreEvent> get events => _events.stream;

  @override
  Uri get manageUrl => Uri.https('apps.apple.com', '/account/subscriptions');

  @override
  Future<void> prepare({required bool offerRazorpay}) async {}

  @override
  Future<Map<String, String>> prices(Set<String> productIds) async => {
    for (final id in productIds)
      id: ?(_samplePrices[id] ?? sampleBannerPrices[id]),
  };

  @override
  Future<void> buy(
    String productId, {
    required String accountToken,
    String? replacing,
  }) async => _events.add(
    PurchaseReceived(
      receipt: productId,
      productId: productId,
      complete: () async {},
    ),
  );

  @override
  Future<void> buyOnce(String productId, {required String accountToken}) =>
      buy(productId, accountToken: accountToken);

  @override
  Future<void> catchUp() async {}

  @override
  Future<void> restore() async {}
}
