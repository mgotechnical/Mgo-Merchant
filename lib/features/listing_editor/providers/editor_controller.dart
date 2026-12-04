import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/listing.dart';
import '../../../core/rules/listing_rules.dart';
import '../../../data/providers/repository_providers.dart';

enum EditorStep {
  category('Category'),
  details('Details'),
  photos('Photos'),
  preview('Preview');

  const EditorStep(this.label);
  final String label;
}

enum SaveKind { draft, submit }

class EditorState {
  const EditorState({
    this.loading = false,
    this.loadError,
    this.original,
    this.content = const ListingContent(),
    this.baseline = const ListingContent(),
    this.step = EditorStep.category,
    this.errors = const {},
    this.saving,
    this.version = 0,
    this.uploadProgress,
  });

  /// From 0 to 1 while photos are uploading.
  final double? uploadProgress;

  final bool loading;
  final Object? loadError;

  /// The stored listing, once it exists.
  final Listing? original;
  final ListingContent content;

  /// Content as last loaded or saved.
  final ListingContent baseline;
  final EditorStep step;
  final Map<String, String> errors;
  final SaveKind? saving;

  /// Changes when content is replaced, so text fields rebuild.
  final int version;

  bool get dirty => !content.sameAs(baseline);

  /// Live, paused and pending listings are saved in place.
  bool get isPublished =>
      original != null &&
      original!.status != ListingStatus.draft &&
      original!.status != ListingStatus.rejected;

  bool needsReview(AppConfig config) =>
      original != null &&
      ListingActionPolicy.requiresReview(
        original!,
        content,
        serverPricing: config.serverPricing,
      );

  EditorState copyWith({
    Listing? original,
    ListingContent? content,
    ListingContent? baseline,
    EditorStep? step,
    Map<String, String>? errors,
    SaveKind? saving,
    bool clearSaving = false,
    double? uploadProgress,
  }) => EditorState(
    loading: loading,
    loadError: loadError,
    original: original ?? this.original,
    content: content ?? this.content,
    baseline: baseline ?? this.baseline,
    step: step ?? this.step,
    errors: errors ?? this.errors,
    saving: clearSaving ? null : saving ?? this.saving,
    version: version,
    uploadProgress: clearSaving ? null : uploadProgress ?? this.uploadProgress,
  );
}

class EditorController extends Notifier<EditorState> {
  EditorController(this.listingId);

  /// Null when creating.
  final String? listingId;

  var _version = 0;

  @override
  EditorState build() {
    if (listingId == null) return const EditorState();
    Future.microtask(load);
    return const EditorState(loading: true);
  }

  Future<void> load() async {
    final id = state.original?.id ?? listingId;
    if (id == null) return;
    state = const EditorState(loading: true);
    try {
      final detail = await ref.read(listingRepositoryProvider).getById(id);
      if (!ref.mounted) return;
      final listing = detail.listing;
      state = EditorState(
        original: listing,
        content: listing.content,
        baseline: listing.content,
        step: EditorStep.details,
        version: ++_version,
      );
    } catch (error) {
      if (ref.mounted) state = EditorState(loadError: error);
    }
  }

  /// Applies an edit and clears the errors of whatever changed.
  void edit(ListingContent content, {List<String> fixed = const []}) {
    if (state.saving != null) return;
    state = state.copyWith(
      content: content,
      errors: {
        for (final e in state.errors.entries)
          if (!fixed.contains(e.key)) e.key: e.value,
      },
    );
  }

  void setField(ListingField field, String value) =>
      edit(state.content.withValue(field, value), fixed: [field.wire]);

  /// Chooses the metal and fills in the usual values for it.
  void selectMetal(MetalType metal, AppConfig config) {
    var content = state.content.withMetal(metal);
    for (final spec in config.schemas[metal]?.all ?? const <FieldSpec>[]) {
      final initial = spec.initial;
      if (initial != null && content.value(spec.field).isEmpty) {
        content = content.withValue(spec.field, initial);
      }
    }
    edit(content, fixed: [ErrorKeys.metal, ErrorKeys.category]);
  }

  /// Appends photos to the latest list; returns where the first one landed.
  int addImages(List<ImageRef> added) {
    final current = state.content.images;
    edit(
      state.content.copyWith(images: [...current, ...added]),
      fixed: [ErrorKeys.images],
    );
    return current.length;
  }

  void goTo(EditorStep step) => state = state.copyWith(step: step);

  /// Errors belonging to one step, for a complete listing.
  Map<String, String> errorsFor(EditorStep step, AppConfig config) {
    final all = ListingValidator.validate(
      state.content,
      config,
      forSubmit: true,
    );
    return {
      for (final e in all.entries)
        if (stepOf(e.key) == step) e.key: e.value,
    };
  }

  static EditorStep stepOf(String errorKey) => switch (errorKey) {
    ErrorKeys.metal || ErrorKeys.category => EditorStep.category,
    ErrorKeys.images => EditorStep.photos,
    _ => EditorStep.details,
  };

  /// Moves forward when the current step is complete.
  void next(AppConfig config) {
    final errors = errorsFor(state.step, config);
    if (errors.isNotEmpty) {
      state = state.copyWith(errors: errors);
      return;
    }
    if (state.step.index < EditorStep.values.length - 1) {
      state = state.copyWith(
        errors: const {},
        step: EditorStep.values[state.step.index + 1],
      );
    }
  }

  /// Saves; [submit] sends it to review. Null when it failed or is already
  /// running. Entered values are always kept.
  Future<Listing?> save({required bool submit}) async {
    if (state.saving != null) return null;
    state = state.copyWith(
      saving: submit ? SaveKind.submit : SaveKind.draft,
      errors: const {},
    );
    final content = state.content;
    try {
      final saved = await ref
          .read(listingRepositoryProvider)
          .save(
            content,
            id: state.original?.id,
            expectedUpdatedAt: state.original?.updatedAt,
            expectedVersion: state.original?.version,
            submit: submit,
            onProgress: (progress) {
              if (ref.mounted && state.saving != null) {
                state = state.copyWith(uploadProgress: progress);
              }
            },
          );
      ref.read(dataRevisionProvider.notifier).bump();
      if (ref.mounted) {
        state = state.copyWith(
          original: saved,
          baseline: content,
          clearSaving: true,
        );
      }
      return saved;
    } catch (error) {
      if (!ref.mounted) return null;
      final fields = error is AppException
          ? error.fieldErrors
          : const <String, String>{};
      state = state.copyWith(
        clearSaving: true,
        errors: fields,
        step: fields.isEmpty ? state.step : stepOf(fields.keys.first),
      );
      rethrow;
    }
  }
}

final editorProvider = NotifierProvider.autoDispose
    .family<EditorController, EditorState, String?>(EditorController.new);
