import '../../core/models/address.dart';
import '../../core/models/account.dart';
import '../../core/models/billing.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/crm.dart';
import '../../core/models/kyc.dart';
import '../../core/models/listing.dart';
import '../../core/models/merchant.dart';
import '../../core/models/money.dart';
import '../../core/models/metal_rate.dart';
import '../../core/models/promotion.dart';
import '../../core/models/pricing.dart';
import '../../core/models/registration.dart';
import '../../core/models/reporting.dart';
import '../../core/models/support.dart';
import '../../core/paging/paged_controller.dart';
import '../../core/rules/listing_rules.dart';

// Contracts the UI depends on. Every method throws `AppException`, and none
// takes a merchant id: the server derives it from the authenticated session.

/// Address suggestions while the merchant types.
abstract interface class AddressRepository {
  /// Null when suggestions are switched off. [session] groups one search.
  Future<List<AddressSuggestion>?> suggest(String query, String session);

  Future<PlaceAddress> details(String placeId, String session);
}

abstract interface class AuthRepository {
  Future<void> requestOtp(String phone);

  /// Tells the person where the latest code is to be found.
  String get codeNotice;
  Future<Session> verifyOtp(String phone, String code);

  /// Sends a business registration for MGO to approve.
  Future<void> register(MerchantRegistration registration);
  Future<Session?> restoreSession();

  /// Re-reads the account state of a signed-in number.
  Future<Session> refresh(Session session);
  Future<void> signOut();

  /// Permanently deletes the merchant account, or the registration of a number
  /// that is not yet a merchant, and signs out.
  Future<void> deleteAccount(Session session);
}

abstract interface class MerchantRepository {
  Future<MerchantProfile> getProfile();
  Future<MerchantProfile> updateProfile(MerchantProfile profile);

  /// The code customers scan to open this merchant's store.
  Future<StoreQr> storeQr();
}

abstract interface class KycRepository {
  Future<KycRecord> load();

  /// Sends documents for verification, replacing any rejected ones.
  Future<KycRecord> submit(List<KycUpload> documents);
}

/// The merchant's own metal rates. Without one, MGO's rate is used.
abstract interface class MetalRateRepository {
  Future<List<MetalRateEntry>> list();

  /// Saves the rate and switches it on or off. Null [rate] keeps the saved one.
  Future<MetalRateEntry> save(
    String gradeId, {
    Money? rate,
    required bool useCustom,
  });

  /// Back to MGO's rate, forgetting the merchant's own.
  Future<MetalRateEntry> clear(String gradeId);
}

abstract interface class ConfigRepository {
  Future<AppConfig> load();
}

enum ListingSort {
  newest('Newest first'),
  oldest('Oldest first'),
  performance('Most viewed');

  const ListingSort(this.label);
  final String label;
}

class ListingQuery {
  const ListingQuery({
    this.search = '',
    this.status,
    this.metal,
    this.categoryId,
    this.createdFrom,
    this.sort = ListingSort.newest,
  });

  final String search;
  final ListingStatus? status;
  final MetalType? metal;
  final String? categoryId;
  final DateTime? createdFrom;
  final ListingSort sort;

  bool get isFiltered =>
      search.isNotEmpty ||
      status != null ||
      metal != null ||
      categoryId != null ||
      createdFrom != null;

  int get extraFilterCount =>
      [metal, categoryId, createdFrom].where((v) => v != null).length;

  @override
  bool operator ==(Object other) =>
      other is ListingQuery &&
      other.search == search &&
      other.status == status &&
      other.metal == metal &&
      other.categoryId == categoryId &&
      other.createdFrom == createdFrom &&
      other.sort == sort;

  @override
  int get hashCode =>
      Object.hash(search, status, metal, categoryId, createdFrom, sort);
}

class ListingDetail {
  const ListingDetail({
    required this.listing,
    required this.actions,
    required this.lifetime,
  });

  final Listing listing;
  final List<ActionOption> actions;

  /// Engagement since publication.
  final MetricTotals lifetime;
}

abstract interface class ListingRepository {
  Future<PageResult<ListingPerformance>> fetchPage(
    ListingQuery query,
    int page,
  );
  Future<Map<ListingStatus, int>> statusCounts();
  Future<ListingDetail> getById(String id);

  /// Creates or updates. [submit] sends it to MGO review.
  ///
  /// [expectedUpdatedAt] and [expectedVersion] guard against overwriting a
  /// newer edit. [onProgress] reports photo upload from 0 to 1.
  Future<Listing> save(
    ListingContent content, {
    String? id,
    DateTime? expectedUpdatedAt,
    int? expectedVersion,
    required bool submit,
    void Function(double progress)? onProgress,
  });

  /// The live price for [content], or null when prices are typed by hand.
  Future<PricePreview?> previewPrice(ListingContent content);
  Future<Listing> performAction(String id, ListingAction action);
  Future<void> delete(String id);
}

