import '../../core/models/account.dart';
import '../../core/models/crm.dart';
import '../../core/models/listing.dart';
import '../../core/models/merchant.dart';
import '../../core/models/money.dart';
import '../../core/models/support.dart';
import 'mock_store.dart';
import 'sample_config.dart';
import 'sample_scenario.dart';

const _gold = MetalType.gold;
const _silver = MetalType.silver;
const _diamond = MetalType.diamond;
const _platinum = MetalType.platinum;
const _ring = JewelleryKind.ring;
const _necklace = JewelleryKind.necklace;
const _bangle = JewelleryKind.bangle;
const _earring = JewelleryKind.earring;
const _coin = JewelleryKind.coin;

const _lowContact = Traffic(34, touchRatio: 0.08, contactRatio: 0.005);

class _Seed {
  const _Seed(
    this.name,
    this.metal,
    this.kind,
    this.purity,
    this.grams,
    this.rupees,
    this.status, {
    this.days = 0,
    this.traffic = const Traffic(12),
    this.note,
    this.booked = false,
  });

  final String name;
  final MetalType metal;
  final JewelleryKind kind;
  final String purity;
  final String grams;
  final int rupees;
  final ListingStatus status;

  /// Days since publication; zero when never published.
  final int days;
  final Traffic traffic;
  final String? note;
  final bool booked;
}

const _live = ListingStatus.approved;
const _pending = ListingStatus.pending;
const _draft = ListingStatus.draft;
const _rejected = ListingStatus.rejected;
const _paused = ListingStatus.shelved;
const _sold = ListingStatus.sold;

