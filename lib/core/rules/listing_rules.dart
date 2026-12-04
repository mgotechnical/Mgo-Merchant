import '../models/account.dart';
import '../models/catalog_config.dart';
import '../models/listing.dart';
import '../models/merchant.dart';
import '../models/money.dart';

enum ListingAction {
  edit('Edit'),
  submit('Submit for review'),
  withdraw('Withdraw to draft'),
  pause('Pause listing'),
  resume('Resume listing'),
  markSold('Mark as sold'),
  delete('Delete listing'),
  contactSupport('Contact support');

  const ListingAction(this.label);
  final String label;
}

class ActionOption {
  const ActionOption(this.action, [this.blockedReason]);

  final ListingAction action;

  /// Null when the action is allowed.
  final String? blockedReason;

  bool get enabled => blockedReason == null;
}

/// Account facts that can block publishing.
class PublishContext {
  const PublishContext({
    required this.accountStatus,
    required this.kycStatus,
    this.subscription,
  });

  final AccountStatus accountStatus;
  final KycStatus kycStatus;
  final Subscription? subscription;

  /// Why [content] carries more gold than the plan allows, or null.
  static String? goldBlocker(
    Subscription? subscription,
    ListingContent content,
  ) {
    final max = subscription?.plan.goldMaxG;
    if (max == null) return null;
    final grams = content.goldMilligrams;
    if (grams <= (max * 1000).round()) return null;
    return 'Your plan allows gold items up to ${Weight((max * 1000).round()).toDecimalString()} g. '
        'This one has ${Weight(grams).toDecimalString()} g of gold.';
  }

  /// Why a listing cannot go to review or back live, or null.
  String? publishBlocker({
    required bool alreadyCounted,
    ListingContent? content,
  }) {
    if (accountStatus != AccountStatus.active) {
      return 'Your account is not active.';
    }
    if (kycStatus != KycStatus.approved) {
      return 'Complete KYC verification before publishing.';
    }
    final plan = subscription;
    if (plan != null) {
      if (!plan.active) return 'Your plan has expired.';
      if (content != null) {
        if (goldBlocker(plan, content) case final reason?) return reason;
      }
      if (!alreadyCounted && plan.listingQuota.isFull) {
        return 'Your plan allows ${plan.listingQuota.limit} live or pending '
            'listings.';
      }
    }
    return null;
  }
}

/// Which actions a listing offers. A server can supply this later and must
/// check every action again.
abstract final class ListingActionPolicy {
  static List<ActionOption> actionsFor(Listing listing, PublishContext ctx) {
    final publish = ctx.publishBlocker(
      alreadyCounted: false,
      content: listing.content,
    );
    final delete = ActionOption(
      ListingAction.delete,
      listing.hasBookingHistory
          ? 'Listings with bookings cannot be deleted.'
          : null,
    );
    return switch (listing.status) {
      ListingStatus.draft => [
        const ActionOption(ListingAction.edit),
        ActionOption(ListingAction.submit, publish),
        delete,
      ],
      ListingStatus.pending => [
        const ActionOption(ListingAction.edit),
        const ActionOption(ListingAction.withdraw),
        delete,
      ],
      ListingStatus.approved => [
        const ActionOption(ListingAction.edit),
        const ActionOption(ListingAction.pause),
        const ActionOption(ListingAction.markSold),
        delete,
      ],
      ListingStatus.rejected => [
        const ActionOption(ListingAction.edit),
        ActionOption(ListingAction.submit, publish),
        delete,
      ],
      ListingStatus.shelved => [
        ActionOption(ListingAction.resume, publish),
        const ActionOption(ListingAction.edit),
        delete,
      ],
      ListingStatus.hold || ListingStatus.sold || ListingStatus.unknown => [],
      ListingStatus.hidden => [
        const ActionOption(ListingAction.contactSupport),
      ],
    };
  }

  static const _reviewFields = [
    ListingField.purity,
    ListingField.weight,
    ListingField.diamondType,
    ListingField.shape,
    ListingField.clarity,
    ListingField.carat,
    ListingField.numberOfDiamonds,
  ];

  static const _gradedReviewFields = [
    ListingField.gradeId,
    ListingField.weight,
    ListingField.secondGradeId,
    ListingField.secondQuantity,
    ListingField.diamondType,
    ListingField.numberOfDiamonds,
  ];

