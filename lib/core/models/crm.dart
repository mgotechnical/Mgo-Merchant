import 'listing.dart';

enum ContactMethod {
  call('Call'),
  whatsapp('WhatsApp'),
  form('Enquiry form'),
  chat('Chat');

  const ContactMethod(this.label);
  final String label;
}

/// One entry in an enquiry's history.
class EnquiryEvent {
  const EnquiryEvent({
    required this.at,
    required this.actor,
    this.fromStatus,
    this.toStatus,
    this.note,
  });

  final DateTime at;
  final String actor;
  final String? fromStatus;
  final String? toStatus;
  final String? note;
}

/// A customer contacting the merchant about a listing.
class Enquiry {
  const Enquiry({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.method,
    required this.status,
    required this.createdAt,
    required this.history,
    this.listingId,
    this.listingName,
    this.listingImage,
    this.message,
    this.followUp,
    this.customerId,
    this.isSample = true,
  });

  final String id;
  final String customerName;
  final String phone;
  final ContactMethod method;

  /// Id of an `EnquiryStatusDef` from configuration.
  final String status;
  final DateTime createdAt;
  final List<EnquiryEvent> history;
  final String? listingId;
  final String? listingName;
  final ImageRef? listingImage;
  final String? message;
  final DateTime? followUp;

  /// Set once saved to the customer book.
  final String? customerId;

  /// Seeded records use made-up numbers that must never be dialled.
  final bool isSample;

  Enquiry copyWith({
    String? status,
    List<EnquiryEvent>? history,
    DateTime? followUp,
    bool clearFollowUp = false,
    String? customerId,
    bool clearCustomer = false,
  }) => Enquiry(
    id: id,
    customerName: customerName,
    phone: phone,
    method: method,
    status: status ?? this.status,
    createdAt: createdAt,
    history: history ?? this.history,
    listingId: listingId,
    listingName: listingName,
    listingImage: listingImage,
    message: message,
    followUp: clearFollowUp ? null : followUp ?? this.followUp,
    customerId: clearCustomer ? null : customerId ?? this.customerId,
    isSample: isSample,
  );
}

class CustomerNote {
  const CustomerNote(this.at, this.text);
  final DateTime at;
  final String text;
}

/// An entry in the merchant's own customer book.
class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.source,
    required this.createdAt,
    this.email = '',
    this.city = '',
    this.tags = const [],
    this.notes = const [],
    this.followUp,
    this.isSample = false,
  });

  final String id;
  final String name;
  final String phone;
  final String source;
  final DateTime createdAt;
  final String email;
  final String city;
  final List<String> tags;
  final List<CustomerNote> notes;
  final DateTime? followUp;
  final bool isSample;

  Customer copyWith({
    String? name,
    String? phone,
    String? source,
    String? email,
    String? city,
    List<String>? tags,
    List<CustomerNote>? notes,
    DateTime? followUp,
    bool clearFollowUp = false,
    bool? isSample,
  }) => Customer(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    source: source ?? this.source,
    createdAt: createdAt,
    email: email ?? this.email,
    city: city ?? this.city,
    tags: tags ?? this.tags,
    notes: notes ?? this.notes,
    followUp: clearFollowUp ? null : followUp ?? this.followUp,
    isSample: isSample ?? this.isSample,
  );
}

class CustomerInput {
  const CustomerInput({
    required this.name,
    required this.phone,
    required this.source,
    this.email = '',
    this.city = '',
    this.tags = const [],
    this.note = '',
  });

  final String name;
  final String phone;
  final String source;
  final String email;
  final String city;
  final List<String> tags;

  /// Added as a new note when not empty.
  final String note;
}

enum FollowUpKind { enquiry, customer }

class FollowUp {
  const FollowUp({
    required this.kind,
    required this.id,
    required this.name,
    required this.detail,
    required this.due,
  });

  final FollowUpKind kind;
  final String id;
  final String name;
  final String detail;
  final DateTime due;
}

/// Someone whose enquiries the merchant no longer wants to receive.
class BlockedCustomer {
  const BlockedCustomer({
    required this.id,
    required this.name,
    required this.phone,
    required this.blockedAt,
  });

  final String id;
  final String name;
  final String phone;
  final DateTime blockedAt;
}
