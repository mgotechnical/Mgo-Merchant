import '../../core/errors/app_exception.dart';
import '../../core/models/account.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/crm.dart';
import '../../core/models/kyc.dart';
import '../../core/models/listing.dart';
import '../../core/models/merchant.dart';
import '../../core/models/pricing.dart';
import '../../core/models/registration.dart';
import '../../core/models/reporting.dart';
import '../../core/models/support.dart';
import '../../core/paging/paged_controller.dart';
import '../../core/rules/listing_rules.dart';
import '../../core/rules/report_rules.dart';
import '../repositories/repositories.dart';
import 'mock_store.dart';
import 'sample_config.dart';
import 'sample_scenario.dart';

const listingPageSize = 10;
const crmPageSize = 15;

/// Adds latency and the failures selected by the sample scenario.
class MockBackend {
  MockBackend(this.store, this.scenario, this.latency);

  final MockStore store;
  final SampleScenario scenario;
  final Duration latency;

  Future<T> run<T>(T Function() body, {bool analytics = false}) async {
    final wait = scenario == SampleScenario.slow ? latency * 8 : latency;
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    if (scenario == SampleScenario.offline) {
      throw const AppException(
        AppErrorKind.network,
        'You appear to be offline. Check your connection and try again.',
      );
    }
    if (scenario == SampleScenario.error ||
        scenario == SampleScenario.partial && analytics) {
      throw const AppException(
        AppErrorKind.unknown,
        'MGO could not load this right now. Please try again.',
      );
    }
    return body();
  }
}

Never _notFound(String what) => throw AppException(
  AppErrorKind.notFound,
  'This $what is no longer available.',
);

bool _matches(String search, List<String> values) {
  final needle = search.trim().toLowerCase();
  return needle.isEmpty || values.any((v) => v.toLowerCase().contains(needle));
}

class MockConfigRepository implements ConfigRepository {
  const MockConfigRepository();

  @override
  Future<AppConfig> load() async => sampleAppConfig();
}

class MockMerchantRepository implements MerchantRepository {
  const MockMerchantRepository(this.backend);
  final MockBackend backend;

  @override
  Future<MerchantProfile> getProfile() =>
      backend.run(() => backend.store.profile);

  @override
  Future<StoreQr> storeQr() => backend.run(
    () => const StoreQr(
      code: 'SAMPLE01',
      link: 'https://example.invalid/m/SAMPLE01',
    ),
  );

  @override
  Future<MerchantProfile> updateProfile(MerchantProfile profile) =>
      backend.run(() {
        if (profile.businessName.trim().isEmpty ||
            profile.ownerName.trim().isEmpty) {
          throw const AppException(
            AppErrorKind.validation,
            'Business name and owner name are required.',
          );
        }
        return backend.store.profile = profile;
      });
}

class MockKycRepository implements KycRepository {
  const MockKycRepository(this.backend);
  final MockBackend backend;

  MockStore get _store => backend.store;

  KycRecord _record() {
    final status = _store.profile.kycStatus;
    return KycRecord(
      status: status,
      documents:
          _store.kycDocuments ??
          [
            if (status != KycStatus.notSubmitted)
              KycDocument(id: 'k-1', name: 'PAN card', status: status),
          ],
    );
  }

  @override
  Future<KycRecord> load() => backend.run(_record);

  @override
  Future<KycRecord> submit(List<KycUpload> documents) => backend.run(() {
    if (!_record().canSubmit) {
      throw const AppException(
        AppErrorKind.forbidden,
        'Your documents are already with MGO.',
      );
    }
    if (documents.isEmpty || documents.length > maxKycDocuments) {
      throw const AppException(
        AppErrorKind.validation,
        'Add between 1 and $maxKycDocuments documents.',
      );
    }
    _store.profile = _store.profile.copyWith(kycStatus: KycStatus.pending);
    _store.kycDocuments = [
      for (final (index, upload) in documents.indexed)
        KycDocument(
          id: 'k-${index + 1}',
          name: upload.name,
          status: KycStatus.pending,
          image: upload.file,
        ),
    ];
    return _record();
  });
}

class MockListingRepository implements ListingRepository {
  MockListingRepository(this.backend) : _config = sampleAppConfig();

