import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_mode.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/listing.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/editor_controller.dart';
import '../providers/price_preview.dart';
import 'editor_steps.dart';

class ListingEditorScreen extends ConsumerStatefulWidget {
  const ListingEditorScreen({super.key, this.listingId});

  /// Null to create a new listing.
  final String? listingId;

  @override
  ConsumerState<ListingEditorScreen> createState() =>
      _ListingEditorScreenState();
}

class _ListingEditorScreenState extends ConsumerState<ListingEditorScreen> {
  Listing? _submitted;
  var _leaving = false;
  var _round = 0;

  EditorController get _controller =>
      ref.read(editorProvider(widget.listingId).notifier);

  @override
  void initState() {
    super.initState();
    // Grades are listed with today's rates.
    if (ref.read(appModeProvider) == AppMode.live) {
      Future.microtask(() => ref.invalidate(appConfigProvider));
    }
  }

  void _close() {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.canPop() ? context.pop() : context.go(Routes.listings);
    });
  }

  Future<void> _back(EditorState state) async {
    if (state.saving != null) return;
    // Step back through the form before leaving it.
    final first = state.original == null
        ? EditorStep.category
        : EditorStep.details;
    if (state.step.index > first.index) {
      _controller.goTo(EditorStep.values[state.step.index - 1]);
      return;
    }
    await _confirmLeave(state);
  }

  Future<void> _confirmLeave(EditorState state) async {
    if (state.dirty) {
      final discard = await confirmAction(
        context,
        title: 'Discard changes?',
        message: 'What you entered since the last save will be lost.',
        confirmLabel: 'Discard changes',
        destructive: true,
      );
      if (!discard || !mounted) return;
    }
    _close();
  }

  Future<void> _save({required bool submit}) async {
    final before = ref.read(editorProvider(widget.listingId));
    final config = ref.read(appConfigProvider).value;
    if (config != null && before.needsReview(config)) {
      final proceed = await confirmAction(
        context,
        title: 'Send back for review?',
        message:
            'These changes hide the listing from customers until MGO approves '
            'it again.',
        confirmLabel: 'Save and send for review',
      );
      if (!proceed || !mounted) return;
    }
    try {
      final saved = await _controller.save(submit: submit);
      if (saved == null || !mounted) return;
      final sentForReview =
          saved.status == ListingStatus.pending &&
          before.original?.status != ListingStatus.pending;
      if (submit && sentForReview) {
        setState(() => _submitted = saved);
        return;
      }
      showMessage(
        context,
        sentForReview
            ? 'Saved and sent for review.'
            : saved.status == ListingStatus.draft
            ? 'Draft saved.'
            : 'Changes saved.',
      );
      _close();
    } catch (error) {
      if (!mounted) return;
      if (error is AppException && error.kind == AppErrorKind.conflict) {
        final reload = await confirmAction(
          context,
          title: 'Listing changed',
          message:
              '${error.message} Reload the latest version? Your unsaved '
              'edits will be replaced.',
          confirmLabel: 'Reload latest',
        );
        if (reload) await _controller.load();
        return;
      }
      showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final submitted = _submitted;
    if (submitted != null) {
      return _SubmittedView(
        listing: submitted,
        onAnother: () {
          ref.invalidate(editorProvider(widget.listingId));
          setState(() {
            _submitted = null;
            _round++;
          });
        },
      );
    }
    final state = ref.watch(editorProvider(widget.listingId));
    final config = ref.watch(appConfigProvider).value;
    final title = widget.listingId == null ? 'New listing' : 'Edit listing';

    final configError = ref.watch(appConfigProvider).error;
    if (config == null && configError != null) {
      return Scaffold(
        appBar: HubAppBar(title: title),
        body: ErrorState(
          error: configError,
          onRetry: () => ref.invalidate(appConfigProvider),
        ),
      );
    }
    if (state.loading || config == null) {
      return Scaffold(
        appBar: HubAppBar(title: title),
        body: const SkeletonList(),
      );
    }
    if (state.loadError != null) {
      return Scaffold(
        appBar: HubAppBar(title: title),
        body: ErrorState(error: state.loadError!, onRetry: _controller.load),
      );
    }

    return PopScope(
      canPop: _leaving || !state.dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back(state);
      },
      child: Scaffold(
        appBar: HubAppBar(
          title: title,
          onBack: () => _back(state),
          actions: [
            IconButton(
              tooltip: 'Close',
              onPressed: state.saving == null
                  ? () => _confirmLeave(state)
                  : null,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            _StepHeader(state: state, onSelected: _controller.goTo),
            Expanded(child: _step(state, config)),
          ],
        ),
        bottomNavigationBar: _bar(state, config),
      ),
    );
  }

  Widget _step(EditorState state, AppConfig config) {
    final key = ValueKey('${state.step.name}-${state.version}-$_round');
    return switch (state.step) {
      EditorStep.category => CategoryStep(
        key: key,
        state: state,
        controller: _controller,
        config: config,
      ),
      EditorStep.details => DetailsStep(
        key: key,
        state: state,
        controller: _controller,
        config: config,
      ),
      EditorStep.photos => PhotosStep(
        key: key,
        state: state,
        controller: _controller,
        config: config,
      ),
      EditorStep.preview => PreviewStep(
        key: key,
        state: state,
        controller: _controller,
        config: config,
      ),
    };
  }

  Widget _bar(EditorState state, AppConfig config) {
    final saving = state.saving;
    final last = state.step == EditorStep.preview;
    // Nothing is sent for review until its current price has been shown.
    var priced = true;
    if (config.serverPricing && last) {
      final key = PriceKey.of(state.content);
      final preview = key == null ? null : ref.watch(pricePreviewProvider(key));
      priced = preview != null && preview.hasValue && !preview.isLoading;
    }
    final heavy =
        last &&
        goldLimitProblem(ref.watch(subscriptionProvider).value, state) != null;
    final progress = state.uploadProgress;
    final uploading = progress == null || progress >= 1
        ? null
        : 'Uploading ${(progress * 100).floor()}%';
    final rejected = state.original?.status == ListingStatus.rejected;
    return StickyActionBar(
      children: [
        if (!state.isPublished)
          SecondaryButton(
            label: saving == SaveKind.draft
                ? uploading ?? 'Saving…'
                : 'Save draft',
            onPressed: saving == null ? () => _save(submit: false) : null,
          ),
        if (!last)
          PrimaryButton(
            label: 'Next',
            onPressed: saving == null
                ? () {
                    FocusScope.of(context).unfocus();
                    _controller.next(config);
                  }
                : null,
          )
        else if (state.isPublished)
          PrimaryButton(
            label: uploading ?? 'Save changes',
            busy: saving != null && uploading == null,
            onPressed: state.dirty && priced && !heavy && saving == null
                ? () => _save(submit: false)
                : null,
          )
        else
          PrimaryButton(
            label: saving == SaveKind.submit && uploading != null
                ? uploading
                : rejected
                ? 'Resubmit'
                : 'Submit',
            busy: saving == SaveKind.submit && uploading == null,
            onPressed: saving == null && priced && !heavy
                ? () => _save(submit: true)
                : null,
          ),
      ],
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.state, required this.onSelected});

  final EditorState state;
  final ValueChanged<EditorStep> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
    child: Row(
      children: [
        for (final step in EditorStep.values)
          Expanded(
            child: Semantics(
              button: step.index < state.step.index,
              selected: step == state.step,
              label:
                  'Step ${step.index + 1} of ${EditorStep.values.length}, '
                  '${step.label}',
              excludeSemantics: true,
              child: InkWell(
                // Only earlier steps can be jumped to.
                onTap: step.index < state.step.index
                    ? () => onSelected(step)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    children: [
                      Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: step.index <= state.step.index
                              ? AppColors.gold
                              : AppColors.hairline,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          step.label,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: step == state.step
                                    ? AppColors.ink
                                    : AppColors.inkMuted,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _SubmittedView extends StatelessWidget {
  const _SubmittedView({required this.listing, required this.onAnother});

  final Listing listing;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmptyState(
                icon: Icons.mark_email_read_outlined,
                title: 'Sent for review',
                message:
                    '${listing.productName} (${listing.code}) is pending. You '
                    'will be notified when MGO has reviewed it.',
              ),
              PrimaryButton(
                label: 'View listing',
                onPressed: () =>
                    context.pushReplacement(Routes.listing(listing.id)),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: onAnother,
                child: const Text('Add another'),
              ),
              TextButton(
                onPressed: () => context.go(Routes.listings),
                child: const Text('Back to listings'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
