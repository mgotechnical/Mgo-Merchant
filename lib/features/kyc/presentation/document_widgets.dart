import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/media/photo_picker_service.dart';
import '../../../core/models/kyc.dart';
import '../../../core/rules/listing_rules.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/sheets.dart';

/// Asks which document and where it is. Null when the merchant backs out or the
/// photo cannot be used; a message explains the latter.
Future<KycUpload?> pickDocument(BuildContext context, WidgetRef ref) async {
  final picker = ref.read(photoPickerProvider);
  final configuration = ref.read(configRepositoryProvider);
  final name = await pickOption<String>(
    context,
    title: 'Which document?',
    options: [for (final n in kycDocumentNames) ChoiceItem(n, n)],
  );
  if (name == null || !context.mounted) return null;
  final source = await pickOption<PhotoSource>(
    context,
    title: name.value,
    options: const [
      ChoiceItem(PhotoSource.camera, 'Take a photo'),
      ChoiceItem(PhotoSource.gallery, 'Choose from gallery'),
    ],
  );
  if (source == null) return null;
  try {
    // Documents are sent whole, without cropping.
    final picked = await picker.pick(source.value, limit: 1, crop: false);
    if (picked.isEmpty) return null;
    final rules = (await configuration.load()).uploadRules;
    final problem = ListingValidator.checkImage(
      picked.first.path,
      picked.first.sizeBytes,
      rules,
    );
    if (problem != null) {
      if (context.mounted) showMessage(context, problem);
      return null;
    }
    return KycUpload(name.value, picked.first);
  } catch (error) {
    if (context.mounted) showMessage(context, errorMessage(error));
    return null;
  }
}

class DocumentRow extends StatelessWidget {
  const DocumentRow({
    super.key,
    required this.name,
    required this.image,
    required this.trailing,
  });

  final String name;
  final Widget image;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: SoftCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          image,
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(name, style: Theme.of(context).textTheme.titleSmall),
          ),
          trailing,
        ],
      ),
    ),
  );
}
