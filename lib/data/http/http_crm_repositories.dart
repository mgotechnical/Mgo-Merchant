import '../../core/models/crm.dart';
import '../../core/models/listing.dart';
import '../../core/paging/paged_controller.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';

const _pageSize = 20;

Enquiry parseEnquiry(
  Map<String, dynamic> data,
  String Function(String path) mediaUrl,
) {
  final name = str(data['customerName']);
  final image = data['listingImage'] as String?;
  return Enquiry(
    id: str(data['id']),
    customerName: name,
    phone: str(data['phone']),
    method: ContactMethod.form,
    status: str(data['status']),
    createdAt: date(data['createdAt']),
    listingId: data['listingId'] as String?,
    listingName: data['listingName'] as String?,
    listingImage: image == null ? null : NetworkImageRef(mediaUrl(image)),
    message: data['message'] as String?,
    followUp: dateOrNull(data['followUpAt']),
    customerId: data['customerId'] as String?,
    isSample: false,
    history: [
      for (final h in asMaps(data['history']))
        EnquiryEvent(
          at: date(h['at']),
          actor: switch (h['actor']) {
            'MERCHANT' => 'You',
            'CUSTOMER' => name,
            _ => 'MGO',
          },
          fromStatus: h['fromStatus'] as String?,
          toStatus: h['toStatus'] as String?,
          note: h['note'] as String?,
        ),
    ],
  );
}

Customer parseCustomer(Map<String, dynamic> data) => Customer(
  id: str(data['id']),
  name: str(data['name']),
  phone: str(data['phone']),
  source: str(data['source']),
  email: str(data['email']),
  city: str(data['city']),
  tags: [for (final t in data['tags'] as List? ?? const []) str(t)],
  followUp: dateOrNull(data['followUpAt']),
  createdAt: date(data['createdAt']),
  notes: [
    for (final n in asMaps(data['notes']))
      CustomerNote(date(n['at']), str(n['text'])),
  ],
);

PageResult<T> _page<T>(
  Object? value,
  int page,
  T Function(Map<String, dynamic>) parse,
) {
  final data = asMap(value);
  final paging = asMap(data['pagination']);
  return PageResult(
    items: [for (final row in asMaps(data['items'])) parse(row)],
    page: page,
    total: intOf(paging['total']),
    hasMore: paging['hasMore'] == true,
  );
}

class HttpEnquiryRepository implements EnquiryRepository {
  const HttpEnquiryRepository(this.api);

  final ApiClient api;

  Enquiry _one(Object? data) => parseEnquiry(asMap(data), api.mediaUrl);

  @override
  Future<PageResult<Enquiry>> fetchPage(EnquiryQuery query, int page) async =>
      _page(
        await api.get(
          '/merchant/enquiries',
          query: {
            'search': query.search.trim(),
            'status': query.status,
            'listingId': query.listingId,
            'page': page,
            'limit': _pageSize,
          },
        ),
        page,
        _one,
      );

  @override
  Future<Map<String, int>> statusCounts() async => {
    for (final e in asMap(
      await api.get('/merchant/enquiries/status-counts'),
    ).entries)
      e.key: intOf(e.value),
  };

  @override
  Future<Enquiry> getById(String id) async =>
      _one(await api.get('/merchant/enquiries/$id'));

  @override
  Future<Enquiry> updateStatus(
    String id,
    String status, {
    String note = '',
  }) async => _one(
    await api.patch(
      '/merchant/enquiries/$id',
      data: {'status': status, 'note': note.trim()},
    ),
  );

  @override
  Future<Enquiry> addNote(String id, String note) async => _one(
    await api.post(
      '/merchant/enquiries/$id/notes',
      data: {'note': note.trim()},
    ),
  );

  @override
  Future<Enquiry> setFollowUp(String id, DateTime? at) async => _one(
    await api.put(
      '/merchant/enquiries/$id/follow-up',
      data: {'at': at?.toUtc().toIso8601String()},
    ),
  );

  @override
  Future<Customer> saveToCustomerBook(String id) async =>
      parseCustomer(asMap(await api.post('/merchant/enquiries/$id/customer')));

  @override
  Future<void> blockSender(String id) =>
      api.post('/merchant/enquiries/$id/block');

  @override
  Future<List<BlockedCustomer>> blockedCustomers() async => [
    for (final row in asMaps(await api.get('/merchant/blocked-customers')))
      BlockedCustomer(
        id: str(row['id']),
        name: str(row['name']),
        phone: str(row['phone']),
        blockedAt: date(row['blockedAt']),
      ),
  ];

  @override
  Future<void> unblock(String blockedId) =>
      api.delete('/merchant/blocked-customers/$blockedId');
}

class HttpCustomerRepository implements CustomerRepository {
  const HttpCustomerRepository(this.api);

  final ApiClient api;

  Customer _one(Object? data) => parseCustomer(asMap(data));

  @override
  Future<PageResult<Customer>> fetchPage(CustomerQuery query, int page) async =>
      _page(
        await api.get(
          '/merchant/customers',
          query: {
            'search': query.search.trim(),
            'tag': query.tag,
            'withFollowUp': query.withFollowUpOnly ? true : null,
            'page': page,
            'limit': _pageSize,
          },
        ),
        page,
        _one,
      );

  @override
  Future<Customer> getById(String id) async =>
      _one(await api.get('/merchant/customers/$id'));

  @override
  Future<Customer?> findByPhone(String phone) async {
    // Sent in the body so the number stays out of server access logs.
    final data = await api.post(
      '/merchant/customers/lookup',
      data: {'phone': phone},
    );
    return data == null ? null : _one(data);
  }

  Map<String, dynamic> _body(CustomerInput input) => {
    'name': input.name.trim(),
    'phone': input.phone,
    'source': input.source,
    'email': input.email.trim(),
    'city': input.city.trim(),
    'tags': input.tags,
    'note': input.note.trim(),
  };

  @override
  Future<Customer> create(CustomerInput input) async =>
      _one(await api.post('/merchant/customers', data: _body(input)));

  @override
  Future<Customer> update(String id, CustomerInput input) async =>
      _one(await api.patch('/merchant/customers/$id', data: _body(input)));

  @override
  Future<Customer> addNote(String id, String note) async => _one(
    await api.post(
      '/merchant/customers/$id/notes',
      data: {'note': note.trim()},
    ),
  );

  @override
  Future<Customer> setFollowUp(String id, DateTime? at) async => _one(
    await api.put(
      '/merchant/customers/$id/follow-up',
      data: {'at': at?.toUtc().toIso8601String()},
    ),
  );

  @override
  Future<void> delete(String id) => api.delete('/merchant/customers/$id');

  @override
  Future<List<Enquiry>> enquiriesFor(String customerId) async => [
    for (final row in asMaps(
      await api.get('/merchant/customers/$customerId/enquiries'),
    ))
      parseEnquiry(row, api.mediaUrl),
  ];

  @override
  Future<List<FollowUp>> followUps() async => [
    for (final row in asMaps(await api.get('/merchant/follow-ups')))
      FollowUp(
        kind: row['kind'] == 'customer'
            ? FollowUpKind.customer
            : FollowUpKind.enquiry,
        id: str(row['id']),
        name: str(row['name']),
        detail: str(row['detail']),
        due: date(row['due']),
      ),
  ];
}