  final MockBackend backend;
  final AppConfig _config;

  MockStore get _store => backend.store;

  PublishContext get _context => PublishContext(
    accountStatus: _store.profile.accountStatus,
    kycStatus: _store.profile.kycStatus,
    subscription: _store.subscription(),
  );

  @override
  Future<PricePreview?> previewPrice(ListingContent content) async => null;

  @override
  Future<PageResult<ListingPerformance>> fetchPage(
    ListingQuery query,
    int page,
  ) => backend.run(() {
    final matches = [
      for (final l in _store.listings)
        if ((query.status == null || l.status == query.status) &&
            (query.metal == null || l.content.metal == query.metal) &&
            (query.categoryId == null ||
                l.content.categoryId == query.categoryId) &&
            (query.createdFrom == null ||
                !MockStore.zone
                    .dateOf(l.createdAt)
                    .isBefore(query.createdFrom!)) &&
            _matches(query.search, [
              l.productName,
              l.code,
              l.purity,
              l.content.metal?.label ?? '',
              _config.categoryName(l.content.categoryId),
            ]))
          ListingPerformance(l, _store.lifetime(l)),
    ];
    matches.sort(
      (a, b) => switch (query.sort) {
        ListingSort.newest => b.listing.createdAt.compareTo(
          a.listing.createdAt,
        ),
        ListingSort.oldest => a.listing.createdAt.compareTo(
          b.listing.createdAt,
        ),
        ListingSort.performance => b.totals.views.compareTo(a.totals.views),
      },
    );
    return PageResult.slice(matches, page, listingPageSize);
  });

  @override
  Future<Map<ListingStatus, int>> statusCounts() => backend.run(() {
    final counts = <ListingStatus, int>{};
    for (final l in _store.listings) {
      counts[l.status] = (counts[l.status] ?? 0) + 1;
    }
    return counts;
  });

  ListingDetail _detail(Listing listing) => ListingDetail(
    listing: listing,
    actions: ListingActionPolicy.actionsFor(listing, _context),
    lifetime: _store.lifetime(listing),
  );

  @override
  Future<ListingDetail> getById(String id) =>
      backend.run(() => _detail(_store.listing(id) ?? _notFound('listing')));

  void _validate(ListingContent content, {required bool forSubmit}) {
    final errors = ListingValidator.validate(
      content,
      _config,
      forSubmit: forSubmit,
    );
    for (final image in content.images.whereType<FileImageRef>()) {
      final problem = ListingValidator.checkImage(
        image.path,
        image.sizeBytes,
        _config.uploadRules,
      );
      if (problem != null) errors[ErrorKeys.images] = problem;
    }
    if (errors.isNotEmpty) {
      throw AppException(
        AppErrorKind.validation,
        errors.values.first,
        fieldErrors: errors,
      );
    }
  }

  void _requirePublishable({
    required bool alreadyCounted,
    required ListingContent content,
  }) {
    final blocker = _context.publishBlocker(
      alreadyCounted: alreadyCounted,
      content: content,
    );
    if (blocker != null) {
      throw AppException(AppErrorKind.forbidden, blocker);
    }
  }

  void _notifySubmitted(Listing listing) {
    final now = _store.clock.nowUtc();
    _store.notifications.insert(
      0,
      AppNotification(
        id: _store.nextId('n'),
        type: NotificationType.listingSubmitted,
        title: 'Sent for review',
        body: '${listing.productName} is waiting for MGO review.',
        createdAt: now,
        route: '/listings/${listing.id}',
      ),
    );
  }

