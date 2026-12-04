import 'listing.dart';
import 'merchant.dart';

/// The documents MGO accepts, offered when adding one.
const kycDocumentNames = [
  'Aadhaar card',
  'PAN card',
  'GST certificate',
  'Shop licence',
  'Other document',
];

const maxKycDocuments = 5;

class KycDocument {
  const KycDocument({
    required this.id,
    required this.name,
    required this.status,
    this.image,
    this.note,
  });

  final String id;
  final String name;
  final KycStatus status;

  /// Null for documents that cannot be previewed, such as PDFs.
  final ImageRef? image;

  /// MGO's reason when it asks for a change.
  final String? note;
}

class KycRecord {
  const KycRecord({required this.status, required this.documents});

  final KycStatus status;
  final List<KycDocument> documents;

  /// Documents can be sent when none are under review or approved.
  bool get canSubmit =>
      status == KycStatus.notSubmitted ||
      status == KycStatus.rejected ||
      status == KycStatus.reUpload;

  String? get note {
    for (final d in documents) {
      if (d.note != null && d.note!.isNotEmpty) return d.note;
    }
    return null;
  }
}

/// A document chosen on this phone, ready to send.
class KycUpload {
  const KycUpload(this.name, this.file);
  final String name;
  final FileImageRef file;
}