// Newest first.
const _seeds = [
  _Seed(
    'Diamond Pendant',
    _diamond,
    _necklace,
    '18K',
    '2.8',
    52500,
    _live,
    days: 15,
    traffic: Traffic(14),
  ),
  _Seed(
    'Peacock Nakshi Haram',
    _gold,
    _necklace,
    '22K',
    '68.3',
    556000,
    _pending,
  ),
  _Seed("Men's Signet Ring", _gold, _ring, '22K', '8.25', 66900, _draft),
  _Seed(
    'Gold Coin 8 g',
    _gold,
    _coin,
    '24K',
    '8',
    69500,
    _live,
    days: 25,
    traffic: Traffic(22, touchRatio: 0.18),
  ),
  _Seed(
    'Daily Wear Gold Chain',
    _gold,
    _necklace,
    '22K',
    '10',
    81500,
    _live,
    days: 40,
    traffic: Traffic(19),
  ),
  _Seed('Sterling Silver Kada', _silver, _bangle, '925', '34', 4800, _pending),
  _Seed(
    'Platinum Rope Chain',
    _platinum,
    _necklace,
    'PT950',
    '18',
    118500,
    _live,
    days: 45,
    traffic: Traffic(8),
  ),
  _Seed(
    'Lightweight Stud Earrings',
    _gold,
    _earring,
    '18K',
    '2.1',
    15800,
    _rejected,
    note: 'Photos are blurred. Upload clear photos that show the hallmark.',
  ),
  _Seed(
    'Oxidised Silver Jhumka',
    _silver,
    _earring,
    '925',
    '18.4',
    2900,
    _live,
    days: 55,
    traffic: Traffic(13),
  ),
  _Seed(
    'Nine-Stone Diamond Studs',
    _diamond,
    _earring,
    '18K',
    '3.1',
    74500,
    _live,
    days: 70,
    traffic: Traffic(18),
  ),
  _Seed(
    'Silver Pooja Coin 20 g',
    _silver,
    _coin,
    '999',
    '20',
    2600,
    _live,
    days: 80,
    traffic: Traffic(11),
  ),
  _Seed(
    'Emerald-cut Diamond Ring',
    _diamond,
    _ring,
    '18K',
    '4.4',
    215000,
    ListingStatus.hidden,
    days: 90,
    traffic: Traffic(10),
    note: 'Hidden while MGO verifies the certificate.',
  ),
  _Seed(
    'Antique Jhumka Earrings',
    _gold,
    _earring,
    '22K',
    '12.8',
    104800,
    _live,
    days: 95,
    traffic: Traffic(31, touchRatio: 0.27, contactRatio: 0.05),
  ),
  _Seed(
    'Platinum Couple Rings',
    _platinum,
    _ring,
    'PT950',
    '11.5',
    79600,
    _live,
    days: 100,
    traffic: Traffic(21),
  ),
  _Seed(
    'Bridal Choker Set',
    _gold,
    _necklace,
    '22K',
    '38.7',
    318000,
    ListingStatus.hold,
    days: 120,
    traffic: Traffic(29),
    booked: true,
  ),
  _Seed(
    'Diamond Tennis Bracelet',
    _diamond,
    _bangle,
    '18K',
    '11.2',
    389000,
    _live,
    days: 130,
    traffic: _lowContact,
  ),
  _Seed(
    'Silver Anklet Pair',
    _silver,
    _bangle,
    '925',
    '62',
    7400,
    _live,
    days: 150,
    traffic: Traffic(16),
  ),
  _Seed(
    'Classic Gold Bangle Pair',
    _gold,
    _bangle,
    '22K',
    '24.2',
    196500,
    _live,
    days: 160,
    traffic: Traffic(27, touchRatio: 0.25, contactRatio: 0.045),
  ),
  _Seed(
    'Platinum Bracelet',
    _platinum,
    _bangle,
    'PT950',
    '14.3',
    94800,
    _pending,
  ),
  _Seed(
    'Kids Gold Bangle',
    _gold,
    _bangle,
    '22K',
    '6',
    49400,
    _paused,
    days: 180,
    traffic: Traffic(9),
  ),
  _Seed(
    'Diamond Halo Ring',
    _diamond,
    _ring,
    '18K',
    '3.6',
    128000,
    _live,
    days: 190,
    traffic: Traffic(35, touchRatio: 0.26, contactRatio: 0.042),
  ),
  _Seed(
    'Temple Lakshmi Necklace',
    _gold,
    _necklace,
    '22K',
    '42.5',
    342000,
    _live,
    days: 210,
    traffic: Traffic(38, touchRatio: 0.28, contactRatio: 0.048),
  ),
  _Seed(
    'Silver Toe Rings Set',
    _silver,
    _ring,
    '925',
    '7.5',
    1150,
    _paused,
    days: 220,
    traffic: Traffic(5),
  ),
  _Seed(
    'Platinum Wedding Band',
    _platinum,
    _ring,
    'PT950',
    '6.2',
    42800,
    _live,
    days: 240,
    traffic: Traffic(15),
  ),
  _Seed(
    'Rose Gold Bracelet',
    _gold,
    _bangle,
    '18K',
    '9.4',
    58700,
    _sold,
    days: 260,
    traffic: Traffic(18),
  ),
  _Seed(
    'Diamond Mangalsutra',
    _diamond,
    _necklace,
    '18K',
    '7.4',
    118000,
    _sold,
    days: 280,
    traffic: Traffic(20),
  ),
  _Seed(
    'Mango Motif Necklace',
    _gold,
    _necklace,
    '22K',
    '31',
    251000,
    _live,
    days: 6,
    traffic: Traffic(0),
  ),
  _Seed(
    'Solitaire-style Gold Ring',
    _gold,
    _ring,
    '18K',
    '4.1',
    31200,
    _live,
    days: 320,
    traffic: Traffic(14),
  ),
  _Seed(
    'Cluster Cocktail Ring',
    _diamond,
    _ring,
    '18K',
    '5.9',
    162000,
    _rejected,
    note: 'The diamond certificate does not match the carat entered.',
  ),
  _Seed(
    'Kasu Mala Heritage Chain',
    _gold,
    _necklace,
    '22K',
    '56',
    452000,
    _live,
    days: 400,
    traffic: _lowContact,
  ),
  _Seed('Silver Pendant Chain', _silver, _necklace, '925', '15', 2250, _draft),
  _Seed(
    'Platinum Solitaire Mount',
    _platinum,
    _ring,
    'PT950',
    '5.1',
    38900,
    _draft,
  ),
];

const _kindKeys = {
  _ring: 'rings',
  _necklace: 'necklaces',
  _bangle: 'bangles',
  _earring: 'earrings',
  _coin: 'coins',
};

/// Every sample phone number starts with this prefix and must never be dialled.
String _samplePhone(int n) => '90000${(10000 + n * 137).toString()}';