  @override
  Future<Listing> save(
    ListingContent content, {
    String? id,
    DateTime? expectedUpdatedAt,
    required bool submit,
    int? expectedVersion,
    void Function(double progress)? onProgress,
  }) => backend.run(() {
    final now = _store.clock.nowUtc();
    if (id == null) {
      _validate(content, forSubmit: submit);
      if (submit) {
        _requirePublishable(alreadyCounted: false, content: content);
      }
      final newId = _store.nextId('l');
      final listing = Listing(
        id: newId,
        code: 'MGO-L-${newId.substring(2)}',
        status: submit ? ListingStatus.pending : ListingStatus.draft,
        content: content,
        createdAt: now,
        updatedAt: now,
      );
      _store.listings.insert(0, listing);
      if (submit) _notifySubmitted(listing);
      return listing;
    }

    final current = _store.listing(id) ?? _notFound('listing');
    if (expectedUpdatedAt != null && current.updatedAt != expectedUpdatedAt) {
      throw const AppException(
        AppErrorKind.conflict,
        'This listing changed after you opened it.',
      );
    }
    const locked = {
      ListingStatus.hold,
      ListingStatus.sold,
      ListingStatus.hidden,
      ListingStatus.unknown,
    };
    if (locked.contains(current.status)) {
      throw AppException(
        AppErrorKind.forbidden,
        '${current.status.label} listings cannot be edited.',
      );
    }
    final editable =
        current.status == ListingStatus.draft ||
        current.status == ListingStatus.rejected;
    // Live, paused and pending listings must stay complete.
    _validate(content, forSubmit: submit || !editable);
    final ListingStatus status;
    if (!editable && content.goldMilligrams != current.content.goldMilligrams) {
      final heavy = PublishContext.goldBlocker(_store.subscription(), content);
      if (heavy != null) throw AppException(AppErrorKind.forbidden, heavy);
    }
    if (editable) {
      if (submit) {
        _requirePublishable(alreadyCounted: false, content: content);
      }
      status = submit ? ListingStatus.pending : current.status;
    } else {
      status = ListingActionPolicy.requiresReview(current, content)
          ? ListingStatus.pending
          : current.status;
    }
    final updated = current.copyWith(
      content: content,
      status: status,
      updatedAt: now,
      clearAdminNote: status == ListingStatus.pending,
    );
    _replace(updated);
    if (status == ListingStatus.pending && current.status != status) {
      _notifySubmitted(updated);
    }
    return updated;
  });

  void _replace(Listing listing) {
    final index = _store.listings.indexWhere((l) => l.id == listing.id);
    _store.listings[index] = listing;
  }

  @override
  Future<Listing> performAction(String id, ListingAction action) =>
      backend.run(() {
        final current = _store.listing(id) ?? _notFound('listing');
        final target = switch (action) {
          ListingAction.submit => ListingStatus.pending,
          ListingAction.withdraw => ListingStatus.draft,
          ListingAction.pause => ListingStatus.shelved,
          ListingAction.resume => ListingStatus.approved,
          ListingAction.markSold => ListingStatus.sold,
          _ => throw const AppException(
            AppErrorKind.validation,
            'That action does not change the listing status.',
          ),
        };
        // A retried request must not fail or apply twice.
        if (current.status == target) return current;

        final option = ListingActionPolicy.actionsFor(
          current,
          _context,
        ).where((o) => o.action == action).firstOrNull;
        if (option == null || !option.enabled) {
          throw AppException(
            AppErrorKind.forbidden,
            option?.blockedReason ??
                'That action is not available for this listing.',
          );
        }
        if (action == ListingAction.submit) {
          _validate(current.content, forSubmit: true);
        }
        final updated = current.copyWith(
          status: target,
          updatedAt: _store.clock.nowUtc(),
          clearAdminNote: target == ListingStatus.pending,
        );
        _replace(updated);
        if (target == ListingStatus.pending) _notifySubmitted(updated);
        return updated;
      });

  @override
  Future<void> delete(String id) => backend.run(() {
    final current = _store.listing(id);
    if (current == null) return;
    if (current.hasBookingHistory ||
        current.status == ListingStatus.hold ||
        current.status == ListingStatus.sold) {
      throw const AppException(
        AppErrorKind.forbidden,
        'Listings with bookings or sales cannot be deleted.',
      );
    }
    _store.listings.removeWhere((l) => l.id == id);
    _store.traffic.remove(id);
  });
}

class MockAnalyticsRepository implements AnalyticsRepository {
  MockAnalyticsRepository(this.backend) : _config = sampleAppConfig();

  final MockBackend backend;
  final AppConfig _config;

  MockStore get _store => backend.store;

  DateRange _range(ReportFilter filter) => DateRangeResolver.resolve(
    filter.preset,
    _config.reports.zone.today(_store.clock),
    weekStartsOn: _config.reports.weekStartsOn,
    custom: filter.customRange,
  );

