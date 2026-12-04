import '../../core/errors/app_exception.dart';
import '../../core/models/address.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';
import 'phone_auth.dart';

/// Google address suggestions, through the MGO server. A signed-in merchant may
/// ask; before there is an account, the verified phone number is what allows it.
class HttpAddressRepository implements AddressRepository {
  HttpAddressRepository(this.api, this.phoneAuth);

  final ApiClient api;
  final PhoneAuth phoneAuth;

  Future<dynamic> _ask(String what, Map<String, Object> data) async {
    if (await api.tokens.read() != null) {
      return api.post('/merchant/places/$what', data: data);
    }
    final verified = await phoneAuth.current();
    if (verified == null) {
      throw const AppException(
        AppErrorKind.forbidden,
        'Sign in again to search for addresses.',
      );
    }
    return api.post(
      '/merchant/auth/places/$what',
      data: {...data, 'idToken': verified.idToken},
    );
  }

  @override
  Future<List<AddressSuggestion>?> suggest(String query, String session) async {
    final data = asMap(
      await _ask('suggest', {'query': query, 'sessionToken': session}),
    );
    if (data['enabled'] != true) return null;
    return [
      for (final item in data['suggestions'] as List? ?? const [])
        AddressSuggestion(
          placeId: str(asMap(item)['placeId']),
          title: str(asMap(item)['title']),
          subtitle: str(asMap(item)['subtitle']),
        ),
    ];
  }

  @override
  Future<PlaceAddress> details(String placeId, String session) async {
    final data = asMap(
      await _ask('details', {'placeId': placeId, 'sessionToken': session}),
    );
    return PlaceAddress(
      addressLine: str(data['addressLine']),
      city: str(data['city']),
      state: str(data['state']),
      pincode: str(data['pincode']),
    );
  }
}
