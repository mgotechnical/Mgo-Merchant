import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/store_rules.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/account.dart';
import '../../../core/media/photo_picker_service.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/money.dart';
import '../../../core/models/tone.dart';
import '../../../core/rules/listing_rules.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../../shared/widgets/sheets.dart';
import '../providers/editor_controller.dart';
import 'live_price_card.dart';

const _stepPadding = EdgeInsets.all(AppSpacing.page);

class CategoryStep extends StatelessWidget {
  const CategoryStep({
    super.key,
    required this.state,
    required this.controller,
    required this.config,
  });

  final EditorState state;
  final EditorController controller;
  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    final content = state.content;
    final category = config.category(content.categoryId);
    return ListView(
      padding: _stepPadding,
      children: [
        FieldCard(
          label: 'Metal',
          required: true,
          error: state.errors[ErrorKeys.metal],
          child: ChipSelector<MetalType>(
            selected: content.metal,
            items: [
              for (final m in config.schemas.keys) ChoiceItem(m, m.label),
            ],
            onSelected: (metal) => controller.selectMetal(metal, config),
          ),
        ),
        FieldCard(
          label: 'Category',
          required: true,
          error: state.errors[ErrorKeys.category],
          child: content.metal == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text('Choose a metal first.'),
                )
              : ChipSelector<String>(
                  selected: content.categoryId,
                  items: [
                    for (final c in config.categoriesFor(content.metal))
                      ChoiceItem(c.id, c.name),
                  ],
                  onSelected: (id) => controller.edit(
                    content.withCategory(id),
                    fixed: [ErrorKeys.category],
                  ),
                ),
        ),
        if (category != null && category.subcategories.isNotEmpty)
          FieldCard(
            label: 'Subcategory (optional)',
            child: ChipSelector<String>(
              selected: content.subcategoryId,
              items: [
                for (final s in category.subcategories)
                  ChoiceItem(s.id, s.name),
              ],
              onSelected: (id) =>
                  controller.edit(content.copyWith(subcategoryId: id)),
            ),
          ),
      ],
    );
  }
}

/// One schema-driven input.
class SchemaField extends StatelessWidget {
  const SchemaField({
    super.key,
    required this.spec,
    required this.state,
    required this.controller,
  });

  final FieldSpec spec;
  final EditorState state;
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final value = state.content.values[spec.field] ?? '';
    final error = state.errors[spec.field.wire];

    if (spec.kind == FieldKind.choice) {
      return FieldCard(
        label: spec.label,
        required: spec.required,
        error: error,
        child: ChipSelector<String>(
          selected: value,
          items: [for (final o in spec.options) ChoiceItem(o.value, o.label)],
          onSelected: (picked) {
            // Optional choices can be tapped again to clear them.
            final next = !spec.required && picked == value ? '' : picked;
            controller.setField(spec.field, next);
            if (spec.field == ListingField.gradeId) {
              // "22K · ₹6,500/g" shows as purity "22K".
              final grade = spec.options.firstWhere((o) => o.value == picked);
              controller.setField(
                ListingField.purity,
                grade.label.split(' · ').first,
              );
            }
          },
        ),
      );
    }