void seedStore(MockStore store) {
  final now = store.clock.nowUtc();
  DateTime ago(int days, [int hours = 0]) =>
      now.subtract(Duration(days: days, hours: hours));

  store.profile = MerchantProfile(
    businessName: 'Sri Lakshmi Jewellers (Sample)',
    ownerName: 'Ananya Rao',
    phone: '9000000001',
    email: 'owner@sample-jewellers.example',
    addressLine: '12 Temple Street, Sample Nagar',
    city: 'Hyderabad',
    state: 'Telangana',
    pincode: '500001',
    categoryIds: [
      sampleCategoryId(_gold, 'necklaces'),
      sampleCategoryId(_diamond, 'rings'),
    ],
    accountStatus: AccountStatus.active,
    kycStatus: store.variant == SeedVariant.kycPending
        ? KycStatus.pending
        : KycStatus.approved,
    merchantCode: 'MGO-SAMPLE',
  );

  if (store.variant == SeedVariant.empty) {
    store.notifications.add(
      AppNotification(
        id: 'n-welcome',
        type: NotificationType.security,
        title: 'Welcome to MGO Merchant Hub',
        body: 'Add your first listing to start reaching customers.',
        createdAt: ago(0, 1),
        route: '/listings/new',
      ),
    );
    return;
  }

  for (final (index, seed) in _seeds.indexed) {
    final id = 'l-${index + 1}';
    final price = Money.rupees(seed.rupees).toDecimalString();
    final ornament = Money.rupees(seed.rupees * 86 ~/ 100).toDecimalString();
    final published = seed.days > 0 ? ago(seed.days) : null;
    final updated = switch (seed.status) {
      _ when published == null => ago(1 + index % 5),
      ListingStatus.approved => ago(seed.days ~/ 3),
      _ => ago(3 + index % 9),
    };
    store.listings.add(
      Listing(
        id: id,
        code: 'MGO-L-${1100 - index}',
        status: seed.status,
        adminNote: seed.note,
        hasBookingHistory: seed.booked,
        createdAt:
            published?.subtract(const Duration(days: 2)) ??
            ago(1 + index % 6, index),
        updatedAt: updated,
        publishedAt: published,
        content: ListingContent(
          metal: seed.metal,
          categoryId: sampleCategoryId(seed.metal, _kindKeys[seed.kind]!),
          // Every kind has at least two subcategories.
          subcategoryId:
              '${sampleCategoryId(seed.metal, _kindKeys[seed.kind]!)}-'
              '${index % 2}',
          hasHallmark: seed.metal != _silver || index.isEven,
          openForExchange: false,
          images: [
            for (var v = 0; v < 3; v++) SampleImage(seed.kind, seed.metal, v),
          ],
          values: {
            ListingField.productName: seed.name,
            ListingField.productDescription:
                'Sample listing. ${seed.name} in ${seed.purity} '
                '${seed.metal.label.toLowerCase()}, finished by hand and '
                'supplied with a presentation box.',
            ListingField.purity: seed.purity,
            ListingField.weight: seed.grams,
            ListingField.ornamentPrice: ornament,
            ListingField.overallCost: price,
            ListingField.expectedSellingPrice: price,
            if (seed.metal == _diamond) ...{
              ListingField.diamondType: 'NATURAL',
              ListingField.shape: 'Round',
              ListingField.clarity: 'VS1',
              ListingField.carat: '0.${40 + index}',
              ListingField.numberOfDiamonds: '${1 + index % 9}',
            },
          },
        ),
      ),
    );
    if (published != null) store.traffic[id] = seed.traffic;
  }

  _seedCustomers(store, ago);
  _seedEnquiries(store, ago, now);
  _seedNotifications(store, ago);
}

void _seedCustomers(MockStore store, DateTime Function(int, [int]) ago) {
  const people = [
    ('Priya Sharma', 'Hyderabad', 'Walk-in', ['VIP', 'Bridal']),
    ('Ravi Kumar', 'Secunderabad', 'Referral', ['Repeat buyer']),
    ('Meena Iyer', 'Hyderabad', 'Walk-in', ['Silver']),
    ('Farhan Ali', 'Warangal', 'Phone', <String>[]),
    ('Sunita Reddy', 'Hyderabad', 'Event', ['Diamond', 'VIP']),
    ('Joseph Thomas', 'Karimnagar', 'Walk-in', <String>[]),
    ('Kavya Nair', 'Hyderabad', 'Referral', ['Bridal']),
    ('Arjun Mehta', 'Hyderabad', 'Enquiry', ['Diamond']),
    ('Lakshmi Devi', 'Nizamabad', 'Walk-in', ['Repeat buyer']),
    ('Imran Khan', 'Hyderabad', 'Phone', <String>[]),
    ('Divya Menon', 'Hyderabad', 'Event', ['Silver']),
    ('Suresh Babu', 'Khammam', 'Walk-in', <String>[]),
  ];
  for (final (index, (name, city, source, tags)) in people.indexed) {
    store.customers.add(
      Customer(
        id: 'c-${index + 1}',
        name: name,
        phone: _samplePhone(index + 40),
        city: city,
        source: source,
        tags: tags,
        isSample: true,
        createdAt: ago(5 + index * 11),
        notes: [
          if (index.isEven)
            CustomerNote(
              ago(3 + index),
              'Asked to be told about new ${index % 4 == 0 ? 'bridal' : 'daily wear'} designs.',
            ),
        ],
        followUp: switch (index) {
          0 => ago(0, -3),
          4 => ago(-2),
          8 => ago(1),
          _ => null,
        },
      ),
    );
  }
}

