import '../../core/errors/app_exception.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/listing.dart';
import '../../core/models/tone.dart';
import '../../core/utils/clock.dart';
import '../../core/utils/formatters.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';

/// Categories, grades, rates and business rules come from the server, so none
/// is built into the app.
class HttpConfigRepository implements ConfigRepository {
  const HttpConfigRepository(this.api);

  final ApiClient api;

  @override
  Future<AppConfig> load() async {
    // Help is reachable before an account is active.
    if (await api.tokens.read() == null) {
      return parseAppConfig({'support': await _publicContact()});
    }
    return parseAppConfig(asMap(await api.get('/merchant/config')));
  }

  Future<Map<String, dynamic>> _publicContact() async {
    try {
      final data = asMap(await api.get('/site-settings/public/contact'));
      return {
        'phone': data['supportPhone'],
        'email': data['supportEmail'],
        'hours': data['businessHours'],
      };
    } on AppException {
      return const {};
    }
  }
}

MetalType? metalFromWire(Object? value) {
  for (final metal in MetalType.values) {
    if (metal.wire == value) return metal;
  }
  return null;
}

AppConfig parseAppConfig(Map<String, dynamic> data) {
  final unsorted = [
    for (final c in asMaps(data['categories']))
      if (metalFromWire(c['metalType']) case final metal?)
        Category(
          id: str(c['id']),
          name: str(c['name']),
          metal: metal,
          subcategories: [
            for (final s in asMaps(c['subcategories']))
              Subcategory(str(s['id']), str(s['name'])),
          ],
        ),
  ];

  // Grouped by metal, keeping the server's order within each.
  final categories = [
    for (final metal in MetalType.values)
      ...unsorted.where((c) => c.metal == metal),
  ];

  // Only grades with a rate can price a listing.
  final grades = <MetalType, List<Option>>{};
  for (final entry in asMaps(data['metals'])) {
    final metal = metalFromWire(entry['metalType']);
    if (metal == null) continue;
    final unit = entry['rateUnit'] == 'PER_CARAT' ? 'ct' : 'g';
    for (final grade in asMaps(entry['grades'])) {
      if (grade['sellingRate'] == null) continue;
      grades
          .putIfAbsent(metal, () => [])
          .add(
            Option(
              str(grade['id']),
              '${str(grade['name'])} · '
              '${Formatters.money(money(grade['customRate'] ?? grade['sellingRate']))}/$unit'
              '${grade['customRate'] != null ? ' (your rate)' : ''}',
            ),
          );
    }
  }

  final charges = asMap(data['charges']);
  final reports = asMap(data['reports']);
  final low = asMap(reports['lowEngagement']);
  final uploads = asMap(data['uploads']);
  final support = asMap(data['support']);
  double number(Object? value, num fallback) =>
      (value is num ? value : fallback).toDouble();
  List<String> strings(Object? value) =>
      value is List ? value.map(str).toList() : const [];

  return AppConfig(
    promotions:
        data['features'] is Map &&
        asMap(data['features'])['promotions'] == true,
    serverPricing: true,
    categories: categories,
    schemas: {
      for (final metal in MetalType.values)
        if (grades.containsKey(metal) &&
            categories.any((c) => c.metal == metal))
          metal: _schema(metal, grades, charges),
    },
    uploadRules: UploadRules(
      maxImages: uploads['maxImages'] as int? ?? 7,
      maxBytes: uploads['maxBytes'] as int? ?? 5 * 1024 * 1024,
      extensions: uploads['extensions'] == null
          ? const ['jpg', 'jpeg', 'png', 'webp']
          : strings(uploads['extensions']),
    ),
    listingTabs: [
      const ListingFilterTab('All', null),
      for (final status in const [
        ListingStatus.approved,
        ListingStatus.pending,
        ListingStatus.draft,
        ListingStatus.rejected,
        ListingStatus.shelved,
        ListingStatus.hold,
        ListingStatus.sold,
        ListingStatus.hidden,
      ])
        ListingFilterTab(status.label, status),
    ],
    enquiryStatuses: [
      for (final s in asMaps(data['enquiryStatuses']))
        EnquiryStatusDef(
          id: str(s['id']),
          label: str(s['label']),
          tone: Tone.values.asNameMap()[s['tone']] ?? Tone.neutral,
          next: strings(s['next']),
          endsFollowUp: s['endsFollowUp'] == true,
        ),
    ],
    reports: ReportConfig(
      zone: MerchantTime(
        Duration(minutes: reports['utcOffsetMinutes'] as int? ?? 330),
      ),
      zoneLabel: reports['timezoneLabel'] as String? ?? 'IST',
      weekStartsOn: reports['weekStartsOn'] as int? ?? DateTime.monday,
      maxCustomDays: reports['maxCustomDays'] as int? ?? 366,
      lowEngagement: LowEngagementRules(
        minViews: low['minViews'] as int? ?? 100,
        minTouchRate: number(low['minTouchRate'], 12),
        minContactRate: number(low['minContactRate'], 1.5),
      ),
    ),
    metrics: [
      for (final m in asMaps(data['metrics']))
        MetricDefinition(str(m['name']), str(m['description'])),
    ],
    support: SupportInfo(
      hours: str(support['hours']),
      phone: str(support['phone']),
      email: str(support['email']),
      faqs: [
        for (final f in asMaps(support['faqs']))
          Faq(str(f['question']), str(f['answer'])),
      ],
    ),
    customerTags: strings(data['customerTags']),
    customerSources: strings(data['customerSources']),
    // Exchange is not offered on merchant listings yet.
    exchangeOptions: const [],
  );
}

