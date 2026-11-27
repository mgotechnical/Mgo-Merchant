import 'listing.dart';
import 'tone.dart';

/// Merchant account state, separate from KYC, listing and subscription state.
enum AccountStatus {
  registered('Not registered', Tone.neutral),
  pendingApproval('Pending approval', Tone.pending),
  active('Active', Tone.success),
  suspended('Suspended', Tone.danger),
  rejected('Rejected', Tone.danger),
  deactivated('Deactivated', Tone.neutral);

  const AccountStatus(this.label, this.tone);
  final String label;
  final Tone tone;
}

enum KycStatus {
  notSubmitted('KYC not submitted', Tone.neutral),
  pending('KYC under review', Tone.pending),
  approved('KYC verified', Tone.success),
  rejected('KYC rejected', Tone.danger),
  reUpload('KYC re-upload needed', Tone.pending);

  const KycStatus(this.label, this.tone);
  final String label;
  final Tone tone;
}

class MerchantProfile {
  const MerchantProfile({
    required this.businessName,
    required this.ownerName,
    required this.phone,
    required this.email,
    required this.addressLine,
    required this.city,
    required this.state,
    required this.pincode,
    required this.categoryIds,
    required this.accountStatus,
    required this.kycStatus,
    required this.merchantCode,
    this.statusReason,
    this.logo,
  });

  final String businessName;
  final String ownerName;

  /// Ten digits. The login number, so it cannot be edited here.
  final String phone;
  final String email;
  final String addressLine;
  final String city;
  final String state;
  final String pincode;
  final List<String> categoryIds;
  final AccountStatus accountStatus;
  final KycStatus kycStatus;
  final String merchantCode;
  final String? statusReason;
  final FileImageRef? logo;

  MerchantProfile copyWith({
    String? businessName,
    String? ownerName,
    String? email,
    String? addressLine,
    String? city,
    String? state,
    String? pincode,
    List<String>? categoryIds,
    FileImageRef? logo,
  }) => MerchantProfile(
    businessName: businessName ?? this.businessName,
    ownerName: ownerName ?? this.ownerName,
    phone: phone,
    email: email ?? this.email,
    addressLine: addressLine ?? this.addressLine,
    city: city ?? this.city,
    state: state ?? this.state,
    pincode: pincode ?? this.pincode,
    categoryIds: categoryIds ?? this.categoryIds,
    accountStatus: accountStatus,
    kycStatus: kycStatus,
    merchantCode: merchantCode,
    statusReason: statusReason,
    logo: logo ?? this.logo,
  );
}

class Session {
  const Session({
    required this.phone,
    required this.accountStatus,
    this.statusReason,
    this.businessName,
  });

  final String phone;
  final AccountStatus accountStatus;
  final String? statusReason;
  final String? businessName;

  bool get isActive => accountStatus == AccountStatus.active;
}