    final numeric =
        spec.kind == FieldKind.money ||
        spec.kind == FieldKind.decimal ||
        spec.kind == FieldKind.integer;
    final multiline = spec.kind == FieldKind.multiline;
    return FieldCard(
      label: spec.label,
      required: spec.required,
      error: error,
      child: TextFormField(
        key: ValueKey(
          '${spec.field.name}-${state.content.metal?.name}-${state.version}',
        ),
        initialValue: value,
        onChanged: (text) => controller.setField(spec.field, text),
        minLines: multiline ? 3 : 1,
        maxLines: multiline ? 6 : 1,
        maxLength: multiline ? spec.maxLength : null,
        textCapitalization: multiline
            ? TextCapitalization.sentences
            : TextCapitalization.words,
        keyboardType: numeric
            ? TextInputType.numberWithOptions(
                decimal: spec.kind != FieldKind.integer,
              )
            : multiline
            ? TextInputType.multiline
            : TextInputType.text,
        textInputAction: multiline
            ? TextInputAction.newline
            : TextInputAction.next,
        inputFormatters: [
          if (numeric)
            FilteringTextInputFormatter.allow(
              RegExp(spec.kind == FieldKind.integer ? r'\d' : r'[\d.]'),
            )
          else if (!multiline)
            LengthLimitingTextInputFormatter(spec.maxLength),
        ],
        style: Theme.of(context).textTheme.bodyLarge,
        decoration: InputDecoration(
          // The surrounding FieldCard draws the box.
          isDense: true,
          filled: false,
          hintText: spec.hint ?? (numeric ? '0' : null),
          prefixText: spec.kind == FieldKind.money ? '₹ ' : null,
          // Keeps the rupee sign in view, so every value starts at the edge.
          floatingLabelBehavior: FloatingLabelBehavior.always,
          semanticCounterText: '',
          contentPadding: const EdgeInsets.symmetric(vertical: 6),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

class DetailsStep extends StatelessWidget {
  const DetailsStep({
    super.key,
    required this.state,
    required this.controller,
    required this.config,
  });

  final EditorState state;
  final EditorController controller;
  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    final content = state.content;
    final schema = config.schemas[content.metal];
    if (schema == null) {
      return const Center(child: Text('Choose a metal first.'));
    }
    final heading = Theme.of(context).textTheme.titleMedium;
    Widget field(FieldSpec spec) =>
        SchemaField(spec: spec, state: state, controller: controller);
    final moreHasError = schema.more.any(
      (s) => state.errors.containsKey(s.field.wire),
    );
    // Not a lazy list: every field must exist to keep focus and errors.
    return SingleChildScrollView(
      padding: _stepPadding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormSection(
            title: 'Product',
            icon: Icons.diamond_outlined,
            children: [
              for (final spec in schema.details) field(spec),
              ToggleCard(
                title: 'Hallmarked',
                subtitle: 'The piece carries a hallmark.',
                value: content.hasHallmark,
                onChanged: (on) =>
                    controller.edit(content.copyWith(hasHallmark: on)),
              ),
            ],
          ),
          FormSection(
            title: 'Price',
            icon: Icons.currency_rupee_rounded,
            children: [
              for (final spec in schema.pricing) field(spec),
              if (config.exchangeOptions.isNotEmpty)
                ToggleCard(
                  title: 'Open to exchange',
                  subtitle: 'Customers may offer jewellery in part payment.',
                  value: content.openForExchange,
                  onChanged: (on) => controller.edit(
                    content.copyWith(openForExchange: on),
                    fixed: [ListingField.exchangeType.wire],
                  ),
                ),
              if (content.openForExchange)
                field(
                  FieldSpec(
                    ListingField.exchangeType,
                    kind: FieldKind.choice,
                    required: true,
                    options: config.exchangeOptions,
                  ),
                ),
            ],
          ),
          if (config.serverPricing) ...[
            LivePriceCard(content),
            const SizedBox(height: AppSpacing.lg),
          ],
          SoftCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              key: ValueKey('more-$moreHasError'),
              initiallyExpanded: moreHasError,
              maintainState: true,
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text('More details (optional)', style: heading),
              children: [for (final spec in schema.more) field(spec)],
            ),
          ),
        ],
      ),
    );
  }
}

class PhotosStep extends ConsumerStatefulWidget {
  const PhotosStep({
    super.key,
    required this.state,
    required this.controller,
    required this.config,
  });

  final EditorState state;
  final EditorController controller;
  final AppConfig config;

  @override
  ConsumerState<PhotosStep> createState() => _PhotosStepState();
}

class _PhotosStepState extends ConsumerState<PhotosStep> {
  var _selected = 0;
  var _picking = false;

  List<ImageRef> get _images => widget.state.content.images;

  void _setImages(List<ImageRef> images) => widget.controller.edit(
    widget.state.content.copyWith(images: images),
    fixed: [ErrorKeys.images],
  );

