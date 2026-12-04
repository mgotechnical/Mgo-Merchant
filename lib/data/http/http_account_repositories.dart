import '../../core/errors/app_exception.dart';
import '../../core/models/account.dart';
import '../../core/models/support.dart';
import '../../core/paging/paged_controller.dart';
import '../../core/utils/formatters.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';
import 'notification_mapper.dart';

class HttpNotificationRepository implements NotificationRepository {
  const HttpNotificationRepository(this.api);

  final ApiClient api;

  @override
  Future<PageResult<AppNotification>> fetchPage(int page) async {
    final data = asMap(
      await api.get(
        '/merchant/notifications',
        query: {'page': page, 'limit': 20},
      ),
    );
    final meta = asMap(data['meta']);
    return PageResult(
      items: [for (final row in asMaps(data['data'])) _parse(row)],
      page: page,
      total: intOf(meta['total']),
      hasMore: page < intOf(meta['totalPages']),
    );
  }

  AppNotification _parse(Map<String, dynamic> row) {
    final (type, route) = notificationTarget(asMap(row['dataPayload']));
    return AppNotification(
      id: str(row['id']),
      type: type,
      title: str(row['title']),
      body: str(row['body']),
      createdAt: date(row['createdAt']),
      readAt: dateOrNull(row['readAt']),
      route: route,
    );
  }

  @override
  Future<int> unreadCount() async => intOf(
    asMap(await api.get('/merchant/notifications/unread-count'))['unreadCount'],
  );

  @override
  Future<void> markRead(String id) =>
      api.patch('/merchant/notifications/$id/read');

  @override
  Future<void> markAllRead() => api.patch('/merchant/notifications/read-all');
}

class HttpSubscriptionRepository implements SubscriptionRepository {
  const HttpSubscriptionRepository(this.api);

  final ApiClient api;

  static const _quotaLabel = 'Live or pending listings';

  static Plan _plan(Map<String, dynamic> data) {
    final limit = data['preOwnedListingLimit'] as int?;
    final description = str(data['description']);
    final goldMaxG = double.tryParse(str(data['listingGoldMaxG']));
    final tier = data['audience'] == 'MERCHANT';
    return Plan(
      code: str(data['planCode']),
      name: str(data['planName']),
      monthlyPrice: money(
        data['monthlyOfferPrice'] ?? data['monthlyOriginalPrice'],
      ),
      listingLimit: limit,
      goldMaxG: goldMaxG,
      features: [
        if (tier) goldLimitLabel(goldMaxG),
        limit == null
            ? 'Unlimited listings'
            : '$limit live or pending listings',
        if (description.isNotEmpty) description,
      ],
    );
  }

  @override
  Future<Subscription> current() async {
    final data = asMap(await api.get('/merchant/subscription'));
    final enabled = data['enabled'] == true;
    final used = intOf(asMap(data['usage'])['preOwnedLive']);
    if (data['subscription'] == null) {
      final quota = Quota(_quotaLabel, used, enabled ? 0 : null);
      return Subscription(
        plan: Plan(
          code: Subscription.noPlan,
          name: enabled ? 'No' : 'Open',
          monthlyPrice: money(null),
          listingLimit: quota.limit,
          features: const [],
        ),
        // Without a plan system anyone verified may publish.
        active: !enabled,
        startsOn: null,
        endsOn: null,
        quotas: enabled ? const [] : [quota],
        listingQuota: quota,
      );
    }
    final subscription = asMap(data['subscription']);
    final plan = _plan(asMap(subscription['plan']));
    final quota = Quota(_quotaLabel, used, plan.listingLimit);
    return Subscription(
      plan: plan,
      active: subscription['status'] == 'ACTIVE',
      startsOn: dateOrNull(subscription['startsAt']),
      endsOn: dateOrNull(subscription['endsAt']),
      quotas: [quota],
      listingQuota: quota,
    );
  }
}

class HttpSupportRepository implements SupportRepository {
  const HttpSupportRepository(this.api);

  final ApiClient api;

  static const _statuses = {
    'OPEN': SupportStatus.open,
    'ASSIGNED': SupportStatus.inReview,
    'IN_REVIEW': SupportStatus.inReview,
    'RESOLVED': SupportStatus.resolved,
    'CLOSED': SupportStatus.closed,
    'REJECTED': SupportStatus.rejected,
  };

  static SupportRequest _parse(Map<String, dynamic> row) => SupportRequest(
    id: str(row['id']),
    reference: str(row['reference']),
    subject: str(row['subject']),
    message: str(row['description']),
    status: _statuses[str(row['status'])] ?? SupportStatus.inReview,
    createdAt: date(row['createdAt']),
    replies: [
      for (final reply in asMaps(row['replies']))
        SupportReply(
          message: str(reply['message']),
          sentAt: date(reply['createdAt']),
        ),
    ],
  );

  /// Only an active merchant has an account on the server.
  Future<void> _requireAccount() async {
    if (await api.tokens.read() == null) {
      throw const AppException(
        AppErrorKind.forbidden,
        'Requests can be sent once your merchant account is active. Until '
        'then, please contact MGO by phone.',
      );
    }
  }

  @override
  Future<String> createRequest({
    required String subject,
    required String message,
  }) async {
    if (subject.trim().isEmpty || message.trim().isEmpty) {
      throw const AppException(
        AppErrorKind.validation,
        'Add a subject and a message.',
      );
    }
    await _requireAccount();
    final data = asMap(
      await api.post(
        '/merchant/support',
        data: {'subject': subject.trim(), 'message': message.trim()},
      ),
    );
    return str(data['reference']);
  }

  @override
  Future<List<SupportRequest>> requests() async {
    await _requireAccount();
    return [
      for (final row in asMaps(await api.get('/merchant/support'))) _parse(row),
    ];
  }

  @override
  Future<SupportRequest> request(String id) async {
    await _requireAccount();
    return _parse(asMap(await api.get('/merchant/support/$id')));
  }
}
