import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/crm.dart';
import '../../../core/paging/paged_controller.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';

class EnquiryQueryController extends Notifier<EnquiryQuery> {
  @override
  EnquiryQuery build() => const EnquiryQuery();

  void search(String text) =>
      state = EnquiryQuery(search: text, status: state.status);

  void status(String? status) =>
      state = EnquiryQuery(search: state.search, status: status);

  void clear() => state = const EnquiryQuery();
}

final enquiryQueryProvider =
    NotifierProvider<EnquiryQueryController, EnquiryQuery>(
      EnquiryQueryController.new,
    );

class EnquiryListController extends PagedController<Enquiry> {
  @override
  void watchQuery() {
    ref
      ..watch(enquiryQueryProvider)
      ..watch(dataRevisionProvider)
      ..watch(enquiryRepositoryProvider);
  }

  @override
  Future<PageResult<Enquiry>> fetch(int page) => ref
      .read(enquiryRepositoryProvider)
      .fetchPage(ref.read(enquiryQueryProvider), page);
}

final enquiryListProvider =
    NotifierProvider<EnquiryListController, PagedState<Enquiry>>(
      EnquiryListController.new,
    );

final enquiryCountsProvider = FutureProvider<Map<String, int>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(enquiryRepositoryProvider).statusCounts();
});

final blockedCustomersProvider =
    FutureProvider.autoDispose<List<BlockedCustomer>>((ref) {
      ref.watch(dataRevisionProvider);
      return ref.watch(enquiryRepositoryProvider).blockedCustomers();
    });

class CustomerQueryController extends Notifier<CustomerQuery> {
  @override
  CustomerQuery build() => const CustomerQuery();

  void search(String text) => state = CustomerQuery(
    search: text,
    tag: state.tag,
    withFollowUpOnly: state.withFollowUpOnly,
  );

  void tag(String? tag) =>
      state = CustomerQuery(search: state.search, tag: tag);

  void followUpsOnly() =>
      state = CustomerQuery(search: state.search, withFollowUpOnly: true);

  void clear() => state = const CustomerQuery();
}

final customerQueryProvider =
    NotifierProvider<CustomerQueryController, CustomerQuery>(
      CustomerQueryController.new,
    );

class CustomerListController extends PagedController<Customer> {
  @override
  void watchQuery() {
    ref
      ..watch(customerQueryProvider)
      ..watch(dataRevisionProvider)
      ..watch(customerRepositoryProvider);
  }

  @override
  Future<PageResult<Customer>> fetch(int page) => ref
      .read(customerRepositoryProvider)
      .fetchPage(ref.read(customerQueryProvider), page);
}

final customerListProvider =
    NotifierProvider<CustomerListController, PagedState<Customer>>(
      CustomerListController.new,
    );

final enquiryProvider = FutureProvider.autoDispose.family<Enquiry, String>((
  ref,
  id,
) {
  ref.watch(dataRevisionProvider);
  return ref.watch(enquiryRepositoryProvider).getById(id);
});

final customerProvider = FutureProvider.autoDispose.family<Customer, String>((
  ref,
  id,
) {
  ref.watch(dataRevisionProvider);
  return ref.watch(customerRepositoryProvider).getById(id);
});

final customerEnquiriesProvider = FutureProvider.autoDispose
    .family<List<Enquiry>, String>((ref, id) {
      ref.watch(dataRevisionProvider);
      return ref.watch(customerRepositoryProvider).enquiriesFor(id);
    });
