import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/money.dart';
import '../../../core/models/tone.dart';
import '../../../core/rules/listing_rules.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../../shared/widgets/listing_widgets.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/listing_providers.dart';

const _confirmations = {
  ListingAction.submit: (
    'Submit for review?',
    'MGO reviews the listing before customers can see it.',
    'Submit',
  ),
  ListingAction.withdraw: (
    'Withdraw to draft?',
    'It leaves the review queue and returns to your drafts.',
    'Withdraw',
  ),
  ListingAction.pause: (
    'Pause this listing?',
    'Customers will not see it until you resume it.',
    'Pause listing',
  ),
  ListingAction.resume: (
    'Resume this listing?',
    'It becomes visible to customers again.',
    'Resume',
  ),
  ListingAction.markSold: (
    'Mark as sold?',
    'It leaves the marketplace. This cannot be undone in the app.',
    'Mark as sold',
  ),
  ListingAction.delete: (
    'Delete this listing?',
    'It is removed permanently. This cannot be undone.',
    'Delete listing',
  ),
};

IconData _actionIcon(ListingAction action) => switch (action) {
  ListingAction.edit => Icons.edit_outlined,
  ListingAction.submit => Icons.send_outlined,
  ListingAction.withdraw => Icons.undo_rounded,
  ListingAction.pause => Icons.pause_rounded,
  ListingAction.resume => Icons.play_arrow_rounded,
  ListingAction.markSold => Icons.sell_outlined,
  ListingAction.delete => Icons.delete_outline_rounded,
  ListingAction.contactSupport => Icons.support_agent_rounded,
};

class ListingDetailScreen extends ConsumerStatefulWidget {
  const ListingDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ListingDetailScreen> createState() =>
      _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  var _busy = false;
  var _deleted = false;

  Future<void> _run(ListingAction action) async {
    if (_busy) return;
    if (action == ListingAction.edit) {
      context.push(Routes.editListing(widget.id));
      return;
    }
    if (action == ListingAction.contactSupport) {
      context.push(Routes.support);
      return;
    }
    final (title, message, label) = _confirmations[action]!;
    final confirmed = await confirmAction(
      context,
      title: title,
      message: message,
      confirmLabel: label,
      destructive: action == ListingAction.delete,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final repository = ref.read(listingRepositoryProvider);
    final revision = ref.read(dataRevisionProvider.notifier);
    try {
      if (action == ListingAction.delete) {
        await repository.delete(widget.id);
        if (!mounted) return;
        setState(() => _deleted = true);
        showMessage(context, 'Listing deleted.');
        context.pop();
        revision.bump();
      } else {
        final updated = await repository.performAction(widget.id, action);
        revision.bump();
        if (mounted) {
          showMessage(context, 'Listing is now ${updated.status.label}.');
        }
      }
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_deleted) return const Scaffold();
    final detail = ref.watch(listingDetailProvider(widget.id));
    final config = ref.watch(appConfigProvider).value;
    final data = detail.hasError ? null : detail.value;
    if (data == null || config == null) {
      return Scaffold(
        appBar: const HubAppBar(title: 'Listing'),
        body: AsyncView(
          value: detail,
          onRetry: () => ref.invalidate(listingDetailProvider(widget.id)),
          builder: (_) => const SkeletonList(),
        ),
      );
    }
    return Scaffold(
      body: _Body(detail: data, config: config),
      bottomNavigationBar: data.actions.isEmpty
          ? null
          : _Actions(options: data.actions, busy: _busy, onSelected: _run),
    );
  }
}

/// The first action is the main button; the rest sit behind "More".
class _Actions extends StatelessWidget {
  const _Actions({
    required this.options,
    required this.busy,
    required this.onSelected,
  });

  final List<ActionOption> options;
  final bool busy;
  final ValueChanged<ListingAction> onSelected;

