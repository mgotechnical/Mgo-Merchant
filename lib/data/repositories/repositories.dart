import '../../core/models/account.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/crm.dart';
import '../../core/models/listing.dart';
import '../../core/models/merchant.dart';
import '../../core/models/reporting.dart';
import '../../core/paging/paged_controller.dart';
import '../../core/rules/listing_rules.dart';

// Contracts the UI depends on. Every method throws `AppException`, and none
// takes a merchant id: the server derives it from the authenticated session.

abstract interface class AuthRepository {
  Future<void> requestOtp(String phone);
  Future<Session> verifyOtp(String phone, String code);
  Future<void> registerInterest({
    required String businessName,
    required String ownerName,
    required String phone,
    required String city,
  });
  Future<Session?> restoreSession();

  /// Re-reads the account state of a signed-in number.
  Future<Session> refresh(Session session);
  Future<void> signOut();
}

abstract interface class MerchantRepository {
  Future<MerchantProfile> getProfile();
  Future<MerchantProfile> updateProfile(MerchantProfile profile);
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
  /// [expectedUpdatedAt] guards against overwriting a newer edit.
  Future<Listing> save(
    ListingContent content, {
    String? id,
    DateTime? expectedUpdatedAt,
    required bool submit,
  });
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
  Future<List<Plan>> plans();
}

abstract interface class SupportRepository {
  Future<String> createRequest({
    required String subject,
    required String message,
  });
}
