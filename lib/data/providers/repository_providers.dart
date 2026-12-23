import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/billing/device_plan_store.dart';
import '../../core/billing/plan_store.dart';
import '../../core/config/app_mode.dart';
import '../../core/config/constants.dart';
import '../../core/config/desktop.dart';
import '../../core/models/account.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/merchant.dart';
import '../../core/push/push_service.dart';
import '../../core/utils/clock.dart';
import '../http/api_client.dart';
import '../http/browser_sign_in.dart';
import '../http/unavailable_phone_auth.dart';
import '../http/http_account_repositories.dart';
import '../http/http_address_repository.dart';
import '../http/http_analytics_repository.dart';
import '../http/http_auth_repository.dart';
import '../http/http_billing_repository.dart';
import '../http/http_config_repository.dart';
import '../http/http_crm_repositories.dart';
import '../http/http_kyc_repository.dart';
import '../http/http_listing_repository.dart';
import '../http/http_merchant_repository.dart';
import '../http/http_metal_rate_repository.dart';
import '../http/http_promotion_repository.dart';
import '../http/phone_auth.dart';
import '../http/server_phone_auth.dart';
import '../http/token_store.dart';
import '../mock/mock_address_repository.dart';
import '../mock/mock_auth_repository.dart';
import '../mock/mock_billing.dart';
import '../mock/mock_metal_rate_repository.dart';
import '../mock/mock_promotions.dart';
import '../mock/mock_repositories.dart';
import '../mock/mock_store.dart';
import '../mock/sample_scenario.dart';
import '../repositories/repositories.dart';

// The single place where implementations are chosen: sample data or the MGO
// server. Screens depend only on the interfaces.

final clockProvider = Provider<Clock>((_) => const Clock());

final mockLatencyProvider = Provider<Duration>(
  (_) => const Duration(milliseconds: 350),
);

class ScenarioController extends Notifier<SampleScenario> {
  @override
  SampleScenario build() => SampleScenario.normal;

  void select(SampleScenario scenario) => state = scenario;
}

final scenarioProvider = NotifierProvider<ScenarioController, SampleScenario>(
  ScenarioController.new,
);

final _storeProvider = Provider<MockStore>((ref) {
  // Reseeds only when the scenario needs different data.
  final seed = ref.watch(scenarioProvider.select((s) => s.seed));
  return MockStore(ref.watch(clockProvider), seed);
});

final _backendProvider = Provider<MockBackend>(
  (ref) => MockBackend(
    ref.watch(_storeProvider),
    ref.watch(scenarioProvider),
    ref.watch(mockLatencyProvider),
  ),
);

/// Sample data unless the app was built for the live server.
final appModeProvider = Provider<AppMode>((_) => appMode);

bool _isLive(Ref ref) => ref.watch(appModeProvider) == AppMode.live;

// Live connection. Nothing here is created in sample mode.

final tokenStoreProvider = Provider<TokenStore>((_) => SecureTokenStore());

/// Signals that the server no longer accepts the sign-in.
class SessionExpiry extends Notifier<int> {
  @override
  int build() => 0;

  void signal() => state++;
}

final sessionExpiryProvider = NotifierProvider<SessionExpiry, int>(
  SessionExpiry.new,
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: apiBaseUrl,
    tokens: ref.watch(tokenStoreProvider),
    onSessionExpired: () => ref.read(sessionExpiryProvider.notifier).signal(),
  ),
);

final phoneAuthProvider = Provider<PhoneAuth>((ref) {
  if (usesBrowserSignIn) return const UnavailablePhoneAuth();
  final api = ref.watch(apiClientProvider);
  return SwitchingPhoneAuth(
    api,
    firebase: FirebasePhoneAuth(),
    server: ServerPhoneAuth(api, const SecureProofStore()),
  );
});

/// Signing in on the MGO website, where a phone cannot verify the number
/// (Windows). Null everywhere else.
final browserSignInProvider = Provider<BrowserSignIn?>(
  (ref) => usesBrowserSignIn ? HttpBrowserSignIn(ref.watch(apiClientProvider)) : null,
);

final pushServiceProvider = Provider<PushService>(
  (ref) => _isLive(ref) && !isDesktopPlatform
      ? FirebasePushService(ref.watch(apiClientProvider))
      : const NoPushService(),
);

/// Discards everything held in memory, so the next person signing in on this
/// phone sees nothing of the last. Replaced at the app's root.
final restartProvider = Provider<void Function()>((_) => () {});

/// The made-up numbers and code that sign in to sample mode; null when live.
class SampleSignIn {
  const SampleSignIn(this.accounts, this.code);
  final List<(String, AccountStatus)> accounts;
  final String code;
}

final sampleSignInProvider = Provider<SampleSignIn?>(
  (ref) => _isLive(ref)
      ? null
      : SampleSignIn([
          for (final a in MockAuthRepository.accounts) (a.phone, a.status),
        ], MockAuthRepository.sampleCode),
);

