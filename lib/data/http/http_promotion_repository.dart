import 'package:dio/dio.dart';

import '../../core/models/address.dart';
import '../../core/models/billing.dart';
import '../../core/models/listing.dart';
import '../../core/models/promotion.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';
import 'upload.dart';

const _base = '/merchant/promotions';

class HttpPromotionRepository implements PromotionRepository {
  const HttpPromotionRepository(this.api);

  final ApiClient api;

  static BannerReach _reach(Object? wire) => BannerReach.values.firstWhere(
    (r) => r.wire == wire,
    orElse: () => BannerReach.local,
  );

  static BannerStatus _status(Object? wire) => BannerStatus.values.firstWhere(
    (s) => s.name.toUpperCase() == wire,
    orElse: () => BannerStatus.unknown,
  );

  static BannerTotals _totals(Map<String, dynamic> data) => BannerTotals(
    views: intOf(data['views']),
    taps: intOf(data['taps']),
    leads: intOf(data['leads']),
  );

  static String? _text(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  BannerCampaign _campaign(Object? body) {
    final data = asMap(body);
    final image = str(data['image']);
    return BannerCampaign(
      id: str(data['id']),
      draft: BannerDraft(
        title: str(data['title']),
        image: NetworkImageRef(api.mediaUrl(image), remotePath: image),
        reach: _reach(data['reach']),
        days: intOf(data['days']),
        state: _text(data['state']),
        areaName: _text(data['areaName']),
        latitude: (data['latitude'] as num?)?.toDouble(),
        longitude: (data['longitude'] as num?)?.toDouble(),
        productId: _text(data['productId']),
      ),
      status: _status(data['status']),
      createdAt: dateOrNull(data['createdAt']) ?? DateTime.now().toUtc(),
      productName: _text(data['productName']),
      reviewNote: _text(data['reviewNote']),
      payBy: dateOrNull(data['payBy']),
      startsAt: dateOrNull(data['startsAt']),
      endsAt: dateOrNull(data['endsAt']),
      totals: _totals(asMap(data['totals'] ?? const <String, dynamic>{})),
      daily: [
        for (final day in asMaps(data['daily'] ?? const []))
          BannerDay(DateTime.parse(str(day['day'])), _totals(day)),
      ],
    );
  }

  @override
  Future<PromotionConfig> config() async {
    final data = asMap(await api.get('$_base/config'));
    return PromotionConfig(
      salesOn: data['salesOn'] == true,
      localRadiusKm: intOf(data['localRadiusKm']),
      states: [for (final s in data['states'] as List? ?? const []) str(s)],
      payWithinDays: intOf(data['payWithinDays']),
      rates: [
        for (final rate in asMaps(data['rates']))
          BannerRate(
            reach: _reach(rate['reach']),
            days: intOf(rate['days']),
            price: money(rate['price']),
            productId: str(rate['productId']),
          ),
      ],
    );
  }

  @override
  Future<List<BannerCampaign>> list() async => [
    for (final item in asMaps(asMap(await api.get(_base))['items']))
      _campaign(item),
  ];

  @override
  Future<BannerCampaign> get(String id) async =>
      _campaign(await api.get('$_base/$id'));

  @override
  Future<BannerCampaign> save(
    BannerDraft draft, {
    String? id,
    required bool submit,
    String? requestId,
  }) async {
    final FormData form = await uploadForm(
      fields: {
        'title': draft.title.trim(),
        'reach': draft.reach.wire,
        'days': '${draft.days}',
        'state': ?draft.state,
        'areaName': ?draft.areaName,
        if (draft.latitude != null) 'latitude': '${draft.latitude}',
        if (draft.longitude != null) 'longitude': '${draft.longitude}',
        'productId': ?draft.productId,
        'submit': '$submit',
      },
      files: [if (draft.image case FileImageRef(:final path)) ('image', path)],
    );
    return _campaign(
      id == null
          ? await api.post(_base, data: form, idempotencyKey: requestId)
          : await api.patch('$_base/$id', data: form),
    );
  }

  @override
  Future<void> delete(String id) => api.delete('$_base/$id');

  @override
  Future<SlotAvailability> availability(BannerDraft draft) async {
    final data = asMap(
      await api.get(
        '$_base/availability',
        query: {
          'reach': draft.reach.wire,
          'days': draft.days,
          'state': draft.state,
          'latitude': draft.latitude,
          'longitude': draft.longitude,
        },
      ),
    );
    return SlotAvailability(
      freeNow: data['freeNow'] == true,
      startsAt: dateOrNull(data['startsAt']),
    );
  }

  @override
  Future<List<AddressSuggestion>?> suggestAreas(
    String query,
    String session,
  ) async {
    final data = asMap(
      await api.post(
        '$_base/areas/suggest',
        data: {'query': query, 'sessionToken': session},
      ),
    );
    if (data['enabled'] != true) return null;
    return [
      for (final item in asMaps(data['suggestions']))
        AddressSuggestion(
          placeId: str(item['placeId']),
          title: str(item['title']),
          subtitle: str(item['subtitle']),
        ),
    ];
  }

  @override
  Future<AreaPoint> area(String placeId, String session) async {
    final data = asMap(
      await api.post(
        '$_base/areas/details',
        data: {'placeId': placeId, 'sessionToken': session},
      ),
    );
    return AreaPoint(
      name: str(data['name']),
      latitude: (data['latitude'] as num).toDouble(),
      longitude: (data['longitude'] as num).toDouble(),
    );
  }

  @override
  Future<PaymentHold> startPayment(String id) async {
    final data = asMap(await api.post('$_base/$id/payment'));
    return PaymentHold(
      productId: str(data['productId']),
      accountToken: str(data['accountToken']),
      razorpayOffered: data['razorpayOffered'] == true,
    );
  }

  @override
  Future<void> cancelPayment(String id) => api.delete('$_base/$id/payment');

  @override
  Future<void> confirmApple(String signedTransaction, {String? id}) => api.post(
    '$_base/payments/apple',
    data: {'signedTransaction': signedTransaction, 'campaignId': ?id},
  );

  @override
  Future<void> confirmGoogle(
    String purchaseToken, {
    required String productId,
    String? id,
  }) => api.post(
    '$_base/payments/google',
    data: {
      'productId': productId,
      'purchaseToken': purchaseToken,
      'campaignId': ?id,
    },
  );

  @override
  Future<RazorpayOrder> startRazorpay(
    String id, {
    required String token,
  }) async {
    final data = asMap(
      await api.post(
        '$_base/$id/razorpay/order',
        data: {'externalTransactionToken': token},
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
  Future<void> confirmRazorpay(
    String id,
    String paymentId,
    RazorpayReceipt receipt,
  ) => api.post(
    '$_base/$id/razorpay/verify',
    data: {
      'paymentId': paymentId,
      'razorpayPaymentId': receipt.paymentId,
      'razorpayOrderId': receipt.orderId,
      'razorpaySignature': receipt.signature,
    },
  );
}