  Future<void> _add(PhotoSource source) async {
    final rules = widget.config.uploadRules;
    final room = rules.maxImages - _images.length;
    if (_picking) return;
    if (room <= 0) {
      showMessage(context, 'You can add up to ${rules.maxImages} photos.');
      return;
    }
    setState(() => _picking = true);
    try {
      final picked = await ref
          .read(photoPickerProvider)
          .pick(source, limit: room);
      if (!mounted || picked.isEmpty) return;
      String? rejected;
      final accepted = <ImageRef>[];
      for (final photo in picked.take(room)) {
        final problem = ListingValidator.checkImage(
          photo.path,
          photo.sizeBytes,
          rules,
        );
        problem == null ? accepted.add(photo) : rejected = problem;
      }
      if (accepted.isNotEmpty) {
        final first = widget.controller.addImages(accepted);
        setState(() => _selected = first);
      }
      if (rejected != null) showMessage(context, rejected);
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _remove(int index) {
    _setImages([..._images]..removeAt(index));
    setState(() {
      if (_selected >= index && _selected > 0) _selected--;
    });
  }

  void _move(int from, int to) {
    final images = [..._images];
    images.insert(to, images.removeAt(from));
    _setImages(images);
    setState(() => _selected = to);
  }

  @override
  Widget build(BuildContext context) {
    final images = _images;
    final rules = widget.config.uploadRules;
    final text = Theme.of(context).textTheme;
    final selected = images.isEmpty ? 0 : _selected.clamp(0, images.length - 1);
    final error = widget.state.errors[ErrorKeys.images];
    return ListView(
      padding: _stepPadding,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              // Leaves the photo strip and both buttons on screen.
              maxHeight: (MediaQuery.sizeOf(context).height * 0.32).clamp(
                180.0,
                360.0,
              ),
            ),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: images.isEmpty
                  ? const _EmptyViewfinder()
                  : ListingImage(
                      images[selected],
                      radius: 24,
                      semanticLabel: 'Selected photo ${selected + 1}',
                    ),
            ),
          ),
        ),
        if (images.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Move photo earlier',
                onPressed: selected == 0
                    ? null
                    : () => _move(selected, selected - 1),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              TextButton.icon(
                onPressed: selected == 0 ? null : () => _move(selected, 0),
                icon: const Icon(Icons.star_rounded, size: 18),
                label: Text(selected == 0 ? 'Cover photo' : 'Make cover'),
              ),
              IconButton(
                tooltip: 'Move photo later',
                onPressed: selected >= images.length - 1
                    ? null
                    : () => _move(selected, selected + 1),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
        if (images.isNotEmpty)
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (_, index) => SizedBox(
                width: 76,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 8,
                      child: Semantics(
                        button: true,
                        selected: index == selected,
                        label: 'Photo ${index + 1}',
                        child: GestureDetector(
                          onTap: () => setState(() => _selected = index),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                width: 2,
                                color: index == selected
                                    ? AppColors.royal
                                    : Colors.transparent,
                              ),
                            ),
                            child: ListingImage(
                              images[index],
                              width: 58,
                              height: 72,
                              radius: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -8,
                      top: -8,
                      child: IconButton(
                        tooltip: 'Remove photo ${index + 1}',
                        onPressed: () => _remove(index),
                        icon: const CircleAvatar(
                          radius: 11,
                          backgroundColor: AppColors.royal,
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _SourceButton(
              icon: Icons.photo_library_outlined,
              label: 'Gallery',
              onTap: _picking ? null : () => _add(PhotoSource.gallery),
            ),
            const SizedBox(width: AppSpacing.xxl),
            _SourceButton(
              icon: Icons.photo_camera_outlined,
              label: 'Camera',
              primary: true,
              onTap: _picking ? null : () => _add(PhotoSource.camera),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          '${images.length} of ${rules.maxImages} photos · '
          '${rules.extensions.map((e) => e.toUpperCase()).join(', ')} · '
          'up to ${rules.maxMegabytes} MB each',
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.md),
          NoticeCard(tone: Tone.danger, title: error),
        ],
      ],
    );
  }
}

class _EmptyViewfinder extends StatelessWidget {
  const _EmptyViewfinder();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: AppColors.headerGradient,
      borderRadius: BorderRadius.circular(24),
    ),
    child: CustomPaint(
      painter: const _CornerPainter(),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            'Add clear photos that show the piece and its hallmark',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: AppColors.onDark),
          ),
        ),
      ),
    ),
  );
}

