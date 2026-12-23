import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/metal_rate.dart';
import '../../../core/models/money.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';

final metalRatesProvider = FutureProvider.autoDispose<List<MetalRateEntry>>(
  (ref) => ref.watch(metalRateRepositoryProvider).list(),
);

/// The merchant's own metal rates. Where none is set, MGO's rate prices the
/// listings, so nothing here is required.
class MetalRatesScreen extends ConsumerWidget {
  const MetalRatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    return Scaffold(
      appBar: const HubAppBar(title: 'My metal rates'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Text(
            'Set your own price per gram for each metal. Your listings use it '
            'when it is switched on. Otherwise MGO’s daily rate is used.',
            style: muted,
          ),
          const SizedBox(height: AppSpacing.lg),
          AsyncView(
            value: ref.watch(metalRatesProvider),
            onRetry: () => ref.invalidate(metalRatesProvider),
            builder: (entries) {
              final metals = <String>[];
              for (final e in entries) {
                if (!metals.contains(e.metalName)) metals.add(e.metalName);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final metal in metals) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(metal, style: text.titleMedium),
                    ),
                    for (final e in entries.where((e) => e.metalName == metal))
                      _RateTile(key: ValueKey(e.gradeId), entry: e),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RateTile extends ConsumerStatefulWidget {
  const _RateTile({super.key, required this.entry});

  final MetalRateEntry entry;

  @override
  ConsumerState<_RateTile> createState() => _RateTileState();
}

class _RateTileState extends ConsumerState<_RateTile> {
  late MetalRateEntry _entry = widget.entry;
  late final _controller = TextEditingController(
    text: _entry.customRate?.toDecimalString() ?? '',
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<MetalRateEntry> Function() action,
    String done,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = await action();
      if (!mounted) return;
      setState(() {
        _entry = next;
        _controller.text = next.customRate?.toDecimalString() ?? '';
      });
      showMessage(context, done);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save(bool useCustom) {
    final rate = Money.tryParse(_controller.text);
    if (rate == null || rate.paise <= 0) {
      setState(() => _error = 'Enter your rate per ${_entry.unit}');
      return;
    }
    _run(
      () => ref
          .read(metalRateRepositoryProvider)
          .save(_entry.gradeId, rate: rate, useCustom: useCustom),
      useCustom ? 'Your rate is now used' : 'Rate saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    final e = _entry;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(e.gradeName, style: text.titleSmall)),
                Text(
                  e.useCustom ? 'Your rate' : 'MGO rate',
                  style: text.labelMedium?.copyWith(
                    color: e.useCustom ? AppColors.goldInk : AppColors.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'MGO rate today: ${Formatters.money(e.globalRate)}/${e.unit}',
              style: muted,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _controller,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: InputDecoration(
                labelText: 'Your rate per ${e.unit} (₹)',
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use my rate'),
              subtitle: Text(
                e.useCustom
                    ? 'Customers see prices at your rate'
                    : 'Prices follow MGO’s rate',
                style: muted,
              ),
              value: e.useCustom,
              onChanged: _busy
                  ? null
                  : (on) {
                      if (!on) {
                        _run(
                          () => ref
                              .read(metalRateRepositoryProvider)
                              .save(e.gradeId, useCustom: false),
                          'Using MGO’s rate',
                        );
                      } else {
                        _save(true);
                      }
                    },
            ),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: 'Save rate',
                    busy: _busy,
                    onPressed: () => _save(e.useCustom || e.customRate == null),
                  ),
                ),
                if (e.customRate != null) ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: SecondaryButton(
                      label: 'Use MGO rate',
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => ref
                                  .read(metalRateRepositoryProvider)
                                  .clear(e.gradeId),
                              'Using MGO’s rate',
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
