import '../utils/clock.dart';
import 'listing.dart';
import 'tone.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.metal,
    this.subcategories = const [],
  });

  final String id;
  final String name;
  final MetalType metal;
  final List<Subcategory> subcategories;
}

class Subcategory {
  const Subcategory(this.id, this.name);
  final String id;
  final String name;
}

class Option {
  const Option(this.value, this.label);
  final String value;
  final String label;
}

enum FieldKind { text, multiline, money, decimal, integer, choice }

class FieldSpec {
  const FieldSpec(
    this.field, {
    this.kind = FieldKind.text,
    this.required = false,
    this.options = const [],
    this.hint,
    this.maxLength = 80,
    this.labelOverride,
    this.max,
    this.initial,
  });

  final String? labelOverride;

  /// Highest allowed number; zero is allowed when set.
  final double? max;

  /// Filled in when the metal is first chosen.
  final String? initial;

  String get label => labelOverride ?? field.label;

  final ListingField field;
  final FieldKind kind;
  final bool required;
  final List<Option> options;
  final String? hint;
  final int maxLength;
}

/// Which fields a metal needs, grouped the way the editor shows them.
class ListingFormSchema {
  const ListingFormSchema({
    required this.details,
    required this.pricing,
    required this.more,
  });

  final List<FieldSpec> details;
  final List<FieldSpec> pricing;

  /// Optional extras, collapsed by default.
  final List<FieldSpec> more;

  Iterable<FieldSpec> get all => [...details, ...pricing, ...more];
}

class UploadRules {
  const UploadRules({
    required this.maxImages,
    required this.maxBytes,
    required this.extensions,
  });

  final int maxImages;
  final int maxBytes;
  final List<String> extensions;

  int get maxMegabytes => maxBytes ~/ (1024 * 1024);
}

class ListingFilterTab {
  const ListingFilterTab(this.label, this.status);
  final String label;

  /// Null shows every status.
  final ListingStatus? status;
}

class EnquiryStatusDef {
  const EnquiryStatusDef({
    required this.id,
    required this.label,
    required this.tone,
    required this.next,
    this.endsFollowUp = false,
  });

  final String id;
  final String label;
  final Tone tone;

  /// Reaching this status clears any scheduled follow-up.
  final bool endsFollowUp;

  /// Status ids the merchant may move to.
  final List<String> next;
}

class LowEngagementRules {
  const LowEngagementRules({
    required this.minViews,
    required this.minTouchRate,
    required this.minContactRate,
  });

  /// Listings with fewer views are not judged.
  final int minViews;
  final double minTouchRate;
  final double minContactRate;
}

class ReportConfig {
  const ReportConfig({
    required this.zone,
    required this.zoneLabel,
    required this.weekStartsOn,
    required this.maxCustomDays,
    required this.lowEngagement,
  });

  final MerchantTime zone;
  final String zoneLabel;

  /// [DateTime.monday] .. [DateTime.sunday].
  final int weekStartsOn;
  final int maxCustomDays;
  final LowEngagementRules lowEngagement;
}

class MetricDefinition {
  const MetricDefinition(this.name, this.description);
  final String name;
  final String description;
}

class Faq {
  const Faq(this.question, this.answer);
  final String question;
  final String answer;
}

class SupportInfo {
  const SupportInfo({
    required this.hours,
    required this.faqs,
    this.phone = '',
    this.email = '',
  });
  final String hours;
  final String phone;
  final String email;
  final List<Faq> faqs;
}

/// Business configuration. A backend supplies this later; widgets never
/// hard-code any of it.
class AppConfig {
  const AppConfig({
    required this.categories,
    required this.schemas,
    required this.uploadRules,
    required this.listingTabs,
    required this.enquiryStatuses,
    required this.reports,
    required this.metrics,
    required this.support,
    required this.customerTags,
    required this.customerSources,
    required this.exchangeOptions,
    this.serverPricing = false,
    this.promotions = false,
  });

  /// MGO is selling banners.
  final bool promotions;

  /// The server works out listing prices from live rates and decides which
  /// changes need review. Sample mode uses typed prices instead.
  final bool serverPricing;

  final List<Category> categories;
  final Map<MetalType, ListingFormSchema> schemas;
  final UploadRules uploadRules;
  final List<ListingFilterTab> listingTabs;
  final List<EnquiryStatusDef> enquiryStatuses;
  final ReportConfig reports;
  final List<MetricDefinition> metrics;
  final SupportInfo support;
  final List<String> customerTags;
  final List<String> customerSources;
  final List<Option> exchangeOptions;

  List<Category> categoriesFor(MetalType? metal) =>
      categories.where((c) => metal == null || c.metal == metal).toList();

  Category? category(String? id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  String categoryName(String? id) => category(id)?.name ?? 'Uncategorised';

  String? subcategoryName(String? categoryId, String? id) {
    for (final s in category(categoryId)?.subcategories ?? const []) {
      if (s.id == id) return s.name;
    }
    return null;
  }

  EnquiryStatusDef enquiryStatus(String id) => enquiryStatuses.firstWhere(
    (s) => s.id == id,
    orElse: () =>
        EnquiryStatusDef(id: id, label: id, tone: Tone.neutral, next: const []),
  );
}
