import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/account.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/merchant.dart';
import '../../core/utils/clock.dart';
import '../mock/mock_auth_repository.dart';
import '../mock/mock_repositories.dart';
import '../mock/mock_store.dart';
import '../mock/sample_scenario.dart';
import '../repositories/repositories.dart';

// The single place where implementations are chosen. The backend phase swaps
// the Mock* classes here for HTTP ones; no screen changes.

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

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => MockAuthRepository(
    ref.watch(clockProvider),
    ref.watch(mockLatencyProvider),
  ),
);

final configRepositoryProvider = Provider<ConfigRepository>(
  (_) => const MockConfigRepository(),
);

final merchantRepositoryProvider = Provider<MerchantRepository>(
  (ref) => MockMerchantRepository(ref.watch(_backendProvider)),
);

final listingRepositoryProvider = Provider<ListingRepository>(
  (ref) => MockListingRepository(ref.watch(_backendProvider)),
);

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => MockAnalyticsRepository(ref.watch(_backendProvider)),
);

final enquiryRepositoryProvider = Provider<EnquiryRepository>(
  (ref) => MockEnquiryRepository(ref.watch(_backendProvider)),
);

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => MockCustomerRepository(ref.watch(_backendProvider)),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => MockNotificationRepository(ref.watch(_backendProvider)),
);

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>(
  (ref) => MockSubscriptionRepository(ref.watch(_backendProvider)),
);

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => MockSupportRepository(ref.watch(_backendProvider)),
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