abstract interface class AnalyticsRepository {
  Future<Overview> overview(ReportFilter filter);
  Future<List<CategoryRow>> categoryBreakdown(
    ReportFilter filter, {
    required bool bySubcategory,
  });
  Future<List<ListingPerformance>> listingPerformance(ReportFilter filter);
  Future<ListingAnalytics> listingAnalytics(
    String listingId,
    ReportFilter filter,
  );
}

class EnquiryQuery {
  const EnquiryQuery({this.search = '', this.status, this.listingId});
  final String search;
  final String? status;
  final String? listingId;

  bool get isFiltered =>
      search.isNotEmpty || status != null || listingId != null;

  @override
  bool operator ==(Object other) =>
      other is EnquiryQuery &&
      other.search == search &&
      other.status == status &&
      other.listingId == listingId;

  @override
  int get hashCode => Object.hash(search, status, listingId);
}

abstract interface class EnquiryRepository {
  Future<PageResult<Enquiry>> fetchPage(EnquiryQuery query, int page);
  Future<Map<String, int>> statusCounts();
  Future<Enquiry> getById(String id);
  Future<Enquiry> updateStatus(String id, String status, {String note = ''});
  Future<Enquiry> addNote(String id, String note);
  Future<Enquiry> setFollowUp(String id, DateTime? at);

  /// Copies the enquirer into the customer book, or links the existing record.
  Future<Customer> saveToCustomerBook(String id);

  /// Hides every enquiry from this enquiry's sender, including later ones, and
  /// tells MGO.
  Future<void> blockSender(String id);
  Future<List<BlockedCustomer>> blockedCustomers();

  /// Brings the person's enquiries back.
  Future<void> unblock(String blockedId);
}

class CustomerQuery {
  const CustomerQuery({
    this.search = '',
    this.tag,
    this.withFollowUpOnly = false,
  });

  final String search;
  final String? tag;
  final bool withFollowUpOnly;

  bool get isFiltered => search.isNotEmpty || tag != null || withFollowUpOnly;

  @override
  bool operator ==(Object other) =>
      other is CustomerQuery &&
      other.search == search &&
      other.tag == tag &&
      other.withFollowUpOnly == withFollowUpOnly;

  @override
  int get hashCode => Object.hash(search, tag, withFollowUpOnly);
}

abstract interface class CustomerRepository {
  Future<PageResult<Customer>> fetchPage(CustomerQuery query, int page);
  Future<Customer> getById(String id);
  Future<Customer?> findByPhone(String phone);
  Future<Customer> create(CustomerInput input);
  Future<Customer> update(String id, CustomerInput input);
  Future<Customer> addNote(String id, String note);
  Future<Customer> setFollowUp(String id, DateTime? at);
  Future<void> delete(String id);
  Future<List<Enquiry>> enquiriesFor(String customerId);

  /// Open follow-ups from enquiries and customers, soonest first.
  Future<List<FollowUp>> followUps();
}

abstract interface class NotificationRepository {
  Future<PageResult<AppNotification>> fetchPage(int page);
  Future<int> unreadCount();
  Future<void> markRead(String id);
  Future<void> markAllRead();
}

abstract interface class SubscriptionRepository {
  Future<Subscription> current();
}

/// Buying plans. The server checks every purchase before the plan starts.
abstract interface class BillingRepository {
  Future<BillingOverview> overview();
  Future<void> confirmApple(String signedTransaction);
  Future<void> confirmGoogle(String purchaseToken);

  /// [token] is Google Play's, given when the merchant chose Razorpay.
  Future<RazorpayOrder> startRazorpay({
    required String planId,
    required BillingCycle cycle,
    required String token,
  });
  Future<void> confirmRazorpay(String paymentId, RazorpayReceipt receipt);
}

/// Paid banners on the MGO home screen.
abstract interface class PromotionRepository {
  Future<PromotionConfig> config();
  Future<List<BannerCampaign>> list();
  Future<BannerCampaign> get(String id);

  /// Creates the banner, or changes [id]. [submit] sends it for review.
  Future<BannerCampaign> save(
    BannerDraft draft, {
    String? id,
    required bool submit,
    String? requestId,
  });
  Future<void> delete(String id);
  Future<SlotAvailability> availability(BannerDraft draft);

  /// Null when area search is unavailable.
  Future<List<AddressSuggestion>?> suggestAreas(String query, String session);
  Future<AreaPoint> area(String placeId, String session);

  /// Keeps a slot while the merchant pays.
  Future<PaymentHold> startPayment(String id);
  Future<void> cancelPayment(String id);

  /// [id] is null for a purchase found while catching up.
  Future<void> confirmApple(String signedTransaction, {String? id});
  Future<void> confirmGoogle(
    String purchaseToken, {
    required String productId,
    String? id,
  });
  Future<RazorpayOrder> startRazorpay(String id, {required String token});
  Future<void> confirmRazorpay(
    String id,
    String paymentId,
    RazorpayReceipt receipt,
  );
}

abstract interface class SupportRepository {
  /// Returns the reference MGO knows the request by.
  Future<String> createRequest({
    required String subject,
    required String message,
  });

  /// This merchant's requests, newest first.
  Future<List<SupportRequest>> requests();

  Future<SupportRequest> request(String id);
}