// Repositories.

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => _isLive(ref)
      ? HttpAuthRepository(
          ref.watch(apiClientProvider),
          ref.watch(phoneAuthProvider),
          deviceToken: () => ref.read(pushServiceProvider).token(),
        )
      : MockAuthRepository(
          ref.watch(clockProvider),
          ref.watch(mockLatencyProvider),
        ),
);

final addressRepositoryProvider = Provider<AddressRepository>(
  (ref) => ref.watch(appModeProvider) == AppMode.live
      ? HttpAddressRepository(
          ref.watch(apiClientProvider),
          ref.watch(phoneAuthProvider),
        )
      : MockAddressRepository(),
);

final configRepositoryProvider = Provider<ConfigRepository>(
  (ref) => _isLive(ref)
      ? HttpConfigRepository(ref.watch(apiClientProvider))
      : const MockConfigRepository(),
);

final metalRateRepositoryProvider = Provider<MetalRateRepository>(
  (ref) => _isLive(ref)
      ? HttpMetalRateRepository(ref.watch(apiClientProvider))
      : MockMetalRateRepository(),
);

final merchantRepositoryProvider = Provider<MerchantRepository>(
  (ref) => _isLive(ref)
      ? HttpMerchantRepository(ref.watch(apiClientProvider))
      : MockMerchantRepository(ref.watch(_backendProvider)),
);

final kycRepositoryProvider = Provider<KycRepository>(
  (ref) => _isLive(ref)
      ? HttpKycRepository(ref.watch(apiClientProvider))
      : MockKycRepository(ref.watch(_backendProvider)),
);

final listingRepositoryProvider = Provider<ListingRepository>((ref) {
  if (!_isLive(ref)) return MockListingRepository(ref.watch(_backendProvider));
  final merchant = ref.watch(merchantRepositoryProvider);
  return HttpListingRepository(
    ref.watch(apiClientProvider),
    shopLocation: () async {
      final profile = await merchant.getProfile();
      return profile.hasLocation
          ? (profile.latitude!, profile.longitude!)
          : null;
    },
  );
});

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => _isLive(ref)
      ? HttpAnalyticsRepository(
          ref.watch(apiClientProvider),
          clock: ref.watch(clockProvider),
          config: () => ref.read(appConfigProvider.future),
        )
      : MockAnalyticsRepository(ref.watch(_backendProvider)),
);

final enquiryRepositoryProvider = Provider<EnquiryRepository>(
  (ref) => _isLive(ref)
      ? HttpEnquiryRepository(ref.watch(apiClientProvider))
      : MockEnquiryRepository(ref.watch(_backendProvider)),
);

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => _isLive(ref)
      ? HttpCustomerRepository(ref.watch(apiClientProvider))
      : MockCustomerRepository(ref.watch(_backendProvider)),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => _isLive(ref)
      ? HttpNotificationRepository(ref.watch(apiClientProvider))
      : MockNotificationRepository(ref.watch(_backendProvider)),
);

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>(
  (ref) => _isLive(ref)
      ? HttpSubscriptionRepository(ref.watch(apiClientProvider))
      : MockSubscriptionRepository(ref.watch(_backendProvider)),
);

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => _isLive(ref)
      ? HttpSupportRepository(ref.watch(apiClientProvider))
      : MockSupportRepository(ref.watch(_backendProvider)),
);

/// Bumped after any change so that data providers reload.
class DataRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final dataRevisionProvider = NotifierProvider<DataRevision, int>(
  DataRevision.new,
);

final billingRepositoryProvider = Provider<BillingRepository>(
  (ref) => _isLive(ref)
      ? HttpBillingRepository(ref.watch(apiClientProvider))
      : MockBillingRepository(),
);

final promotionRepositoryProvider = Provider<PromotionRepository>(
  (ref) => _isLive(ref)
      ? HttpPromotionRepository(ref.watch(apiClientProvider))
      : MockPromotionRepository(ref.watch(_backendProvider)),
);

final planStoreProvider = Provider<PlanStore>((ref) {
  if (!_isLive(ref)) return SamplePlanStore();
  final store = DevicePlanStore();
  ref.onDispose(store.dispose);
  return store;
});

final razorpayCheckoutProvider = Provider<RazorpayCheckout>(
  (_) => const AndroidRazorpayCheckout(),
);

// Data shared by several features.

final appConfigProvider = FutureProvider<AppConfig>(
  (ref) => ref.watch(configRepositoryProvider).load(),
);

final profileProvider = FutureProvider<MerchantProfile>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(merchantRepositoryProvider).getProfile();
});

final subscriptionProvider = FutureProvider<Subscription>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(subscriptionRepositoryProvider).current();
});
