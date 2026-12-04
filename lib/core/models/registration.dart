import 'kyc.dart';

/// What a business sends to become an MGO merchant. MGO checks it all before
/// approving.
class MerchantRegistration {
  const MerchantRegistration({
    required this.businessName,
    required this.ownerName,
    required this.phone,
    required this.addressLine,
    required this.city,
    required this.state,
    required this.pincode,
    required this.documents,
    this.email = '',
    this.gstNumber = '',
  });

  final String businessName;
  final String ownerName;

  /// The verified mobile number, which becomes the login.
  final String phone;
  final String email;
  final String addressLine;
  final String city;
  final String state;
  final String pincode;
  final String gstNumber;
  final List<KycUpload> documents;

  static final _gst = RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][A-Z0-9]Z[A-Z0-9]$');
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Problems keyed by the server's field names; empty when ready to send.
  Map<String, String> validate() => {
    if (businessName.trim().isEmpty)
      'businessName': 'Business name is required.',
    if (ownerName.trim().isEmpty) 'ownerName': 'Owner name is required.',
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone))
      'phone': 'Enter a valid 10-digit mobile number.',
    if (email.trim().isNotEmpty && !_email.hasMatch(email.trim()))
      'email': 'Enter a valid email address.',
    if (addressLine.trim().isEmpty) 'addressLine': 'Address is required.',
    if (city.trim().isEmpty) 'city': 'City is required.',
    if (state.trim().isEmpty) 'state': 'State is required.',
    if (!RegExp(r'^\d{6}$').hasMatch(pincode.trim()))
      'pincode': 'Enter a 6-digit PIN code.',
    if (gstNumber.trim().isNotEmpty &&
        !_gst.hasMatch(gstNumber.trim().toUpperCase()))
      'gstNumber': 'Enter a valid 15-character GST number.',
    if (documents.isEmpty)
      'documents': 'Add at least one identity or business document.',
  };
}

/// The code customers scan to open the merchant's store.
class StoreQr {
  const StoreQr({required this.code, required this.link});

  final String code;
  final String link;
}
