abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const otp = '/login/otp';
  static const register = '/register';
  static const accountStatus = '/account-status';
  static const support = '/support';
  static const privacy = '/legal/privacy';
  static const terms = '/legal/terms';
  static const deleteAccount = '/delete-account';

  /// Help, with the subject already written.
  static String supportAbout(String subject) =>
      Uri(path: support, queryParameters: {'subject': subject}).toString();

  static String supportRequest(String id) => '$support/requests/$id';

  static const home = '/home';
  static const listings = '/listings';
  static const reports = '/reports';
  static const customers = '/customers';
  static const profile = '/profile';

  static const newListing = '/listings/new';
  static String listing(String id) => '/listings/$id';
  static String editListing(String id) => '/listings/$id/edit';
  static String listingAnalytics(String id) => '/listings/$id/analytics';

  static const categoryReport = '/reports/categories';
  static const ranking = '/reports/listings';
  static const lowEngagement = '/reports/listings?tab=low';

  static String enquiry(String id) => '/customers/enquiries/$id';
  static const newCustomer = '/customers/book/new';
  static String customer(String id) => '/customers/book/$id';
  static String editCustomer(String id) => '/customers/book/$id/edit';

  static const notifications = '/notifications';
  static const editProfile = '/profile/edit';
  static const subscription = '/profile/subscription';
  static const kyc = '/profile/kyc';
  static const storeQr = '/profile/store-qr';
  static const metalRates = '/profile/metal-rates';
  static const promotions = '/profile/promotions';
  static const newPromotion = '/profile/promotions/new';
  static String promotion(String id) => '/profile/promotions/$id';
  static String editPromotion(String id) => '/profile/promotions/$id/edit';
  static const settings = '/profile/settings';
  static const blockedCustomers = '/profile/settings/blocked';
}
