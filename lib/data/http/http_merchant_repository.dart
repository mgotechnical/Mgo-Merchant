import 'dart:convert';

import '../../core/models/listing.dart';
import '../../core/models/merchant.dart';
import '../../core/models/registration.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'http_kyc_repository.dart';
import 'json.dart';
import 'upload.dart';

class HttpMerchantRepository implements MerchantRepository {
  const HttpMerchantRepository(this.api);

  final ApiClient api;

  @override
  Future<MerchantProfile> getProfile() async =>
      _parse(asMap(await api.get('/merchant/profile')));

  @override
  Future<MerchantProfile> updateProfile(MerchantProfile profile) async {
    final form = await uploadForm(
      fields: {
        'businessName': profile.businessName,
        'ownerName': profile.ownerName,
        'email': profile.email,
        'addressLine': profile.addressLine,
        'city': profile.city,
        'state': profile.state,
        'pincode': profile.pincode,
        'categoryIds': jsonEncode(profile.categoryIds),
        if (profile.hasLocation) ...{
          'latitude': '${profile.latitude}',
          'longitude': '${profile.longitude}',
        },
      },
      files: [
        if (profile.logo case final FileImageRef logo) ('logo', logo.path),
      ],
    );
    return _parse(asMap(await api.patch('/merchant/profile', data: form)));
  }

  @override
  Future<StoreQr> storeQr() async {
    final data = asMap(await api.get('/customer/merchant-store/qr'));
    return StoreQr(code: str(data['code']), link: str(data['link']));
  }

  MerchantProfile _parse(Map<String, dynamic> data) {
    final logo = data['logoUrl'] as String?;
    return MerchantProfile(
      businessName: str(data['businessName']),
      ownerName: str(data['ownerName']),
      phone: str(data['phone']),
      email: str(data['email']),
      addressLine: str(data['addressLine']),
      city: str(data['city']),
      state: str(data['state']),
      pincode: str(data['pincode']),
      categoryIds: [
        for (final id in data['categoryIds'] as List? ?? const []) str(id),
      ],
      // The server only returns a profile to an active merchant.
      accountStatus: AccountStatus.active,
      kycStatus: kycStatusFromWire(data['kycStatus']),
      merchantCode: str(data['merchantCode']),
      gstNumber: str(data['gstNumber']),
      logo: logo == null ? null : NetworkImageRef(api.mediaUrl(logo)),
      latitude: double.tryParse(str(data['latitude'])),
      longitude: double.tryParse(str(data['longitude'])),
    );
  }
}
