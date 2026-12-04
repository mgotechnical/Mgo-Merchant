import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/kyc.dart';
import '../../../core/models/merchant.dart';
import '../../../core/models/tone.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import 'document_widgets.dart';

final kycProvider = FutureProvider.autoDispose<KycRecord>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(kycRepositoryProvider).load();
});

/// Identity verification: see its state and send documents to MGO.
class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  final _chosen = <KycUpload>[];
  var _sending = false;
  String? _error;

  Future<void> _add() async {
    final upload = await pickDocument(context, ref);
    if (upload == null || !mounted) return;
    setState(() {
      _chosen.add(upload);
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_sending || _chosen.isEmpty) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(kycRepositoryProvider).submit(List.of(_chosen));
      if (!mounted) return;
      setState(_chosen.clear);
      ref.read(dataRevisionProvider.notifier).bump();
      showMessage(context, 'Documents sent to MGO.');
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  static String _explanation(KycRecord record) => switch (record.status) {
    KycStatus.notSubmitted =>
      'Send your identity and business documents. You can publish listings '
          'once MGO verifies them.',
    KycStatus.pending => 'MGO is checking your documents.',
    KycStatus.approved => 'Your documents are verified.',
    KycStatus.rejected ||
    KycStatus.reUpload => record.note ?? 'Please send your documents again.',
  };

  @override
  Widget build(BuildContext context) {
    final record = ref.watch(kycProvider);
    final data = record.value;
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted);
    return Scaffold(
      appBar: const HubAppBar(title: 'Identity verification'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.read(dataRevisionProvider.notifier).bump();
          await ref.read(kycProvider.future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            AsyncView(
              value: record,
              compact: true,
              onRetry: () => ref.invalidate(kycProvider),
              builder: (record) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NoticeCard(
                    tone: record.status.tone,
                    title: record.status.label,
                    message: _explanation(record),
                    action: record.status == KycStatus.pending
                        ? 'Check again'
                        : null,
                    onAction: record.status == KycStatus.pending
                        ? () => ref.read(dataRevisionProvider.notifier).bump()
                        : null,
                  ),
                  if (record.documents.isNotEmpty) ...[
                    const SectionHeader('Sent documents'),
                    for (final document in record.documents)
                      DocumentRow(
                        name: document.name,
                        image: ListingImage(
                          document.image,
                          width: 56,
                          height: 56,
                          radius: 10,
                          semanticLabel: document.name,
                        ),
                        trailing: StatusBadge(
                          document.status.label.replaceFirst('KYC ', ''),
                          document.status.tone,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (data != null && data.canSubmit) ...[
              const SectionHeader('Documents to send'),
              for (final (index, upload) in _chosen.indexed)
                DocumentRow(
                  name: upload.name,
                  image: ListingImage(
                    upload.file,
                    width: 56,
                    height: 56,
                    radius: 10,
                    semanticLabel: upload.name,
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove ${upload.name}',
                    onPressed: _sending
                        ? null
                        : () => setState(() => _chosen.removeAt(index)),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              if (_chosen.length < maxKycDocuments)
                SecondaryButton(
                  label: 'Add document',
                  icon: Icons.add_a_photo_outlined,
                  onPressed: _sending ? null : _add,
                ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Up to $maxKycDocuments clear photos. Only MGO staff who '
                'verify merchants can see them.',
                textAlign: TextAlign.center,
                style: muted,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                NoticeCard(tone: Tone.danger, title: _error!),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Send for verification',
                busy: _sending,
                onPressed: _chosen.isEmpty ? null : _submit,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
