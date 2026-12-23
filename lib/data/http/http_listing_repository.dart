import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/models/listing.dart';
import '../../core/models/money.dart';
import '../../core/models/pricing.dart';
import '../../core/models/reporting.dart';
import '../../core/paging/paged_controller.dart';
import '../../core/rules/listing_rules.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';
import 'listing_mapper.dart';
import 'upload.dart';

const _pageSize = 20;

class HttpListingRepository implements ListingRepository {
  HttpListingRepository(this.api, {required this.shopLocation});

  final ApiClient api;

  /// Where the shop is, or null when the profile has no location yet.
  final Future<(double, double)?> Function() shopLocation;

  /// A save that has not succeeded keeps its key, so trying again after a lost
  /// reply cannot create the listing twice.
  final _pendingKeys = <String, String>{};

  @override
  Future<PageResult<ListingPerformance>> fetchPage(
    ListingQuery query,
    int page,
  ) async {
    final data = asMap(
      await api.get(
        '/merchant/listings',
        query: {
          'search': query.search.trim(),
          'status': query.status?.wire,
          'metal': query.metal?.wire,
          'categoryId': query.categoryId,
          'createdFrom': query.createdFrom?.toUtc().toIso8601String(),
          'sort': query.sort.name,
          'page': page,
          'limit': _pageSize,
        },
      ),
    );
    final paging = asMap(data['pagination']);
    return PageResult(
      items: [
        for (final row in asMaps(data['items']))
          ListingPerformance(
            parseListing(row, api.mediaUrl),
            parseTotals(row['engagement']),
          ),
      ],
      page: page,
      total: intOf(paging['total']),
      hasMore: paging['hasMore'] == true,
    );
  }

  @override
  Future<Map<ListingStatus, int>> statusCounts() async {
    final data = asMap(await api.get('/merchant/listings/status-counts'));
    return {
      for (final e in data.entries)
        ListingStatus.fromWire(e.key): intOf(e.value),
    };
  }

  @override
  Future<ListingDetail> getById(String id) async {
    final data = asMap(await api.get('/merchant/listings/$id'));
    return ListingDetail(
      listing: parseListing(data, api.mediaUrl),
      lifetime: parseTotals(data['engagement']),
      actions: [
        for (final option in asMaps(data['actions']))
          if (_actions[option['action']] case final action?)
            ActionOption(
              action,
              option['enabled'] == true
                  ? null
                  : option['blockedReason'] as String? ?? 'Not available now.',
            ),
      ],
    );
  }

  static const _actions = {
    'EDIT': ListingAction.edit,
    'SUBMIT': ListingAction.submit,
    'WITHDRAW': ListingAction.withdraw,
    'PAUSE': ListingAction.pause,
    'RESUME': ListingAction.resume,
    'MARK_SOLD': ListingAction.markSold,
    'DELETE': ListingAction.delete,
    'CONTACT_SUPPORT': ListingAction.contactSupport,
  };

  @override
  Future<Listing> save(
    ListingContent content, {
    String? id,
    DateTime? expectedUpdatedAt,
    int? expectedVersion,
    required bool submit,
    void Function(double progress)? onProgress,
  }) async {
    final uploads = <String>[];
    final manifest = <String>[
      for (final image in content.images)
        switch (image) {
          NetworkImageRef(:final remotePath?) => remotePath,
          FileImageRef(:final path) => () {
            uploads.add(path);
            return 'new:${uploads.length - 1}';
          }(),
          _ => throw const AppException(
            AppErrorKind.validation,
            'Remove that photo and add it again.',
          ),
        },
    ];
    final payload = jsonEncode({
      ...listingPayload(content, await shopLocation()),
      'imageManifest': manifest,
    });
    final form = await uploadForm(
      fields: {
        'payload': payload,
        'submit': '$submit',
        if (id != null) 'expectedVersion': '${expectedVersion ?? 0}',
      },
      files: [for (final path in uploads) ('productImages', path)],
    );
    void progress(int sent, int total) {
      if (total > 0 && uploads.isNotEmpty) onProgress?.call(sent / total);
    }

    final Object? saved;
    if (id == null) {
      final signature = '$submit|$payload|${uploads.join('|')}';
      final key = _pendingKeys[signature] ??= const Uuid().v4();
      saved = await api.post(
        '/merchant/listings',
        data: form,
        idempotencyKey: key,
        onSendProgress: progress,
      );
      _pendingKeys.remove(signature);
    } else {
      saved = await api.patch(
        '/merchant/listings/$id',
        data: form,
        onSendProgress: progress,
      );
    }
    return parseListing(asMap(saved), api.mediaUrl);
  }

  @override
  Future<PricePreview?> previewPrice(ListingContent content) async {
    final data = asMap(
      await api.post(
        '/merchant/listings/price-preview',
        data: listingPayload(content, null),
      ),
    );
    // "3.00" reads better as "3".
    String percent(String key) {
      final value = double.tryParse(str(data[key])) ?? 0;
      return value == value.roundToDouble() ? '${value.round()}' : '$value';
    }

    final lines = <(String, Money)>[
      for (final (label, key) in [
        ('Metal value', 'metalValue'),
        ('Second metal value', 'secondMetalValue'),
        ('Stone cost', 'stoneCost'),
        ('Making charges', 'makingCharges'),
        ('Diamond making charges', 'diamondMakingCharges'),
        ('Wastage (${percent('wastagePercent')}%)', 'wastageAmount'),
        ('GST (${percent('gstPercent')}%)', 'gstAmount'),
        ('Extra amount', 'extraAmount'),
      ])
        if (money(data[key]).paise > 0) (label, money(data[key])),
    ];
    return PricePreview(
      price: money(data['price']),
      lines: lines,
      rates: [
        for (final rate in asMaps(data['rates']))
          RateUsed(
            gradeName: str(rate['gradeName']),
            rate: money(rate['sellingRate']),
            perCarat: rate['rateUnit'] == 'PER_CARAT',
            date: day(rate['rateDate']),
            custom: rate['isCustomRate'] == true,
          ),
      ],
    );
  }

  @override
  Future<Listing> performAction(String id, ListingAction action) async {
    final wire = _actions.entries.firstWhere((e) => e.value == action).key;
    final data = await api.post(
      '/merchant/listings/$id/actions',
      data: {'action': wire},
      idempotencyKey: const Uuid().v4(),
    );
    return parseListing(asMap(data), api.mediaUrl);
  }

  @override
  Future<void> delete(String id) => api.delete('/merchant/listings/$id');
}
