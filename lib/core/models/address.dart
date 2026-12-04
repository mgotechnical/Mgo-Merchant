/// One address offered while the merchant types.
class AddressSuggestion {
  const AddressSuggestion({
    required this.placeId,
    required this.title,
    this.subtitle = '',
  });

  final String placeId;
  final String title;
  final String subtitle;
}

/// A chosen address, split into the form's fields. A field the map does not know
/// is empty.
class PlaceAddress {
  const PlaceAddress({
    required this.addressLine,
    this.city = '',
    this.state = '',
    this.pincode = '',
  });

  final String addressLine;
  final String city;
  final String state;
  final String pincode;
}