  List<Listing> _scope(ReportFilter filter) => [
    for (final l in _store.listings)
      if (l.publishedAt != null &&
          (filter.metal == null || l.content.metal == filter.metal) &&
          (filter.categoryId == null ||
              l.content.categoryId == filter.categoryId) &&
          (filter.subcategoryId == null ||
              l.content.subcategoryId == filter.subcategoryId) &&
          (filter.listingId == null || l.id == filter.listingId) &&
          (filter.status == null || l.status == filter.status))
        l,
  ];

  MetricTotals _sum(List<Listing> listings, DateRange range) => listings.fold(
    MetricTotals.zero,
    (total, l) => total + _store.totalsFor(l, range),
  );

  Trend _trend(List<Listing> listings, DateRange range) {
    final granularity = DateRangeResolver.granularityFor(range.days);
    final buckets = <DateTime, MetricTotals>{};
    var date = range.start;
    while (!date.isAfter(range.end)) {
      final key = switch (granularity) {
        Granularity.day => date,
        Granularity.week => date.subtract(
          Duration(days: (date.weekday - _config.reports.weekStartsOn + 7) % 7),
        ),
        Granularity.month => DateTime.utc(date.year, date.month),
      };
      var day = MetricTotals.zero;
      for (final l in listings) {
        day += _store.eventsOn(l, date);
      }
      buckets[key] = (buckets[key] ?? MetricTotals.zero) + day;
      date = date.add(const Duration(days: 1));
    }
    return Trend(granularity, [
      for (final e in buckets.entries) TrendPoint(e.key, e.value),
    ]);
  }

  @override
  Future<Overview> overview(ReportFilter filter) =>
      backend.run(analytics: true, () {
        final range = _range(filter);
        final listings = _scope(filter);
        return Overview(
          range: range,
          totals: _sum(listings, range),
          previous: _sum(listings, DateRangeResolver.previous(range)),
          trend: _trend(listings, range),
          asOf: _store.clock.nowUtc(),
        );
      });

  @override
  Future<List<CategoryRow>> categoryBreakdown(
    ReportFilter filter, {
    required bool bySubcategory,
  }) => backend.run(analytics: true, () {
    final range = _range(filter);
    final groups = <String, List<Listing>>{};
    for (final l in _scope(filter)) {
      final key = bySubcategory
          ? l.content.subcategoryId ?? ''
          : l.content.categoryId ?? '';
      groups.putIfAbsent(key, () => []).add(l);
    }
    return [
      for (final entry in groups.entries)
        CategoryRow(
          id: entry.key,
          name: bySubcategory
              ? _config.subcategoryName(filter.categoryId, entry.key) ??
                    'No subcategory'
              : '${entry.value.first.content.metal!.label} · '
                    '${_config.categoryName(entry.key)}',
          listings: entry.value.length,
          totals: _sum(entry.value, range),
        ),
    ]..sort((a, b) => b.totals.views.compareTo(a.totals.views));
  });

  @override
  Future<List<ListingPerformance>> listingPerformance(ReportFilter filter) =>
      backend.run(analytics: true, () {
        final range = _range(filter);
        return [
          for (final l in _scope(filter))
            // Listings with no activity in the period are still reported
            // while they are live.
            if (l.status == ListingStatus.approved ||
                !_store.totalsFor(l, range).isEmpty)
              ListingPerformance(l, _store.totalsFor(l, range)),
        ];
      });

  @override
  Future<ListingAnalytics> listingAnalytics(
    String listingId,
    ReportFilter filter,
  ) => backend.run(analytics: true, () {
    final listing = _store.listing(listingId) ?? _notFound('listing');
    final range = _range(filter);
    final totals = _store.totalsFor(listing, range);
    return ListingAnalytics(
      listing: listing,
      range: range,
      totals: totals,
      trend: _trend([listing], range),
      touchBreakdown: _split(totals.touches, const {
        'Photo gallery': 55,
        'Saved to favourites': 22,
        'Shared': 9,
        'Read details': 14,
      }),
      contactBreakdown: _split(totals.contacts, const {
        'Call': 45,
        'WhatsApp': 40,
        'Enquiry form': 15,
      }),
      asOf: _store.clock.nowUtc(),
    );
  });

