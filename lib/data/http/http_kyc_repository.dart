import 'dart:convert';

import '../../core/models/kyc.dart';
import '../../core/models/listing.dart';
import '../../core/models/merchant.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';
import 'upload.dart';

KycStatus kycStatusFromWire(Object? value) => switch (value) {
  'APPROVED' => KycStatus.approved,
  'PENDING' => KycStatus.pending,
  'REJECTED' => KycStatus.rejected,
  'RE_UPLOAD' => KycStatus.reUpload,
  _ => KycStatus.notSubmitted,
};

/// Identity documents use the same server records as the customer app.
class HttpKycRepository implements KycRepository {
  const HttpKycRepository(this.api);

  final ApiClient api;

  KycRecord _parse(Object? value) {
    final data = asMap(value);
    return KycRecord(
      status: kycStatusFromWire(data['kycStatus']),
      documents: [
        for (final d in asMaps(data['kycDocuments']))
          KycDocument(
            id: str(d['id']),
            name: str(d['name']),
            status: kycStatusFromWire(d['status']),
            note: d['adminNote'] as String?,
            // The link is signed and works for about an hour.
            image: d['fileType'] == 'IMAGE' && str(d['fileUrl']).isNotEmpty
                ? NetworkImageRef(api.mediaUrl(str(d['fileUrl'])))
                : null,
          ),
      ],
    );
  }

  @override
  Future<KycRecord> load() async => _parse(await api.get('/customer/kyc'));

  @override
  Future<KycRecord> submit(List<KycUpload> documents) async {
    final form = await uploadForm(
      fields: {
        'names': jsonEncode([for (final d in documents) d.name]),
      },
      files: [for (final d in documents) ('documents', d.file.path)],
    );
    return _parse(await api.post('/customer/kyc', data: form));
  }
}
