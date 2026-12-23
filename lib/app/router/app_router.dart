import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/store_rules.dart';
import '../../features/account/presentation/delete_account_screen.dart';
import '../../features/auth/presentation/account_status_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/otp_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/providers/session_controller.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/analytics/presentation/listing_analytics_screen.dart';
import '../../features/customers/presentation/blocked_customers_screen.dart';
import '../../features/customers/presentation/customer_detail_screen.dart';
import '../../features/customers/presentation/customer_form_screen.dart';
import '../../features/customers/presentation/customers_screen.dart';
import '../../features/customers/presentation/enquiry_detail_screen.dart';
import '../../features/kyc/presentation/kyc_screen.dart';
import '../../features/listing_editor/presentation/editor_screen.dart';
import '../../features/listings/presentation/listing_detail_screen.dart';
import '../../features/legal/presentation/legal_screen.dart';
import '../../features/listings/presentation/listings_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/profile_edit_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/promotions/presentation/promotion_detail_screen.dart';
import '../../features/promotions/presentation/promotion_form_screen.dart';
import '../../features/promotions/presentation/promotions_screen.dart';
import '../../features/reports/presentation/category_report_screen.dart';
import '../../features/reports/presentation/ranking_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/support_requests.dart';
import '../../features/settings/presentation/support_screen.dart';
import '../../features/profile/presentation/metal_rates_screen.dart';
import '../../features/store/presentation/store_qr_screen.dart';
import '../../features/subscription/presentation/subscription_screen.dart';
import '../shell/shell_scaffold.dart';
import 'redirect.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);

  GoRoute route(String path, Widget Function(GoRouterState state) builder) =>
      GoRoute(path: path, builder: (_, state) => builder(state));

  StatefulShellBranch tab(String path, Widget screen) =>
      StatefulShellBranch(routes: [route(path, (_) => screen)]);

  final router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (_, state) =>
        sessionRedirect(ref.read(sessionProvider), state.uri.path),
    errorBuilder: (context, _) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => context.go(Routes.home),
          child: const Text('Page not found. Go home'),
        ),
      ),
    ),
    routes: [
      route(Routes.splash, (_) => const SplashScreen()),
      route(Routes.login, (_) => const LoginScreen()),
      GoRoute(
        path: Routes.otp,
        redirect: (_, state) =>
            state.uri.queryParameters['phone'] == null ? Routes.login : null,
        builder: (_, state) =>
            OtpScreen(phone: state.uri.queryParameters['phone']!),
      ),
      route(Routes.register, (_) => const RegisterScreen()),
      route(Routes.accountStatus, (_) => const AccountStatusScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => ShellScaffold(shell: shell),
        branches: [
          tab(Routes.home, const DashboardScreen()),
          tab(Routes.listings, const ListingsScreen()),
          tab(Routes.reports, const ReportsScreen()),
          tab(Routes.customers, const CustomersScreen()),
          tab(Routes.profile, const ProfileScreen()),
        ],
      ),
      // Pushed screens sit above the tab bar. Fixed paths come before ":id".
      route(Routes.newListing, (_) => const ListingEditorScreen()),
      route(
        '/listings/:id',
        (state) => ListingDetailScreen(id: state.pathParameters['id']!),
      ),
      route(
        '/listings/:id/edit',
        (state) => ListingEditorScreen(listingId: state.pathParameters['id']),
      ),
      route(
        '/listings/:id/analytics',
        (state) => ListingAnalyticsScreen(id: state.pathParameters['id']!),
      ),
      route(Routes.categoryReport, (_) => const CategoryReportScreen()),
      route(
        Routes.ranking,
        (state) => RankingScreen(
          lowEngagement: state.uri.queryParameters['tab'] == 'low',
        ),
      ),
      route(
        '/customers/enquiries/:id',
        (state) => EnquiryDetailScreen(id: state.pathParameters['id']!),
      ),
      route(Routes.newCustomer, (_) => const CustomerFormScreen()),
      route(
        '/customers/book/:id',
        (state) => CustomerDetailScreen(id: state.pathParameters['id']!),
      ),
      route(
        '/customers/book/:id/edit',
        (state) => CustomerFormScreen(customerId: state.pathParameters['id']),
      ),
      route(Routes.notifications, (_) => const NotificationsScreen()),
      route(Routes.editProfile, (_) => const ProfileEditScreen()),
      // Not part of the iPhone app; nothing there leads here.
      if (!StoreRules.subscriptionsRemoved)
        route(Routes.subscription, (_) => const SubscriptionScreen()),
      route(Routes.kyc, (_) => const KycScreen()),
      route(Routes.storeQr, (_) => const StoreQrScreen()),
      route(Routes.metalRates, (_) => const MetalRatesScreen()),
      if (!StoreRules.promotionsRemoved) ...[
        route(Routes.promotions, (_) => const PromotionsScreen()),
        // Before the id route, which would otherwise take "new" for an id.
        route(Routes.newPromotion, (_) => const PromotionFormScreen()),
        route(
          '/profile/promotions/:id',
          (s) => PromotionDetailScreen(id: s.pathParameters['id']!),
        ),
        route(
          '/profile/promotions/:id/edit',
          (s) => PromotionFormScreen(id: s.pathParameters['id']),
        ),
      ],
      route(Routes.settings, (_) => const SettingsScreen()),
      route(Routes.blockedCustomers, (_) => const BlockedCustomersScreen()),
      route(
        Routes.support,
        (state) => SupportScreen(subject: state.uri.queryParameters['subject']),
      ),
      route(
        '/support/requests/:id',
        (state) => SupportRequestScreen(id: state.pathParameters['id']!),
      ),
      route(Routes.privacy, (_) => const LegalScreen(LegalDocument.privacy)),
      route(Routes.terms, (_) => const LegalScreen(LegalDocument.terms)),
      route(Routes.deleteAccount, (_) => const DeleteAccountScreen()),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