  /// Splits [total] by percentage; the first entry absorbs rounding.
  static Map<String, int> _split(int total, Map<String, int> shares) {
    final result = {
      for (final e in shares.entries) e.key: total * e.value ~/ 100,
    };
    final first = shares.keys.first;
    result[first] =
        result[first]! + total - result.values.fold(0, (a, b) => a + b);
    return result;
  }
}

class MockEnquiryRepository implements EnquiryRepository {
  MockEnquiryRepository(this.backend) : _config = sampleAppConfig();

  final MockBackend backend;
  final AppConfig _config;

  MockStore get _store => backend.store;

  int _index(String id) {
    final index = _store.enquiries.indexWhere((e) => e.id == id);
    if (index < 0) _notFound('enquiry');
    return index;
  }

  @override
  Future<PageResult<Enquiry>> fetchPage(EnquiryQuery query, int page) =>
      backend.run(() {
        final matches = [
          for (final e in _store.enquiries)
            if ((query.status == null || e.status == query.status) &&
                (query.listingId == null || e.listingId == query.listingId) &&
                _matches(query.search, [
                  e.customerName,
                  e.phone,
                  e.listingName ?? '',
                ]))
              e,
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return PageResult.slice(matches, page, crmPageSize);
      });

  @override
  Future<Map<String, int>> statusCounts() => backend.run(() {
    final counts = <String, int>{};
    for (final e in _store.enquiries) {
      counts[e.status] = (counts[e.status] ?? 0) + 1;
    }
    return counts;
  });

  @override
  Future<Enquiry> getById(String id) =>
      backend.run(() => _store.enquiries[_index(id)]);

  @override
  Future<Enquiry> updateStatus(String id, String status, {String note = ''}) =>
      backend.run(() {
        final index = _index(id);
        final current = _store.enquiries[index];
        final text = note.trim();
        if (current.status == status && text.isEmpty) return current;
        if (current.status != status &&
            !_config.enquiryStatus(current.status).next.contains(status)) {
          throw const AppException(
            AppErrorKind.forbidden,
            'That status change is not allowed.',
          );
        }
        final changed = current.status != status;
        return _store.enquiries[index] = current.copyWith(
          status: status,
          clearFollowUp: _config.enquiryStatus(status).endsFollowUp,
          history: [
            ...current.history,
            EnquiryEvent(
              at: _store.clock.nowUtc(),
              actor: 'You',
              fromStatus: changed ? current.status : null,
              toStatus: changed ? status : null,
              note: text.isEmpty ? null : text,
            ),
          ],
        );
      });

  @override
  Future<Enquiry> addNote(String id, String note) => backend.run(() {
    final index = _index(id);
    final current = _store.enquiries[index];
    if (note.trim().isEmpty) {
      throw const AppException(AppErrorKind.validation, 'Write a note first.');
    }
    return _store.enquiries[index] = current.copyWith(
      history: [
        ...current.history,
        EnquiryEvent(
          at: _store.clock.nowUtc(),
          actor: 'You',
          note: note.trim(),
        ),
      ],
    );
  });

  @override
  Future<Enquiry> setFollowUp(String id, DateTime? at) => backend.run(() {
    final index = _index(id);
    return _store.enquiries[index] = _store.enquiries[index].copyWith(
      followUp: at,
      clearFollowUp: at == null,
    );
  });

  @override
  Future<Customer> saveToCustomerBook(String id) => backend.run(() {
    final index = _index(id);
    final enquiry = _store.enquiries[index];
    var customer = _store.customers
        .where((c) => c.phone == enquiry.phone)
        .firstOrNull;
    if (customer == null) {
      customer = Customer(
        id: _store.nextId('c'),
        name: enquiry.customerName,
        phone: enquiry.phone,
        source: 'Enquiry',
        isSample: enquiry.isSample,
        createdAt: _store.clock.nowUtc(),
      );
      _store.customers.add(customer);
    }
    _store.enquiries[index] = enquiry.copyWith(customerId: customer.id);
    return customer;
  });

  @override
  Future<void> blockSender(String id) => backend.run(() {
    final enquiry = _store.enquiries[_index(id)];
    bool theirs(Enquiry e) => e.phone == enquiry.phone;
    _store.hiddenEnquiries.addAll(_store.enquiries.where(theirs));
    _store.enquiries.removeWhere(theirs);
    _store.blocked.insert(
      0,
      BlockedCustomer(
        id: _store.nextId('b'),
        name: enquiry.customerName,
        phone: enquiry.phone,
        blockedAt: _store.clock.nowUtc(),
      ),
    );
  });

  @override
  Future<List<BlockedCustomer>> blockedCustomers() =>
      backend.run(() => List.of(_store.blocked));

  @override
  Future<void> unblock(String blockedId) => backend.run(() {
    final index = _store.blocked.indexWhere((b) => b.id == blockedId);
    if (index < 0) _notFound('blocked customer');
    final phone = _store.blocked.removeAt(index).phone;
    bool theirs(Enquiry e) => e.phone == phone;
    _store.enquiries.addAll(_store.hiddenEnquiries.where(theirs));
    _store.hiddenEnquiries.removeWhere(theirs);
  });
}

class MockCustomerRepository implements CustomerRepository {
  const MockCustomerRepository(this.backend);

