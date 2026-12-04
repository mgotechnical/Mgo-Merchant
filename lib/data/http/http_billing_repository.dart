import '../../core/models/billing.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';

class HttpBillingRepository implements BillingRepository {
  const HttpBillingRepository(this.api);

  final ApiClient api;

  static BillingCycle? _cycle(Object? wire) =>
      BillingCycle.values.where((c) => c.wire == wire).firstOrNull;

  static int _saving(Map<String, dynamic> option) {
    final price = double.tryParse(str(option['listPrice']));
    final full = double.tryParse(str(option['originalListPrice']));
    if (price == null || full == null || full <= price) return 0;
    return ((1 - price / full) * 100).round();
  }

  static PlanSource _source(Object? wire) => switch (wire) {
    'APPLE' => PlanSource.apple,
    'GOOGLE' => PlanSource.google,
    'RAZORPAY' => PlanSource.razorpay,
    _ => PlanSource.free,
  };

  static BillingOverview parse(Object? body) {
    final data = asMap(body);
    final current = data['current'] == null ? null : asMap(data['current']);
    final renewing = data['renewing'] == null ? null : asMap(data['renewing']);
    return BillingOverview(
      enabled: data['enabled'] == true,
      accountToken: str(data['accountToken']),
      razorpayOffered: data['razorpayOffered'] == true,
      tiers: data['gstAddedPercent'] != null,
      current: current == null
          ? null
          : CurrentPlan(
              planCode: str(current['planCode']),
              cycle: _cycle(current['billingCycle']),
              source: _source(current['source']),
            ),
      renewing: renewing == null
          ? null
          : RenewingPlan(
              source: _source(renewing['store']),
              productId: str(renewing['productId']),
            ),
      plans: [
        for (final plan in asMaps(data['plans']))
          SalePlan(
            id: str(plan['id']),
            code: str(plan['code']),
            name: str(plan['name']),
            description: str(plan['description']),
            listingLimit: plan['listingLimit'] as int?,
            goldMaxG: (plan['goldMaxG'] as num?)?.toDouble(),
            options: [
              for (final option in asMaps(plan['options']))
                if (_cycle(option['cycle']) case final cycle?)
                  PlanOption(
                    cycle: cycle,
                    productId: str(option['productId']),
                    savingPercent: _saving(option),
                  ),
            ],
          ),
      ],
    );
  }

  @override
  Future<BillingOverview> overview() async =>
      parse(await api.get('/merchant/billing'));

  @override
  Future<void> confirmApple(String signedTransaction) => api.post(
    '/merchant/billing/apple',
    data: {'signedTransaction': signedTransaction},
  );

  @override
  Future<void> confirmGoogle(String purchaseToken) => api.post(
    '/merchant/billing/google',
    data: {'purchaseToken': purchaseToken},
  );

  @override
  Future<RazorpayOrder> startRazorpay({
    required String planId,
    required BillingCycle cycle,
    required String token,
  }) async {
    final data = asMap(
      await api.post(
        '/merchant/billing/razorpay/order',
        data: {
          'planId': planId,
          'billingCycle': cycle.wire,
          'externalTransactionToken': token,
        },
      ),
    );
    final order = asMap(data['razorpay']);
    return RazorpayOrder(
      paymentId: str(data['paymentId']),
      keyId: str(order['keyId']),
      orderId: str(order['orderId']),
      amountPaise: intOf(order['amount']),
      currency: str(order['currency']),
    );
  }

  @override
  Future<void> confirmRazorpay(String paymentId, RazorpayReceipt receipt) =>
      api.post(
        '/merchant/billing/razorpay/verify',
        data: {
          'paymentId': paymentId,
          'razorpayPaymentId': receipt.paymentId,
          'razorpayOrderId': receipt.orderId,
          'razorpaySignature': receipt.signature,
        },
      );
}
