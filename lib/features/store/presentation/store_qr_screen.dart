import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_mode.dart';
import '../../../core/models/registration.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';

final storeQrProvider = FutureProvider.autoDispose<StoreQr>(
  (ref) => ref.watch(merchantRepositoryProvider).storeQr(),
);

/// The merchant's QR code. Customers scan it to see the store's listings.
class StoreQrScreen extends ConsumerWidget {
  const StoreQrScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(profileProvider).value?.businessName ?? '';
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    return Scaffold(
      appBar: const HubAppBar(title: 'Store QR'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          AsyncView(
            value: ref.watch(storeQrProvider),
            compact: true,
            onRetry: () => ref.invalidate(storeQrProvider),
            builder: (qr) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SoftCard(
                  child: Column(
                    children: [
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: text.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      // Black on white scans most reliably.
                      QrImageView(
                        data: qr.link,
                        size: 240,
                        backgroundColor: Colors.white,
                        semanticsLabel: 'QR code for your store',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text('Store code ${qr.code}', style: text.titleSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(qr.link, textAlign: TextAlign.center, style: muted),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: 'Copy store link',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: qr.link));
                    if (context.mounted) showMessage(context, 'Link copied.');
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  ref.watch(appModeProvider) == AppMode.live
                      ? 'Show this at your counter. Customers scan it to see '
                            'your listings.'
                      : 'Sample code. It opens no real store.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
