import '../../core/errors/app_exception.dart';
import '../../core/models/address.dart';
import '../../core/models/billing.dart';
import '../../core/models/listing.dart';
import '../../core/models/promotion.dart';
import '../../core/models/money.dart';
import '../repositories/repositories.dart';
import 'mock_repositories.dart';

const _rates = [
  (BannerReach.local, 7, 58882),
  (BannerReach.local, 30, 176882),
  (BannerReach.state, 7, 176882),
  (BannerReach.state, 30, 530882),
  (BannerReach.india, 7, 589882),
  (BannerReach.india, 30, 1769882),
];

String _product(BannerReach reach, int days) =>
    'merchant.banner.${reach.name}.${days}d';

/// Sample banners. Real ones come from the server and are paid in the stores.
class MockPromotionRepository implements PromotionRepository {
  MockPromotionRepository(this.backend);

  final MockBackend backend;

  /// Kept for as long as the sample data is.
  static final _books = Expando<List<BannerCampaign>>();

  DateTime get _now => backend.store.clock.nowUtc();

  List<BannerCampaign> get _all => _books[backend.store] ??= [
    BannerCampaign(
      id: 'b-live',
      draft: const BannerDraft(
        title: 'Festive gold offer',
        image: SampleImage(JewelleryKind.necklace, MetalType.gold, 1),
        areaName: 'Miyapur, Hyderabad',
        latitude: 17.4965,
        longitude: 78.3563,
      ),
      status: BannerStatus.live,
      createdAt: _now.subtract(const Duration(days: 5)),
      startsAt: _now.subtract(const Duration(days: 2)),
      endsAt: _now.add(const Duration(days: 5)),
      totals: const BannerTotals(views: 1240, taps: 86, leads: 4),
      daily: [
        BannerDay(
          _now.subtract(const Duration(days: 2)),
          const BannerTotals(views: 610, taps: 39, leads: 1),
        ),
        BannerDay(
          _now.subtract(const Duration(days: 1)),
          const BannerTotals(views: 630, taps: 47, leads: 3),
        ),
      ],
    ),
    BannerCampaign(
      id: 'b-approved',
      draft: const BannerDraft(
        title: 'Bridal collection',
        image: SampleImage(JewelleryKind.bangle, MetalType.gold, 2),
        reach: BannerReach.state,
        days: 30,
        state: 'TELANGANA',
      ),
      status: BannerStatus.approved,
      createdAt: _now.subtract(const Duration(days: 1)),
      payBy: _now.add(const Duration(days: 29)),
    ),
  ];

  /// The banner a payment was started for, by store product.
  final _paying = <String, String>{};

  int _index(String id) {
    final index = _all.indexWhere((c) => c.id == id);
    if (index < 0) {
      throw const AppException(AppErrorKind.notFound, 'Banner not found.');
    }
    return index;
  }

  @override
  Future<PromotionConfig> config() => backend.run(
    () => PromotionConfig(
      salesOn: true,
      localRadiusKm: 10,
      states: const ['ANDHRA PRADESH', 'TELANGANA'],
      payWithinDays: 30,
      rates: [
        for (final (reach, days, paise) in _rates)
          BannerRate(
            reach: reach,
            days: days,
            price: Money(paise),
            productId: _product(reach, days),
          ),
      ],
    ),
  );

  @override
  Future<List<BannerCampaign>> list() => backend.run(() => List.of(_all));

  @override
  Future<BannerCampaign> get(String id) => backend.run(() => _all[_index(id)]);

  @override
  Future<BannerCampaign> save(
    BannerDraft draft, {
    String? id,
    required bool submit,
    String? requestId,
  }) => backend.run(() {
    final errors = {
      if (draft.title.trim().isEmpty) 'title': 'Give the banner a name',
      if (draft.image == null) 'image': 'Add the banner picture',
      if (draft.reach == BannerReach.local && draft.latitude == null)
        'areaName': 'Choose the area where the banner should show',
      if (draft.reach == BannerReach.state && draft.state == null)
        'state': 'Choose a state',
    };
    if (errors.isNotEmpty) {
      throw AppException(
        AppErrorKind.validation,
        errors.values.first,
        fieldErrors: errors,
      );
    }
    final old = id == null ? null : _all[_index(id)];
    final saved = BannerCampaign(
      id: old?.id ?? backend.store.nextId('b'),
      draft: draft,
      status: submit ? BannerStatus.pending : BannerStatus.draft,
      createdAt: old?.createdAt ?? _now,
      productName: draft.productId == null
          ? null
          : backend.store.listing(draft.productId!)?.productName,
    );
    if (old == null) {
      _all.insert(0, saved);
    } else {
      _all[_index(old.id)] = saved;
    }
    return saved;
  });

  @override
  Future<void> delete(String id) => backend.run(() {
    final campaign = _all[_index(id)];
    if (!campaign.status.deletable) {
      throw const AppException(
        AppErrorKind.forbidden,
        'A paid banner cannot be deleted.',
      );
    }
    _all.removeAt(_index(id));
  });

  @override
  Future<SlotAvailability> availability(BannerDraft draft) =>
      backend.run(() => const SlotAvailability(freeNow: true));

  @override
  Future<List<AddressSuggestion>?> suggestAreas(String query, String session) =>
      backend.run(
        () => const [
          AddressSuggestion(
            placeId: 'miyapur',
            title: 'Miyapur',
            subtitle: 'Hyderabad, Telangana',
          ),
          AddressSuggestion(
            placeId: 'benz-circle',
            title: 'Benz Circle',
            subtitle: 'Vijayawada, Andhra Pradesh',
          ),
        ],
      );

  @override
  Future<AreaPoint> area(String placeId, String session) => backend.run(
    () => placeId == 'miyapur'
        ? const AreaPoint(
            name: 'Miyapur, Hyderabad',
            latitude: 17.4965,
            longitude: 78.3563,
          )
        : const AreaPoint(
            name: 'Benz Circle, Vijayawada',
            latitude: 16.4997,
            longitude: 80.6563,
          ),
  );

  @override
  Future<PaymentHold> startPayment(String id) => backend.run(() {
    final draft = _all[_index(id)].draft;
    final product = _product(draft.reach, draft.days);
    _paying[product] = id;
    return PaymentHold(
      productId: product,
      accountToken: 'sample',
      razorpayOffered: false,
    );
  });

  @override
  Future<void> cancelPayment(String id) async =>
      _paying.removeWhere((_, campaign) => campaign == id);

  void _start(String? id) {
    if (id == null) return;
    final campaign = _all[_index(id)];
    _all[_index(id)] = BannerCampaign(
      id: campaign.id,
      draft: campaign.draft,
      status: BannerStatus.live,
      createdAt: campaign.createdAt,
      startsAt: _now,
      endsAt: _now.add(Duration(days: campaign.draft.days)),
    );
  }

  // In sample mode the receipt is the product that was "bought".
  @override
  Future<void> confirmApple(String signedTransaction, {String? id}) =>
      backend.run(() => _start(id ?? _paying.remove(signedTransaction)));

  @override
  Future<void> confirmGoogle(
    String purchaseToken, {
    required String productId,
    String? id,
  }) => backend.run(() => _start(id ?? _paying.remove(productId)));

  Never _none() => throw const AppException(
    AppErrorKind.forbidden,
    'Sample mode takes no payments.',
  );

  @override
  Future<RazorpayOrder> startRazorpay(
    String id, {
    required String token,
  }) async => _none();

  @override
  Future<void> confirmRazorpay(
    String id,
    String paymentId,
    RazorpayReceipt receipt,
  ) async => _none();
}
