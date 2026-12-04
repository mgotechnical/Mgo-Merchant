import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/media/photo_picker_service.dart';
import '../../../core/models/address.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/promotion.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../providers/promotion_controller.dart';
import 'promotion_widgets.dart';

/// Live listings a banner can open.
final _liveListingsProvider = FutureProvider.autoDispose<List<Listing>>((
  ref,
) async {
  final page = await ref
      .watch(listingRepositoryProvider)
      .fetchPage(const ListingQuery(status: ListingStatus.approved), 1);
  return [for (final item in page.items) item.listing];
});

/// Asks for a banner, or changes one MGO has not approved.
class PromotionFormScreen extends ConsumerWidget {
  const PromotionFormScreen({super.key, this.id});

  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(promotionConfigProvider);
    final existing = id == null ? null : ref.watch(campaignProvider(id!));
    final title = id == null ? 'New banner' : 'Change banner';
    final loaded = config.value;
    if (loaded == null || (existing != null && existing.value == null)) {
      return Scaffold(
        appBar: HubAppBar(title: title),
        body: AsyncView(
          value: existing ?? config,
          onRetry: () {
            ref.invalidate(promotionConfigProvider);
            if (id != null) ref.invalidate(campaignProvider(id!));
          },
          builder: (_) => const SkeletonList(),
        ),
      );
    }
    return _Form(
      title: title,
      id: id,
      config: loaded,
      initial: existing?.value?.draft,
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({
    required this.title,
    required this.config,
    this.id,
    this.initial,
  });

  final String title;
  final String? id;
  final PromotionConfig config;
  final BannerDraft? initial;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _start = widget.initial ?? const BannerDraft();
  late final _name = TextEditingController(text: _start.title);
  late final _area = TextEditingController(text: _start.areaName ?? '');
  late var _image = _start.image;
  late var _reach = _start.reach;
  late var _days = _start.days;
  late var _state = _start.state;
  late var _areaName = _start.areaName;
  late var _latitude = _start.latitude;
  late var _longitude = _start.longitude;
  late var _productId = _start.productId;

  /// One id for this banner, so a retried save cannot make two.
  final _requestId = const Uuid().v4();
  var _errors = const <String, String>{};
  String? _failure;
  var _saving = false;
  var _dirty = false;

  var _suggestions = const <AddressSuggestion>[];
  Timer? _timer;
  String? _session;
  var _search = 0;
  var _searchOff = false;

  /// Null while unknown.
  SlotAvailability? _slot;
  var _slotRequest = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_checkSlot);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _name.dispose();
    _area.dispose();
    super.dispose();
  }

  BannerDraft get _draft => BannerDraft(
    title: _name.text,
    image: _image,
    reach: _reach,
    days: _days,
    state: _reach == BannerReach.state ? _state : null,
    areaName: _reach == BannerReach.local ? _areaName : null,
    latitude: _reach == BannerReach.local ? _latitude : null,
    longitude: _reach == BannerReach.local ? _longitude : null,
    productId: _productId,
  );

  void _change(VoidCallback change, {bool slot = false}) {
    setState(() {
      change();
      _dirty = true;
      _errors = const {};
    });
    if (slot) _checkSlot();
  }

  Future<void> _checkSlot() async {
    final request = ++_slotRequest;
    final ready = switch (_reach) {
      BannerReach.local => _latitude != null,
      BannerReach.state => _state != null,
      BannerReach.india => true,
    };
    setState(() => _slot = null);
    if (!ready) return;
    try {
      final found = await ref
          .read(promotionRepositoryProvider)
          .availability(_draft);
      if (mounted && request == _slotRequest) setState(() => _slot = found);
    } catch (_) {
      // The server checks again before any payment.
    }
  }

  Future<void> _pickImage() async {
    try {
      final picked = await ref
          .read(photoPickerProvider)
          .pick(PhotoSource.gallery, limit: 1, wide: true);
      if (picked.isEmpty || !mounted) return;
      if (picked.first.sizeBytes > 4 * 1024 * 1024) {
        showMessage(context, 'Choose a picture under 4 MB.');
        return;
      }
      _change(() => _image = picked.first);
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
  }

  void _typedArea(String text) {
    // Typing again means the chosen area no longer stands.
    _change(() {
      _areaName = null;
      _latitude = null;
      _longitude = null;
      _slot = null;
    });
    _timer?.cancel();
    final request = ++_search;
    final query = text.trim();
    if (query.length < 3 || _searchOff) {
      setState(() => _suggestions = const []);
      return;
    }
    _timer = Timer(const Duration(milliseconds: 350), () async {
      List<AddressSuggestion>? found;
      try {
        found = await ref
            .read(promotionRepositoryProvider)
            .suggestAreas(query, _session ??= const Uuid().v4());
      } catch (_) {
        found = const [];
      }
      if (!mounted || request != _search) return;
      setState(() {
        _searchOff = found == null;
        _suggestions = found ?? const [];
      });
    });
  }

  Future<void> _pickArea(AddressSuggestion suggestion) async {
    final session = _session ?? const Uuid().v4();
    _session = null;
    _search++;
    setState(() => _suggestions = const []);
    try {
      final point = await ref
          .read(promotionRepositoryProvider)
          .area(suggestion.placeId, session);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      _useArea(point.name, point.latitude, point.longitude);
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
  }

  void _useArea(String name, double latitude, double longitude) {
    _area.text = name;
    _change(() {
      _areaName = name;
      _latitude = latitude;
      _longitude = longitude;
    }, slot: true);
  }

  Future<void> _useShop() async {
    final profile = await ref.read(profileProvider.future);
    if (!mounted) return;
    if (!profile.hasLocation) {
      showMessage(context, 'Set your shop location in your profile first.');
      return;
    }
    final city = profile.city.trim();
    _useArea(
      city.isEmpty ? 'Around my shop' : 'Around my shop, $city',
      profile.latitude!,
      profile.longitude!,
    );
  }

  Future<void> _save({required bool submit}) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      final saved = await ref
          .read(promotionRepositoryProvider)
          .save(_draft, id: widget.id, submit: submit, requestId: _requestId);
      if (!mounted) return;
      setState(() => _dirty = false);
      showMessage(context, submit ? 'Sent for review.' : 'Banner draft saved.');
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      ref.read(dataRevisionProvider.notifier).bump();
      widget.id == null
          ? context.pushReplacement(Routes.promotion(saved.id))
          : context.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errors = error is AppException ? error.fieldErrors : const {};
        _failure = errorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _gap(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.inkMuted);
    final rate = config.rate(_reach, _days);
    final listings = ref.watch(_liveListingsProvider).value ?? const [];
    final radius = config.localRadiusKm;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await confirmAction(
          context,
          title: 'Discard changes?',
          message: 'What you entered since the last save will be lost.',
          confirmLabel: 'Discard changes',
          destructive: true,
        );
        if (!discard || !context.mounted) return;
        setState(() => _dirty = false);
        await WidgetsBinding.instance.endOfFrame;
        if (context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: HubAppBar(title: widget.title),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.page),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormSection(
                title: 'Banner',
                icon: Icons.image_outlined,
                children: [
                  if (_image != null) _gap(BannerPicture(_image, radius: 12)),
                  _gap(
                    SecondaryButton(
                      label: _image == null
                          ? 'Add banner picture'
                          : 'Change picture',
                      icon: Icons.add_photo_alternate_outlined,
                      onPressed: _saving ? null : _pickImage,
                    ),
                  ),
                  _gap(
                    Text(
                      _errors['image'] ??
                          'A wide 16:9 picture with your offer written '
                              'clearly on it.',
                      style: _errors['image'] == null
                          ? muted
                          : muted?.copyWith(color: AppColors.danger),
                    ),
                  ),
                  _gap(
                    TextField(
                      key: const ValueKey('banner-name'),
                      controller: _name,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [LengthLimitingTextInputFormatter(80)],
                      onChanged: (_) => _change(() {}),
                      decoration: InputDecoration(
                        labelText: 'Banner name *',
                        helperText: 'For you and MGO; customers do not see it.',
                        errorText: _errors['title'],
                        prefixIcon: const Icon(Icons.sell_outlined),
                      ),
                    ),
                  ),
                ],
              ),
              FormSection(
                title: 'Where it shows',
                icon: Icons.public_rounded,
                children: [
                  _gap(
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final reach in BannerReach.values)
                          if (config.daysFor(reach).isNotEmpty)
                            ChoiceChip(
                              label: Text(reach.label),
                              selected: _reach == reach,
                              onSelected: (_) => _change(() {
                                _reach = reach;
                                final days = config.daysFor(reach);
                                if (!days.contains(_days)) _days = days.first;
                              }, slot: true),
                            ),
                      ],
                    ),
                  ),
                  if (_reach == BannerReach.local) ...[
                    _gap(
                      TextField(
                        key: const ValueKey('banner-area'),
                        controller: _area,
                        enabled: !_saving,
                        onChanged: _typedArea,
                        decoration: InputDecoration(
                          labelText: 'Area *',
                          helperText:
                              'Customers within $radius km of it see the '
                              'banner.',
                          helperMaxLines: 2,
                          errorText: _errors['areaName'],
                          prefixIcon: const Icon(Icons.location_on_outlined),
                        ),
                      ),
                    ),
                    if (_suggestions.isNotEmpty)
                      _gap(
                        Material(
                          type: MaterialType.transparency,
                          child: Column(
                            children: [
                              for (final suggestion in _suggestions)
                                ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.location_on_outlined,
                                  ),
                                  title: Text(suggestion.title),
                                  subtitle: Text(suggestion.subtitle),
                                  onTap: () => _pickArea(suggestion),
                                ),
                              // Google requires its name beside its results.
                              Text('Google Maps', style: muted),
                            ],
                          ),
                        ),
                      ),
                    _gap(
                      TextButton.icon(
                        onPressed: _saving ? null : _useShop,
                        icon: const Icon(Icons.storefront_outlined, size: 18),
                        label: const Text('Use my shop location'),
                      ),
                    ),
                  ],
                  if (_reach == BannerReach.state)
                    _gap(
                      DropdownButtonFormField<String>(
                        initialValue: config.states.contains(_state)
                            ? _state
                            : null,
                        decoration: InputDecoration(
                          labelText: 'State *',
                          errorText: _errors['state'],
                          prefixIcon: const Icon(Icons.map_outlined),
                        ),
                        items: [
                          for (final state in config.states)
                            DropdownMenuItem(
                              value: state,
                              child: Text(stateLabel(state)),
                            ),
                        ],
                        onChanged: _saving
                            ? null
                            : (state) =>
                                  _change(() => _state = state, slot: true),
                      ),
                    ),
                ],
              ),
              FormSection(
                title: 'How long',
                icon: Icons.calendar_today_outlined,
                children: [
                  _gap(
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final days in config.daysFor(_reach))
                          ChoiceChip(
                            label: Text(
                              '$days days · '
                              '${Formatters.money(config.rate(_reach, days)?.price)}',
                            ),
                            selected: _days == days,
                            onSelected: (_) =>
                                _change(() => _days = days, slot: true),
                          ),
                      ],
                    ),
                  ),
                  _gap(
                    Text(
                      'Prices include GST. You pay after MGO approves the '
                      'banner, within ${config.payWithinDays} days.',
                      style: muted,
                    ),
                  ),
                  if (_slot case final slot? when !slot.freeNow)
                    _gap(
                      NoticeCard(
                        tone: Tone.pending,
                        title: 'All slots here are taken',
                        message: slot.startsAt == null
                            ? 'Banners are not on sale in this place.'
                            : 'One is free from '
                                  '${Formatters.date(slot.startsAt!)}. You can '
                                  'send the banner for review now.',
                      ),
                    ),
                ],
              ),
              FormSection(
                title: 'A tap opens',
                icon: Icons.touch_app_outlined,
                children: [
                  _gap(
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: listings.any((l) => l.id == _productId)
                          ? _productId
                          : '',
                      key: ValueKey('target-${listings.length}'),
                      decoration: InputDecoration(
                        labelText: 'Open',
                        errorText: _errors['productId'],
                        prefixIcon: const Icon(Icons.open_in_new_rounded),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('My shop'),
                        ),
                        for (final listing in listings)
                          DropdownMenuItem(
                            value: listing.id,
                            child: Text(
                              listing.productName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _saving
                          ? null
                          : (id) => _change(
                              () => _productId = id == '' ? null : id,
                            ),
                    ),
                  ),
                ],
              ),
              if (rate != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Text(
                    '${_reach.label} · $_days days · '
                    '${Formatters.money(rate.price)}',
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                ),
              if (_failure != null)
                NoticeCard(tone: Tone.danger, title: _failure!),
            ],
          ),
        ),
        bottomNavigationBar: StickyActionBar(
          children: [
            SecondaryButton(
              label: 'Save draft',
              onPressed: _saving ? null : () => _save(submit: false),
            ),
            PrimaryButton(
              label: 'Send for review',
              busy: _saving,
              onPressed: () => _save(submit: true),
            ),
          ],
        ),
      ),
    );
  }
}
