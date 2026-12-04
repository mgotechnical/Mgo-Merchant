import '../../core/models/address.dart';
import '../repositories/repositories.dart';

/// Made-up addresses, so the suggestions can be tried in sample mode.
class MockAddressRepository implements AddressRepository {
  static const _places = [
    PlaceAddress(
      addressLine: '12, MG Road, Labbipet',
      city: 'Vijayawada',
      state: 'Andhra Pradesh',
      pincode: '520010',
    ),
    PlaceAddress(
      addressLine: 'Main Road, Near Clock Tower',
      city: 'Palakollu',
      state: 'Andhra Pradesh',
      pincode: '534260',
    ),
    PlaceAddress(
      addressLine: '8-2, Road No. 1, Banjara Hills',
      city: 'Hyderabad',
      state: 'Telangana',
      pincode: '500034',
    ),
  ];

  @override
  Future<List<AddressSuggestion>?> suggest(String query, String session) async {
    final words = query.toLowerCase().split(RegExp(r'\s+'));
    return [
      for (final (i, place) in _places.indexed)
        if (words.every(
          (word) =>
              '${place.addressLine} ${place.city}'.toLowerCase().contains(word),
        ))
          AddressSuggestion(
            placeId: '$i',
            title: place.addressLine,
            subtitle: '${place.city}, ${place.state}',
          ),
    ];
  }

  @override
  Future<PlaceAddress> details(String placeId, String session) async =>
      _places[int.parse(placeId)];
}
