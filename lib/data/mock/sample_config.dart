import '../../core/models/account.dart';
import '../../core/models/catalog_config.dart';
import '../../core/models/listing.dart';
import '../../core/models/money.dart';
import '../../core/models/tone.dart';
import '../../core/utils/clock.dart';

// Stand-in for configuration the backend will serve.

const _categoryKinds = {
  'rings': ('Rings', ['Engagement', 'Wedding band', 'Cocktail', 'Daily wear']),
  'necklaces': ('Necklaces & Chains', ['Temple', 'Bridal', 'Daily wear']),
  'bangles': ('Bangles & Bracelets', ['Kada', 'Bracelet', 'Bangle set']),
  'earrings': ('Earrings', ['Jhumka', 'Studs', 'Drops']),
  'coins': ('Coins & Bars', ['Coin', 'Bar']),
};

String sampleCategoryId(MetalType metal, String kind) => '${metal.name}-$kind';

List<Category> _categories() => [
  for (final metal in MetalType.values)
    for (final entry in _categoryKinds.entries)
      if (!(metal == MetalType.diamond && entry.key == 'coins'))
        Category(
          id: sampleCategoryId(metal, entry.key),
          name: entry.value.$1,
          metal: metal,
          subcategories: [
            for (final (index, name) in entry.value.$2.indexed)
              Subcategory('${metal.name}-${entry.key}-$index', name),
          ],
        ),
];

List<Option> _options(List<String> values) => [
  for (final v in values) Option(v, v),
];

const _purities = {
  MetalType.gold: ['24K', '22K', '18K', '14K'],
  MetalType.silver: ['999', '925'],
  MetalType.platinum: ['PT950', 'PT900'],
  MetalType.diamond: ['18K', '14K', 'PT950'],
};