  /// Whether saving [next] sends a live or paused listing back to review.
  /// Price-only edits do not. With [serverPricing] the rules mirror the
  /// server's, where adding or removing a photo also needs review.
  static bool requiresReview(
    Listing current,
    ListingContent next, {
    bool serverPricing = false,
  }) {
    if (current.status != ListingStatus.approved &&
        current.status != ListingStatus.shelved) {
      return false;
    }
    final old = current.content;
    if (serverPricing) {
      bool differs(ListingField f) {
        final a = old.value(f), b = next.value(f);
        // "12.5" and "12.50" are the same weight.
        final x = double.tryParse(a), y = double.tryParse(b);
        return x != null && y != null ? x != y : a != b;
      }

      // Reordering photos is not a change of photos.
      final photos =
          old.images.length != next.images.length ||
          !old.images.toSet().containsAll(next.images);
      return photos ||
          old.metal != next.metal ||
          old.hasHallmark != next.hasHallmark ||
          _gradedReviewFields.any(differs);
    }
    return old.metal != next.metal ||
        old.hasHallmark != next.hasHallmark ||
        _reviewFields.any((f) => old.value(f) != next.value(f));
  }
}

/// Keys of [ListingValidator] errors that are not a single field.
abstract final class ErrorKeys {
  static const metal = 'metal';
  static const category = 'categoryId';
  static const images = 'productImages';
}

/// Client-side validation mirroring the backend rules. The server validates
/// again.
abstract final class ListingValidator {
  static const maxWastagePercent = 30;

  /// Returns errors keyed by backend field name; empty when valid.
  ///
  /// A draft only needs a category and name. Submission needs everything.
  static Map<String, String> validate(
    ListingContent content,
    AppConfig config, {
    required bool forSubmit,
  }) {
    final errors = <String, String>{};
    final metal = content.metal;
    if (metal == null) {
      errors[ErrorKeys.metal] = 'Choose a metal.';
    }
    final category = config.category(content.categoryId);
    if (category == null || category.metal != metal) {
      errors[ErrorKeys.category] = 'Choose a category.';
    }

    final schema = config.schemas[metal];
    for (final spec in schema?.all ?? const <FieldSpec>[]) {
      final value = content.value(spec.field);
      final mustHave =
          spec.field == ListingField.productName || forSubmit && spec.required;
      if (value.isEmpty) {
        if (mustHave) {
          errors[spec.field.wire] = '${spec.label} is required.';
        }
        continue;
      }
      final problem = _checkValue(spec, value);
      if (problem != null) errors[spec.field.wire] = problem;
    }

    if (forSubmit &&
        content.value(ListingField.secondGradeId).isNotEmpty &&
        content.value(ListingField.secondQuantity).isEmpty) {
      errors[ListingField.secondQuantity.wire] = 'Enter its weight.';
    }

    if (content.openForExchange &&
        forSubmit &&
        content.value(ListingField.exchangeType).isEmpty) {
      errors[ListingField.exchangeType.wire] = 'Choose what you accept.';
    }

    final rules = config.uploadRules;
    if (content.images.length > rules.maxImages) {
      errors[ErrorKeys.images] = 'Add at most ${rules.maxImages} photos.';
    } else if (forSubmit && content.images.isEmpty) {
      errors[ErrorKeys.images] = 'Add at least one photo.';
    }
    return errors;
  }

  static String? _checkValue(FieldSpec spec, String value) {
    final label = spec.label;
    switch (spec.kind) {
      case FieldKind.money:
        final money = Money.tryParse(value);
        if (money == null) return 'Enter a valid amount.';
        final mustBePositive = spec.required;
        if (mustBePositive && money.paise <= 0) {
          return '$label must be more than zero.';
        }
      case FieldKind.decimal:
        final number = parseScaledDecimal(value, 3);
        if (number == null) return 'Enter a number with up to 3 decimals.';
        if (spec.max case final max?) {
          if (number > max * 1000) {
            return '$label must be between 0 and ${max.round()}.';
          }
        } else if (spec.field == ListingField.wastageCharges) {
          if (number > maxWastagePercent * 1000) {
            return 'Wastage must be between 0 and $maxWastagePercent%.';
          }
        } else if (number <= 0) {
          return '$label must be more than zero.';
        }
      case FieldKind.integer:
        final number = int.tryParse(value);
        if (number == null || number < 0) return 'Enter a whole number.';
        if (spec.field == ListingField.numberOfDiamonds && number < 1) {
          return 'Enter at least 1.';
        }
      case FieldKind.choice:
        if (!spec.options.any((o) => o.value == value)) {
          return 'Choose a $label from the list.';
        }
      case FieldKind.text || FieldKind.multiline:
        if (value.length > spec.maxLength) {
          return '$label can be at most ${spec.maxLength} characters.';
        }
    }
    return null;
  }

  /// Why a picked photo is rejected, or null when acceptable.
  static String? checkImage(String path, int sizeBytes, UploadRules rules) {
    final dot = path.lastIndexOf('.');
    final extension = dot < 0 ? '' : path.substring(dot + 1).toLowerCase();
    if (!rules.extensions.contains(extension)) {
      return 'Only ${rules.extensions.map((e) => e.toUpperCase()).join(', ')} '
          'photos are supported.';
    }
    if (sizeBytes > rules.maxBytes) {
      return 'Each photo must be under ${rules.maxMegabytes} MB.';
    }
    return null;
  }
}
