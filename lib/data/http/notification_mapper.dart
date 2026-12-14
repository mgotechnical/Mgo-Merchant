import '../../core/config/store_rules.dart';
import '../../app/router/routes.dart';
import '../../core/models/account.dart';
import 'json.dart';

/// What a notification is about and where tapping it leads. Used for both the
/// inbox and push messages.
(NotificationType, String?) notificationTarget(Map<String, dynamic> data) {
  String? id(String key) {
    final value = str(data[key]);
    // Only plain ids, so a payload cannot steer the app elsewhere.
    return RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(value) ? value : null;
  }

  switch (str(data['type'])) {
    case 'ENQUIRY':
      final enquiry = id('enquiryId');
      return (
        NotificationType.enquiry,
        enquiry == null ? null : Routes.enquiry(enquiry),
      );
    case 'FOLLOW_UP':
      final target = id('id');
      return (
        NotificationType.enquiry,
        target == null
            ? null
            : data['kind'] == 'CUSTOMER'
            ? Routes.customer(target)
            : Routes.enquiry(target),
      );
    case 'PRODUCT_STATUS':
      final listing = id('productId');
      final type = switch (str(data['status'])) {
        'APPROVED' => NotificationType.listingApproved,
        'REJECTED' => NotificationType.listingRejected,
        'PENDING' => NotificationType.listingSubmitted,
        _ => NotificationType.listingAttention,
      };
      return (type, listing == null ? null : Routes.listing(listing));
    case 'SUPPORT_REPLY':
      final request = id('caseId');
      return (
        NotificationType.general,
        request == null ? Routes.support : Routes.supportRequest(request),
      );
    case 'KYC_STATUS':
      return (NotificationType.security, Routes.kyc);
    case 'BANNER_STATUS':
      final campaign = str(data['campaignId']);
      return (
        NotificationType.general,
        StoreRules.promotionsRemoved
            ? null
            : campaign.isEmpty
            ? Routes.promotions
            : Routes.promotion(campaign),
      );
    case final type when type.contains('SUBSCRIPTION'):
      return (
          NotificationType.subscription,
          StoreRules.subscriptionsRemoved ? null : Routes.subscription,
        );
    default:
      return (NotificationType.general, null);
  }
}