/// Camera-style framing corners.
class _CornerPainter extends CustomPainter {
  const _CornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.goldLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const inset = 20.0, arm = 28.0, curve = 10.0;
    for (final (x, y) in [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
      final cx = x > 0 ? inset : size.width - inset;
      final cy = y > 0 ? inset : size.height - inset;
      canvas.drawPath(
        Path()
          ..moveTo(cx, cy + y * arm)
          ..lineTo(cx, cy + y * curve)
          ..quadraticBezierTo(cx, cy, cx + x * curve, cy)
          ..lineTo(cx + x * arm, cy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SourceButton extends StatelessWidget {
  const _SourceButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      IconButton(
        tooltip: 'Add from $label',
        onPressed: onTap,
        style: IconButton.styleFrom(
          minimumSize: const Size(64, 64),
          backgroundColor: primary ? AppColors.gold : AppColors.card,
          foregroundColor: AppColors.royal,
          side: const BorderSide(color: AppColors.hairline),
        ),
        icon: Icon(icon, size: 28),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

/// Why the plan's gold limit stops this save, or null. A listing that is
/// already showing is only checked when its gold weight changes.
String? goldLimitProblem(Subscription? subscription, EditorState state) {
  if (subscription == null || !subscription.active) return null;
  if (state.isPublished &&
      state.content.goldMilligrams == state.original?.content.goldMilligrams) {
    return null;
  }
  return PublishContext.goldBlocker(subscription, state.content);
}

class PreviewStep extends ConsumerWidget {
  const PreviewStep({
    super.key,
    required this.state,
    required this.controller,
    required this.config,
  });

  final EditorState state;
  final EditorController controller;
  final AppConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = state.content;
    final subscription = ref.watch(subscriptionProvider).value;
    final hasLocation = ref.watch(profileProvider).value?.hasLocation ?? true;
    final text = Theme.of(context).textTheme;
    final problems = ListingValidator.validate(
      content,
      config,
      forSubmit: true,
    );
    final name = content.value(ListingField.productName);
    final price = Money.tryParse(
      content.value(ListingField.expectedSellingPrice),
    );
    final weight = content.value(ListingField.weight);
    return ListView(
      padding: _stepPadding,
      children: [
        if (problems.isNotEmpty) ...[
          NoticeCard(
            tone: Tone.pending,
            title:
                '${problems.length} '
                '${problems.length == 1 ? 'item needs' : 'items need'} attention '
                'before submitting',
          ),
          for (final entry in problems.entries)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.error_outline_rounded,
                color: AppColors.danger,
              ),
              title: Text(entry.value),
              trailing: const Text('Fix'),
              onTap: () => controller.goTo(EditorController.stepOf(entry.key)),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (goldLimitProblem(subscription, state) case final heavy?) ...[
          NoticeCard(
            tone: Tone.pending,
            title: 'Above your plan’s gold limit',
            message: StoreRules.subscriptionsRemoved
                ? (state.isPublished
                      ? heavy
                      : '$heavy You can save it as a draft.')
                : (state.isPublished
                      ? '$heavy Upgrade to save this weight.'
                      : '$heavy Save it as a draft, or upgrade to submit it.'),
            action: StoreRules.subscriptionsRemoved ? null : 'View plans',
            onAction: StoreRules.subscriptionsRemoved
                ? null
                : () => context.push(Routes.subscription),
          ),
          const SizedBox(height: AppSpacing.md),
        ] else if (subscription?.active == false && !state.isPublished) ...[
          NoticeCard(
            tone: Tone.pending,
            title: 'You need a plan to submit',
            message: 'You can save this as a draft for now.',
            action: StoreRules.subscriptionsRemoved ? null : 'View plans',
            onAction: StoreRules.subscriptionsRemoved
                ? null
                : () => context.push(Routes.subscription),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (config.serverPricing && !hasLocation) ...[
          NoticeCard(
            tone: Tone.pending,
            title: 'Set your shop location',
            message: 'Listings need it before they can be submitted.',
            action: 'Open profile',
            onAction: () => context.push(Routes.editProfile),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (state.needsReview(config)) ...[
          const NoticeCard(
            tone: Tone.pending,
            title: 'This change needs a new review',
            message:
                'Saving sends the listing back to MGO. It is hidden from '
                'customers until approved.',
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // As a customer meets it: the picture, the name, the price, the facts.
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PreviewPhotos(content.images),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Untitled listing' : name,
                      style: text.titleLarge,
                    ),
                    Text(
                      [
                        content.metal?.label,
                        if (content.categoryId != null)
                          config.categoryName(content.categoryId),
                      ].nonNulls.join(' · '),
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                    if (!config.serverPricing) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        Formatters.money(price),
                        style: text.headlineSmall?.copyWith(
                          color: AppColors.goldInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (config.serverPricing) ...[
          LivePriceCard(content),
          const SizedBox(height: AppSpacing.md),
        ],
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Details', style: text.titleMedium),
              if (content.value(ListingField.productDescription).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(content.value(ListingField.productDescription)),
                ),
              const Divider(height: AppSpacing.xl),
              KeyValueRow(
                'Purity',
                content.value(ListingField.purity).isEmpty
                    ? '—'
                    : content.value(ListingField.purity),
              ),
              KeyValueRow(
                'Weight',
                weight.isEmpty ? '—' : '$weight ${content.weightUnit}',
              ),
              KeyValueRow('Hallmark', content.hasHallmark ? 'Yes' : 'No'),
              KeyValueRow('Photos', '${content.images.length}'),
            ],
          ),
        ),
      ],
    );
  }
}

/// The photos in their listing shape, framed so a picture is never mistaken for
/// part of the screen.
class _PreviewPhotos extends StatelessWidget {
  const _PreviewPhotos(this.images);

  final List<ImageRef> images;

  Widget _framed(ImageRef? image, double height, String label) => Container(
    height: height,
    foregroundDecoration: BoxDecoration(
      border: Border.all(color: AppColors.hairline),
      borderRadius: BorderRadius.circular(height > 100 ? 16 : 10),
    ),
    child: AspectRatio(
      aspectRatio: 3 / 4,
      child: ListingImage(
        image,
        radius: height > 100 ? 16 : 10,
        semanticLabel: label,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.fieldFill,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          _framed(images.firstOrNull, 280, 'Cover photo'),
          const SizedBox(height: AppSpacing.sm),
          Text(
            images.isEmpty ? 'No photo yet' : 'Cover photo',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: AppColors.inkMuted),
          ),
          if (images.length > 1) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (index, image) in images.indexed.skip(1))
                  _framed(image, 72, 'Photo ${index + 1}'),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