void _seedEnquiries(
  MockStore store,
  DateTime Function(int, [int]) ago,
  DateTime now,
) {
  const rows = [
    // name, listing index, method, status, days ago, hours, message
    (
      'Neha Verma',
      21,
      ContactMethod.form,
      'new',
      0,
      1,
      'Is this available in a 40 g version?',
    ),
    (
      'Kiran Rao',
      20,
      ContactMethod.whatsapp,
      'new',
      0,
      3,
      'Please share the certificate.',
    ),
    ('Pooja Singh', 12, ContactMethod.call, 'new', 0, 6, null),
    (
      'Rahul Das',
      17,
      ContactMethod.form,
      'new',
      1,
      2,
      'What is the final price with GST?',
    ),
    (
      'Anjali Gupta',
      21,
      ContactMethod.chat,
      'contacted',
      1,
      5,
      'Can I visit the store on Sunday?',
    ),
    ('Vikram Shah', 15, ContactMethod.call, 'follow_up', 2, 4, null),
    (
      'Swati Joshi',
      12,
      ContactMethod.whatsapp,
      'interested',
      3,
      1,
      'Looking for a matching necklace too.',
    ),
    (
      'Manoj Pillai',
      23,
      ContactMethod.form,
      'contacted',
      4,
      2,
      'Can the size be changed?',
    ),
    ('Deepa Krishnan', 17, ContactMethod.whatsapp, 'follow_up', 5, 7, null),
    ('Nitin Agarwal', 13, ContactMethod.call, 'converted', 7, 3, null),
    (
      'Rekha Bose',
      16,
      ContactMethod.form,
      'not_interested',
      9,
      1,
      'Is there a lighter design?',
    ),
    ('Sameer Sheikh', 3, ContactMethod.call, 'closed', 11, 5, null),
    (
      'Aishwarya Pai',
      0,
      ContactMethod.whatsapp,
      'new',
      2,
      9,
      'Do you offer exchange on old gold?',
    ),
    (
      'Gopal Yadav',
      29,
      ContactMethod.form,
      'contacted',
      6,
      8,
      'Weight looks different in the photo.',
    ),
    ('Harini Subramanian', 20, ContactMethod.chat, 'interested', 8, 2, null),
    ('Tarun Kapoor', 9, ContactMethod.call, 'closed', 15, 4, null),
    (
      'Bhavana Shetty',
      14,
      ContactMethod.form,
      'converted',
      21,
      6,
      'Need it before a wedding next month.',
    ),
    ('Yusuf Pathan', 4, ContactMethod.whatsapp, 'follow_up', 26, 2, null),
  ];
  for (final (index, row) in rows.indexed) {
    final (name, listingIndex, method, status, days, hours, message) = row;
    final listing = store.listings[listingIndex];
    final created = ago(days, hours);
    final changed = created.add(const Duration(minutes: 40));
    store.enquiries.add(
      Enquiry(
        id: 'e-${index + 1}',
        customerName: name,
        phone: _samplePhone(index + 1),
        method: method,
        status: status,
        createdAt: created,
        listingId: listing.id,
        listingName: listing.productName,
        listingImage: listing.cover,
        message: message,
        followUp: switch (index) {
          5 => now.add(const Duration(hours: 2)),
          8 => now.add(const Duration(days: 1)),
          17 => now.subtract(const Duration(days: 2)),
          _ => null,
        },
        history: [
          EnquiryEvent(at: created, actor: 'Customer', toStatus: 'new'),
          if (status != 'new')
            EnquiryEvent(
              at: changed.isAfter(now) ? now : changed,
              actor: 'You',
              fromStatus: 'new',
              toStatus: status,
              note: status == 'follow_up' ? 'Call back with options.' : null,
            ),
        ],
      ),
    );
  }
}