  final MockBackend backend;

  MockStore get _store => backend.store;

  int _index(String id) {
    final index = _store.customers.indexWhere((c) => c.id == id);
    if (index < 0) _notFound('customer');
    return index;
  }

  @override
  Future<PageResult<Customer>> fetchPage(CustomerQuery query, int page) =>
      backend.run(() {
        final matches = [
          for (final c in _store.customers)
            if ((query.tag == null || c.tags.contains(query.tag)) &&
                (!query.withFollowUpOnly || c.followUp != null) &&
                _matches(query.search, [c.name, c.phone, c.city, c.email]))
              c,
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return PageResult.slice(matches, page, crmPageSize);
      });

  @override
  Future<Customer> getById(String id) =>
      backend.run(() => _store.customers[_index(id)]);

  @override
  Future<Customer?> findByPhone(String phone) => backend.run(
    () => _store.customers.where((c) => c.phone == phone).firstOrNull,
  );

  void _validate(CustomerInput input, {String? ignoreId}) {
    final errors = <String, String>{
      if (input.name.trim().isEmpty) 'name': 'Name is required.',
      if (!RegExp(r'^[6-9]\d{9}$').hasMatch(input.phone))
        'phone': 'Enter a valid 10-digit mobile number.',
      if (input.email.isNotEmpty &&
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(input.email))
        'email': 'Enter a valid email address.',
    };
    if (errors.isNotEmpty) {
      throw AppException(
        AppErrorKind.validation,
        errors.values.first,
        fieldErrors: errors,
      );
    }
    final clash = _store.customers.any(
      (c) => c.phone == input.phone && c.id != ignoreId,
    );
    if (clash) {
      throw const AppException(
        AppErrorKind.conflict,
        'A customer with this number is already in your book.',
      );
    }
  }

  List<CustomerNote> _notes(List<CustomerNote> existing, String note) => [
    if (note.trim().isNotEmpty)
      CustomerNote(_store.clock.nowUtc(), note.trim()),
    ...existing,
  ];

  @override
  Future<Customer> create(CustomerInput input) => backend.run(() {
    _validate(input);
    final customer = Customer(
      id: _store.nextId('c'),
      name: input.name.trim(),
      phone: input.phone,
      source: input.source,
      email: input.email.trim(),
      city: input.city.trim(),
      tags: input.tags,
      notes: _notes(const [], input.note),
      createdAt: _store.clock.nowUtc(),
    );
    _store.customers.add(customer);
    return customer;
  });

  @override
  Future<Customer> update(String id, CustomerInput input) => backend.run(() {
    final index = _index(id);
    _validate(input, ignoreId: id);
    final current = _store.customers[index];
    return _store.customers[index] = current.copyWith(
      name: input.name.trim(),
      phone: input.phone,
      source: input.source,
      email: input.email.trim(),
      city: input.city.trim(),
      tags: input.tags,
      notes: _notes(current.notes, input.note),
      // A corrected number is the merchant's own, so it may be dialled.
      isSample: current.isSample && current.phone == input.phone,
    );
  });

  @override
  Future<Customer> addNote(String id, String note) => backend.run(() {
    final index = _index(id);
    if (note.trim().isEmpty) {
      throw const AppException(AppErrorKind.validation, 'Write a note first.');
    }
    final current = _store.customers[index];
    return _store.customers[index] = current.copyWith(
      notes: _notes(current.notes, note),
    );
  });

  @override
  Future<Customer> setFollowUp(String id, DateTime? at) => backend.run(() {
    final index = _index(id);
    return _store.customers[index] = _store.customers[index].copyWith(
      followUp: at,
      clearFollowUp: at == null,
    );
  });

  @override
  Future<void> delete(String id) => backend.run(() {
    _store.customers.removeWhere((c) => c.id == id);
    for (var i = 0; i < _store.enquiries.length; i++) {
      if (_store.enquiries[i].customerId == id) {
        _store.enquiries[i] = _store.enquiries[i].copyWith(clearCustomer: true);
      }
    }
  });

  @override
  Future<List<Enquiry>> enquiriesFor(String customerId) => backend.run(() {
    final customer = _store.customers[_index(customerId)];
    return [
      for (final e in _store.enquiries)
        if (e.customerId == customerId || e.phone == customer.phone) e,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  });

  @override
  Future<List<FollowUp>> followUps() => backend.run(
    () => [
      for (final e in _store.enquiries)
        if (e.followUp != null)
          FollowUp(
            kind: FollowUpKind.enquiry,
            id: e.id,
            name: e.customerName,
            detail: e.listingName ?? 'Enquiry',
            due: e.followUp!,
          ),
      for (final c in _store.customers)
        if (c.followUp != null)
          FollowUp(
            kind: FollowUpKind.customer,
            id: c.id,
            name: c.name,
            detail: 'Customer book',
            due: c.followUp!,
          ),
    ]..sort((a, b) => a.due.compareTo(b.due)),
  );
}

class MockNotificationRepository implements NotificationRepository {
  const MockNotificationRepository(this.backend);

  final MockBackend backend;

  MockStore get _store => backend.store;

  @override
  Future<PageResult<AppNotification>> fetchPage(int page) => backend.run(
    () => PageResult.slice([..._store.notifications], page, crmPageSize),
  );

  @override
  Future<int> unreadCount() =>
      backend.run(() => _store.notifications.where((n) => !n.isRead).length);

  @override
  Future<void> markRead(String id) => backend.run(() {
    final index = _store.notifications.indexWhere((n) => n.id == id);
    if (index >= 0) {
      _store.notifications[index] = _store.notifications[index].markRead(
        _store.clock.nowUtc(),
      );
    }
  });

  @override
  Future<void> markAllRead() => backend.run(() {
    final now = _store.clock.nowUtc();
    for (var i = 0; i < _store.notifications.length; i++) {
      _store.notifications[i] = _store.notifications[i].markRead(now);
    }
  });
}

class MockSubscriptionRepository implements SubscriptionRepository {
  const MockSubscriptionRepository(this.backend);

  final MockBackend backend;

  @override
  Future<Subscription> current() =>
      backend.run(() => backend.store.subscription());
}

class MockSupportRepository implements SupportRepository {
  const MockSupportRepository(this.backend);

  final MockBackend backend;

  @override
  Future<String> createRequest({
    required String subject,
    required String message,
  }) => backend.run(() {
    if (subject.trim().isEmpty || message.trim().length < 10) {
      throw const AppException(
        AppErrorKind.validation,
        'Add a subject and a message of at least 10 characters.',
      );
    }
    final reference = backend.store.nextId('SAMPLE');
    backend.store.supportRequests.insert(
      0,
      SupportRequest(
        id: reference.toLowerCase(),
        reference: reference,
        subject: subject.trim(),
        message: message.trim(),
        status: SupportStatus.open,
        createdAt: backend.store.clock.nowUtc(),
      ),
    );
    return reference;
  });

  @override
  Future<List<SupportRequest>> requests() =>
      backend.run(() => List.of(backend.store.supportRequests));

  @override
  Future<SupportRequest> request(String id) => backend.run(() {
    for (final request in backend.store.supportRequests) {
      if (request.id == id) return request;
    }
    _notFound('request');
  });
}