/// The diamond or gold that may be set into another metal.
const _companions = {
  MetalType.diamond: MetalType.gold,
  MetalType.platinum: MetalType.diamond,
};

ListingFormSchema _schema(
  MetalType metal,
  Map<MetalType, List<Option>> grades,
  Map<String, dynamic> charges,
) {
  final diamond = metal == MetalType.diamond;
  final companion = _companions[metal];
  final percent = charges['wastageMaxPercent'] as num? ?? 30;
  final gst = charges['gstMaxPercent'] as num? ?? 28;
  final making = charges['makingMaxPercentOfMetal'] as num? ?? 30;
  return ListingFormSchema(
    details: [
      const FieldSpec(
        ListingField.productName,
        required: true,
        maxLength: 120,
        hint: 'For example, Antique Jhumka Earrings',
      ),
      const FieldSpec(
        ListingField.productDescription,
        kind: FieldKind.multiline,
        required: true,
        maxLength: 1000,
        hint: 'Design, finish and what is included',
      ),
      FieldSpec(
        ListingField.gradeId,
        kind: FieldKind.choice,
        required: true,
        options: grades[metal]!,
        labelOverride: diamond ? 'Diamond grade' : 'Grade and today’s rate',
      ),
      FieldSpec(
        ListingField.weight,
        kind: FieldKind.decimal,
        required: true,
        hint: '0.000',
        labelOverride: diamond ? 'Total weight (carats)' : null,
      ),
      if (diamond) ...const [
        FieldSpec(
          ListingField.diamondType,
          kind: FieldKind.choice,
          required: true,
          options: [
            Option('NATURAL', 'Natural'),
            Option('LAB_GROWN', 'Lab grown'),
          ],
        ),
        FieldSpec(
          ListingField.numberOfDiamonds,
          kind: FieldKind.integer,
          required: true,
          hint: '1',
        ),
      ],
      if (companion != null && grades.containsKey(companion)) ...[
        FieldSpec(
          ListingField.secondGradeId,
          kind: FieldKind.choice,
          options: grades[companion]!,
          labelOverride: '${companion.label} used (optional)',
        ),
        FieldSpec(
          ListingField.secondQuantity,
          kind: FieldKind.decimal,
          hint: '0.000',
          labelOverride: companion == MetalType.diamond
              ? 'Diamond weight (carats)'
              : '${companion.label} weight (grams)',
        ),
      ],
    ],
    pricing: [
      FieldSpec(
        ListingField.makingCharges,
        kind: FieldKind.money,
        hint: 'Up to $making% of the metal value',
      ),
      FieldSpec(
        ListingField.wastagePercent,
        kind: FieldKind.decimal,
        max: percent.toDouble(),
      ),
      FieldSpec(
        ListingField.gstPercent,
        kind: FieldKind.decimal,
        max: gst.toDouble(),
        initial: '${charges['gstDefaultPercent'] ?? 3}',
      ),
      const FieldSpec(ListingField.stoneCost, kind: FieldKind.money),
      if (companion != null)
        const FieldSpec(
          ListingField.diamondMakingCharges,
          kind: FieldKind.money,
        ),
      const FieldSpec(ListingField.extraAmount, kind: FieldKind.money),
    ],
    more: const [
      FieldSpec(
        ListingField.condition,
        kind: FieldKind.choice,
        options: [
          Option('EXCELLENT', 'Excellent'),
          Option('GOOD', 'Good'),
          Option('MEDIUM', 'Medium'),
          Option('POOR', 'Poor'),
        ],
      ),
      FieldSpec(ListingField.color, hint: 'For example, Yellow'),
      FieldSpec(ListingField.ageValue, kind: FieldKind.integer),
      FieldSpec(
        ListingField.ageUnit,
        kind: FieldKind.choice,
        options: [Option('MONTHS', 'Months'), Option('YEARS', 'Years')],
      ),
    ],
  );
}