void _seedNotifications(MockStore store, DateTime Function(int, [int]) ago) {
  String idOf(String name) =>
      store.listings.firstWhere((l) => l.productName == name).id;
  final rows = [
    (
      NotificationType.enquiry,
      'New enquiry',
      'Neha Verma asked about Temple Lakshmi Necklace.',
      0,
      1,
      '/customers/enquiries/e-1',
      false,
    ),
    (
      NotificationType.enquiry,
      'New WhatsApp contact',
      'Kiran Rao contacted you about Diamond Halo Ring.',
      0,
      3,
      '/customers/enquiries/e-2',
      false,
    ),
    (
      NotificationType.listingRejected,
      'Listing needs changes',
      'Lightweight Stud Earrings was not approved.',
      0,
      8,
      '/listings/${idOf('Lightweight Stud Earrings')}',
      false,
    ),
    (
      NotificationType.performance,
      'Popular this week',
      'Temple Lakshmi Necklace is your most viewed listing.',
      1,
      2,
      '/listings/${idOf('Temple Lakshmi Necklace')}/analytics',
      false,
    ),
    (
      NotificationType.listingSubmitted,
      'Sent for review',
      'Peacock Nakshi Haram is waiting for MGO review.',
      1,
      9,
      '/listings/${idOf('Peacock Nakshi Haram')}',
      true,
    ),
    (
      NotificationType.listingApproved,
      'Listing approved',
      'Diamond Pendant is now visible to customers.',
      15,
      0,
      '/listings/${idOf('Diamond Pendant')}',
      true,
    ),
    (
      NotificationType.listingAttention,
      'Listing booked',
      'Bridal Choker Set has an active booking.',
      3,
      2,
      '/listings/${idOf('Bridal Choker Set')}',
      true,
    ),
    (
      NotificationType.listingAttention,
      'Listing hidden',
      'Emerald-cut Diamond Ring is hidden during verification.',
      4,
      6,
      '/listings/${idOf('Emerald-cut Diamond Ring')}',
      true,
    ),
    (
      NotificationType.enquiry,
      'Follow-up reminder',
      'Call Vikram Shah back today.',
      2,
      4,
      '/customers/enquiries/e-6',
      true,
    ),
    (
      NotificationType.subscription,
      'Plan usage',
      'Check how many listing slots remain in your plan.',
      5,
      0,
      '/profile/subscription',
      true,
    ),
    (
      NotificationType.security,
      'New sign-in',
      'Your account was signed in on a new device.',
      6,
      3,
      '/profile/settings',
      true,
    ),
    (
      NotificationType.performance,
      'Needs attention',
      'Kasu Mala Heritage Chain gets views but few contacts.',
      7,
      1,
      '/reports/listings?tab=low',
      true,
    ),
    (
      NotificationType.listingApproved,
      'Listing approved',
      'Gold Coin 8 g is now visible to customers.',
      25,
      0,
      '/listings/${idOf('Gold Coin 8 g')}',
      true,
    ),
    (
      NotificationType.listingAttention,
      'Listing removed',
      'An older listing is no longer available.',
      30,
      0,
      '/listings/l-removed',
      true,
    ),
    (
      NotificationType.listingSubmitted,
      'Sent for review',
      'Sterling Silver Kada is waiting for MGO review.',
      2,
      1,
      '/listings/${idOf('Sterling Silver Kada')}',
      true,
    ),
  ];
  for (final (index, row) in rows.indexed) {
    final (type, title, body, days, hours, route, read) = row;
    final created = ago(days, hours);
    store.notifications.add(
      AppNotification(
        id: 'n-${index + 1}',
        type: type,
        title: title,
        body: body,
        createdAt: created,
        route: route,
        readAt: read ? created.add(const Duration(minutes: 10)) : null,
      ),
    );
  }
  store.notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));

  // Newest first.
  store.supportRequests.addAll([
    SupportRequest(
      id: 's-2',
      reference: 'SAMPLE-102',
      subject: 'Change my GST number',
      message: 'The GST number on my shop profile has changed.',
      status: SupportStatus.open,
      createdAt: ago(0, 3),
    ),
    SupportRequest(
      id: 's-1',
      reference: 'SAMPLE-101',
      subject: 'A photo would not upload',
      message: 'The second photo of my necklace stopped half way.',
      status: SupportStatus.resolved,
      createdAt: ago(6),
      replies: [
        SupportReply(
          message:
              'Thank you for telling us. Please try the photo again on '
              'Wi-Fi.',
          sentAt: ago(5, 4),
        ),
        SupportReply(
          message: 'The photo is on your listing now, so we have closed this.',
          sentAt: ago(4),
        ),
      ],
    ),
  ]);
}