  Future<void> _more(BuildContext context) async {
    final picked = await showHubSheet<ListingAction>(
      context,
      title: 'Listing actions',
      builder: (context) => Column(
        children: [
          for (final option in options.skip(1))
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: option.enabled,
              leading: Icon(_actionIcon(option.action)),
              iconColor: option.action == ListingAction.delete
                  ? AppColors.danger
                  : null,
              textColor: option.action == ListingAction.delete
                  ? AppColors.danger
                  : null,
              title: Text(option.action.label),
              subtitle: option.blockedReason == null
                  ? null
                  : Text(option.blockedReason!),
              onTap: () => Navigator.pop(context, option.action),
            ),
        ],
      ),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final main = options.first;
    return StickyActionBar(
      note: main.blockedReason,
      children: [
        if (options.length > 1)
          SecondaryButton(
            label: 'More',
            icon: Icons.more_horiz_rounded,
            onPressed: busy ? null : () => _more(context),
          ),
        PrimaryButton(
          label: main.action.label,
          busy: busy,
          onPressed: main.enabled ? () => onSelected(main.action) : null,
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.detail, required this.config});

  final ListingDetail detail;
  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    final listing = detail.listing;
    final content = listing.content;
    final text = Theme.of(context).textTheme;
    final schema = config.schemas[content.metal];

    String display(FieldSpec spec) {
      final value = content.value(spec.field);
      return switch (spec.kind) {
        FieldKind.money => Formatters.money(Money.tryParse(value)),
        FieldKind.choice =>
          spec.options
                  .where((o) => o.value == value)
                  .map((o) => o.label)
                  .firstOrNull ??
              // A grade that no longer has a rate keeps its purity name.
              (spec.field == ListingField.gradeId ? listing.purity : value),
        _ =>
          spec.field == ListingField.weight
              ? '$value ${content.weightUnit}'
              : value,
      };
    }

    List<Widget> rows(Iterable<FieldSpec> specs) => [
      for (final spec in specs)
        if (spec.field != ListingField.productName &&
            spec.field != ListingField.productDescription &&
            content.value(spec.field).isNotEmpty)
          KeyValueRow(spec.field.label, display(spec)),
    ];

    final category = [
      content.metal?.label,
      config.categoryName(content.categoryId),
      config.subcategoryName(content.categoryId, content.subcategoryId),
    ].nonNulls.join(' · ');
    final description = content.value(ListingField.productDescription);

    final weight = content.value(ListingField.weight);
    final specs = [
      (
        Icons.workspace_premium_rounded,
        'Purity',
        listing.purity.isEmpty ? '—' : listing.purity,
      ),
      (
        Icons.scale_rounded,
        'Weight',
        weight.isEmpty ? '—' : '$weight ${content.weightUnit}',
      ),
      (Icons.verified_rounded, 'Hallmark', content.hasHallmark ? 'Yes' : 'No'),
    ];

    final topInset = MediaQuery.paddingOf(context).top;
    final photoHeight = (MediaQuery.sizeOf(context).height * 0.44).clamp(
      280.0,
      440.0,
    );

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          elevation: 0,
          scrolledUnderElevation: 0,
          expandedHeight: photoHeight - topInset,
          toolbarHeight: 64,
          leadingWidth: 64,
          backgroundColor: AppColors.royal,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          leading: const Center(child: CircleIconButtonOnPhoto()),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: AppSpacing.lg),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xCC011F18),
                  borderRadius: BorderRadius.all(
                    Radius.circular(AppRadius.pill),
                  ),
                ),
                child: SampleDataBadge(onDark: true),
              ),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            // Stops the photo peeking out under the rounded edge.
            background: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: PhotoCarousel(
                images: content.images,
                name: listing.productName,
              ),
            ),
          ),
          // The rounded top of the content sheet.
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(26),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppRadius.sheet),
                ),
              ),
              child: SizedBox(height: 26, width: double.infinity),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.xs,
            AppSpacing.page,
            AppSpacing.xl,
          ),
          sliver: SliverList.list(
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ListingStatusBadge(listing.status),
                  Text(
                    listing.code,
                    style: text.labelMedium?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                listing.productName,
                style: const TextStyle(
                  fontFamily: 'PlayfairDisplay',
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              Text(
                category,
                style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                Formatters.money(listing.expectedSellingPrice),
                style: text.headlineSmall?.copyWith(
                  fontSize: 30,
                  color: AppColors.goldInk,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, (icon, label, value))
                        in specs.indexed) ...[
                      if (index > 0) const SizedBox(width: 10),
                      Expanded(
                        child: MergeSemantics(
                          child: SoftCard(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.sm,
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  icon,
                                  color: AppColors.chartTouches,
                                  size: 26,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(value, style: text.titleSmall),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label,
                                    style: text.labelSmall?.copyWith(
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (listing.adminNote != null) ...[
                const SizedBox(height: AppSpacing.md),
                NoticeCard(
                  tone: listing.status == ListingStatus.rejected
                      ? Tone.danger
                      : Tone.neutral,
                  title: 'Note from MGO',
                  message: listing.adminNote,
                ),
              ],
              if (listing.status == ListingStatus.hold) ...[
                const SizedBox(height: AppSpacing.md),
                const NoticeCard(
                  tone: Tone.booked,
                  title: 'Booked by a customer',
                  message: 'Changes are locked while the booking is open.',
                ),
              ],
              const SectionHeader('Engagement since publishing'),
              if (listing.status.canHaveEngagement) ...[
                MetricTiles(detail.lifetime),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push(Routes.listingAnalytics(listing.id)),
                  icon: const Icon(Icons.insights_rounded),
                  label: const Text('View analytics'),
                ),
              ] else
                const SoftCard(
                  child: Text('Figures appear once the listing is published.'),
                ),
              if (description.isNotEmpty) ...[
                const SectionHeader('Description'),
                SoftCard(child: Text(description, style: text.bodyLarge)),
              ],
              const SectionHeader('Details'),
              SoftCard(
                child: Column(
                  children: [
                    ...rows(schema?.details ?? const []),
                    KeyValueRow('Hallmark', content.hasHallmark ? 'Yes' : 'No'),
                    if (config.exchangeOptions.isNotEmpty)
                      KeyValueRow(
                        'Open to exchange',
                        content.openForExchange ? 'Yes' : 'No',
                      ),
                    ...rows(schema?.more ?? const []),
                  ],
                ),
              ),
              const SectionHeader('Pricing'),
              SoftCard(
                child: Column(children: rows(schema?.pricing ?? const [])),
              ),
              const SectionHeader('Dates'),
              SoftCard(
                child: Column(
                  children: [
                    KeyValueRow('Created', Formatters.date(listing.createdAt)),
                    KeyValueRow(
                      'Last updated',
                      Formatters.date(listing.updatedAt),
                    ),
                    if (listing.publishedAt != null)
                      KeyValueRow(
                        'Published',
                        Formatters.date(listing.publishedAt!),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PhotoCarousel extends StatefulWidget {
  const PhotoCarousel({super.key, required this.images, required this.name});

  final List<ImageRef> images;
  final String name;

  @override
  State<PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<PhotoCarousel> {
  var _page = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    if (images.isEmpty) {
      return const ListingImage(
        null,
        radius: 0,
        semanticLabel: 'No photos yet',
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: images.length,
          onPageChanged: (page) => setState(() => _page = page),
          itemBuilder: (_, index) => ListingImage(
            images[index],
            radius: 0,
            semanticLabel:
                'Photo ${index + 1} of ${images.length} of ${widget.name}',
          ),
        ),
        if (images.length > 1)
          Positioned(
            right: 14,
            bottom: 40,
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xCC011F18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${(_page + 1).clamp(1, images.length)} / ${images.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Back button that stays readable over any photo.
class CircleIconButtonOnPhoto extends StatelessWidget {
  const CircleIconButtonOnPhoto({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: Color(0x99011F18), shape: BoxShape.circle),
    child: CircleBackButton(onDark: true),
  );
}