ListingFormSchema _schema(MetalType metal) => ListingFormSchema(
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
      ListingField.purity,
      kind: FieldKind.choice,
      required: true,
      options: _options(_purities[metal]!),
    ),
    const FieldSpec(
      ListingField.weight,
      kind: FieldKind.decimal,
      required: true,
      hint: '0.000',
    ),
    if (metal == MetalType.diamond) ...[
      const FieldSpec(
        ListingField.diamondType,
        kind: FieldKind.choice,
        required: true,
        options: [
          Option('NATURAL', 'Natural'),
          Option('LAB_GROWN', 'Lab grown'),
        ],
      ),
      FieldSpec(
        ListingField.shape,
        kind: FieldKind.choice,
        required: true,
        options: _options(['Round', 'Princess', 'Oval', 'Emerald', 'Pear']),
      ),
      FieldSpec(
        ListingField.clarity,
        kind: FieldKind.choice,
        required: true,
        options: _options(['IF', 'VVS1', 'VVS2', 'VS1', 'VS2', 'SI1']),
      ),
      const FieldSpec(
        ListingField.carat,
        kind: FieldKind.decimal,
        required: true,
        hint: '0.00',
      ),
      const FieldSpec(
        ListingField.numberOfDiamonds,
        kind: FieldKind.integer,
        required: true,
        hint: '1',
      ),
    ],
  ],
  pricing: const [
    FieldSpec(
      ListingField.ornamentPrice,
      kind: FieldKind.money,
      required: true,
    ),
    FieldSpec(ListingField.makingCharges, kind: FieldKind.money),
    FieldSpec(ListingField.wastageCharges, kind: FieldKind.decimal),
    FieldSpec(ListingField.stoneCost, kind: FieldKind.money),
    FieldSpec(ListingField.gstCharges, kind: FieldKind.money),
    FieldSpec(ListingField.overallCost, kind: FieldKind.money, required: true),
    FieldSpec(
      ListingField.expectedSellingPrice,
      kind: FieldKind.money,
      required: true,
    ),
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

AppConfig sampleAppConfig() => AppConfig(
  categories: _categories(),
  schemas: {for (final metal in MetalType.values) metal: _schema(metal)},
  uploadRules: const UploadRules(
    maxImages: 7,
    maxBytes: 5 * 1024 * 1024,
    extensions: ['jpg', 'jpeg', 'png', 'webp'],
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
  enquiryStatuses: const [
    EnquiryStatusDef(
      id: 'new',
      label: 'New',
      tone: Tone.pending,
      next: ['contacted', 'follow_up', 'not_interested', 'closed'],
    ),
    EnquiryStatusDef(
      id: 'contacted',
      label: 'Contacted',
      tone: Tone.paused,
      next: ['follow_up', 'interested', 'not_interested', 'closed'],
    ),
    EnquiryStatusDef(
      id: 'follow_up',
      label: 'Follow-up',
      tone: Tone.booked,
      next: ['contacted', 'interested', 'not_interested', 'closed'],
    ),
    EnquiryStatusDef(
      id: 'interested',
      label: 'Interested',
      tone: Tone.sold,
      next: ['converted', 'follow_up', 'not_interested', 'closed'],
    ),
    EnquiryStatusDef(
      id: 'converted',
      label: 'Converted',
      tone: Tone.success,
      next: ['closed'],
      endsFollowUp: true,
    ),
    EnquiryStatusDef(
      id: 'not_interested',
      label: 'Not interested',
      tone: Tone.danger,
      next: ['follow_up', 'closed'],
      endsFollowUp: true,
    ),
    EnquiryStatusDef(
      id: 'closed',
      label: 'Closed',
      tone: Tone.neutral,
      next: ['follow_up'],
      endsFollowUp: true,
    ),
  ],
  reports: const ReportConfig(
    zone: MerchantTime.ist,
    zoneLabel: 'IST',
    weekStartsOn: DateTime.monday,
    maxCustomDays: 366,
    lowEngagement: LowEngagementRules(
      minViews: 100,
      minTouchRate: 12,
      minContactRate: 1.5,
    ),
  ),
  metrics: const [
    MetricDefinition(
      'Views',
      'A customer opens the listing’s detail page. Search results do not '
          'count.',
    ),
    MetricDefinition(
      'Touches',
      'A meaningful action other than contact, such as browsing photos, '
          'saving or sharing.',
    ),
    MetricDefinition(
      'Contacts',
      'A customer starts a call, WhatsApp message or enquiry from the '
          'listing.',
    ),
    MetricDefinition(
      'Rates',
      'Touch rate is touches ÷ views. Contact rate is contacts ÷ views. A '
          'dash means there is nothing to divide by.',
    ),
  ],
  support: const SupportInfo(
    hours: 'Monday to Saturday, 10 am to 6 pm IST',
    faqs: [
      Faq(
        'How long does listing review take?',
        'MGO reviews submitted listings before customers can see them. You get '
            'a notification with the result.',
      ),
      Faq(
        'Why was my listing rejected?',
        'Open the listing to read MGO’s note, correct it and submit again.',
      ),
      Faq(
        'Which edits need a new review?',
        'Changing metal, purity, weight, diamond details or hallmark sends a '
            'live listing back to review. Price changes do not.',
      ),
      Faq(
        'Can I change my login number?',
        'Contact MGO support. The number identifies your merchant account.',
      ),
    ],
  ),
  customerTags: const ['VIP', 'Bridal', 'Repeat buyer', 'Silver', 'Diamond'],
  customerSources: const ['Walk-in', 'Referral', 'Phone', 'Enquiry', 'Event'],
  exchangeOptions: const [
    Option('OLD', 'Old jewellery'),
    Option('NEW', 'New jewellery'),
  ],
);

/// Sample plans. Real plans, prices and limits come from the backend.
const samplePlans = [
  Plan(
    code: 'SAMPLE_STARTER',
    name: 'Starter',
    monthlyPrice: Money.rupees(999),
    listingLimit: 10,
    features: ['10 live or pending listings', 'Basic reports'],
  ),
  Plan(
    code: 'SAMPLE_GROWTH',
    name: 'Growth',
    monthlyPrice: Money.rupees(2499),
    listingLimit: 30,
    features: [
      '30 live or pending listings',
      'All reports',
      'Customer follow-ups',
    ],
  ),
  Plan(
    code: 'SAMPLE_PREMIUM',
    name: 'Premium',
    monthlyPrice: Money.rupees(5999),
    listingLimit: 100,
    features: [
      '100 live or pending listings',
      'All reports',
      'Priority support',
    ],
  ),
];
