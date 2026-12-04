import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/location/location_service.dart';
import '../../../core/media/photo_picker_service.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/listing.dart';
import '../../../core/models/merchant.dart';
import '../../../core/models/tone.dart';
import '../../../core/rules/listing_rules.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/address_field.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../../shared/widgets/metrics.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';

class ProfileEditScreen extends ConsumerWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final config = ref.watch(appConfigProvider).value;
    final data = profile.value;
    if (data == null || config == null) {
      return Scaffold(
        appBar: const HubAppBar(title: 'Edit profile'),
        body: AsyncView(
          value: profile,
          onRetry: () => ref.invalidate(profileProvider),
          builder: (_) => const SkeletonList(),
        ),
      );
    }
    return _Form(profile: data, config: config);
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.profile, required this.config});

  final MerchantProfile profile;
  final AppConfig config;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _formKey = GlobalKey<FormState>();
  late final _initial = widget.profile;
  late final _business = TextEditingController(text: _initial.businessName);
  late final _owner = TextEditingController(text: _initial.ownerName);
  late final _email = TextEditingController(text: _initial.email);
  late final _address = TextEditingController(text: _initial.addressLine);
  late final _city = TextEditingController(text: _initial.city);
  late final _state = TextEditingController(text: _initial.state);
  late final _pincode = TextEditingController(text: _initial.pincode);
  late final _categories = {..._initial.categoryIds};
  late ImageRef? _logo = _initial.logo;
  late double? _latitude = _initial.latitude;
  late double? _longitude = _initial.longitude;
  var _locating = false;
  var _saving = false;
  var _dirty = false;
  String? _failure;

  @override
  void dispose() {
    for (final c in [
      _business,
      _owner,
      _email,
      _address,
      _city,
      _state,
      _pincode,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickLogo() async {
    try {
      final picked = await ref
          .read(photoPickerProvider)
          .pick(PhotoSource.gallery, limit: 1, portrait: false);
      if (picked.isEmpty || !mounted) return;
      final problem = ListingValidator.checkImage(
        picked.first.path,
        picked.first.sizeBytes,
        widget.config.uploadRules,
      );
      if (problem != null) {
        showMessage(context, problem);
        return;
      }
      setState(() {
        _logo = picked.first;
        _dirty = true;
      });
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final (latitude, longitude) = await ref
          .read(locationServiceProvider)
          .current();
      if (!mounted) return;
      setState(() {
        _latitude = latitude;
        _longitude = longitude;
        _dirty = true;
      });
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await ref
          .read(merchantRepositoryProvider)
          .updateProfile(
            _initial.copyWith(
              businessName: _business.text.trim(),
              ownerName: _owner.text.trim(),
              email: _email.text.trim(),
              addressLine: _address.text.trim(),
              city: _city.text.trim(),
              state: _state.text.trim(),
              pincode: _pincode.text.trim(),
              categoryIds: _categories.toList(),
              logo: _logo,
              latitude: _latitude,
              longitude: _longitude,
            ),
          );
      ref.read(dataRevisionProvider.notifier).bump();
      if (!mounted) return;
      setState(() => _dirty = false);
      showMessage(context, 'Profile saved.');
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) setState(() => _failure = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required IconData icon,
    bool required = false,
    TextInputType? keyboard,
    int? maxLength,
    String? Function(String value)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextFormField(
      controller: controller,
      enabled: !_saving,
      keyboardType: keyboard,
      textInputAction: TextInputAction.next,
      textCapitalization: keyboard == null
          ? TextCapitalization.words
          : TextCapitalization.none,
      inputFormatters: [LengthLimitingTextInputFormatter(maxLength ?? 120)],
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        prefixIcon: Icon(icon),
      ),
      validator: (text) {
        final value = text?.trim() ?? '';
        if (required && value.isEmpty) return '$label is required.';
        return value.isEmpty ? null : check?.call(value);
      },
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final discard = await confirmAction(
        context,
        title: 'Discard changes?',
        message: 'Your profile edits will be lost.',
        confirmLabel: 'Discard changes',
        destructive: true,
      );
      if (!discard || !context.mounted) return;
      setState(() => _dirty = false);
      await WidgetsBinding.instance.endOfFrame;
      if (context.mounted) context.pop();
    },
    child: Scaffold(
      appBar: const HubAppBar(title: 'Edit profile'),
      body: Form(
        key: _formKey,
        onChanged: () {
          if (!_dirty) setState(() => _dirty = true);
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.page),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Column(
                  children: [
                    _logo == null
                        ? InitialsAvatar(_business.text, radius: 44)
                        : ListingImage(
                            _logo,
                            width: 88,
                            height: 88,
                            radius: 44,
                            semanticLabel: 'Business logo',
                          ),
                    TextButton(
                      onPressed: _saving ? null : _pickLogo,
                      child: const Text('Change logo'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              FormSection(
                title: 'Business',
                icon: Icons.storefront_outlined,
                children: [
                  _field(
                    _business,
                    'Business name',
                    icon: Icons.storefront_outlined,
                    required: true,
                  ),
                  _field(
                    _owner,
                    'Owner name',
                    icon: Icons.person_outline_rounded,
                    required: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: TextFormField(
                      initialValue: Formatters.phone(_initial.phone),
                      enabled: false,
                      decoration: const InputDecoration(
                        labelText: 'Login number',
                        helperText: 'Contact support to change it.',
                        prefixIcon: Icon(Icons.phone_iphone_rounded),
                      ),
                    ),
                  ),
                  _field(
                    _email,
                    'Email',
                    icon: Icons.mail_outline_rounded,
                    keyboard: TextInputType.emailAddress,
                    check: (v) =>
                        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
                        ? null
                        : 'Enter a valid email address.',
                  ),
                ],
              ),
              FormSection(
                title: 'Shop address',
                icon: Icons.location_on_outlined,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: AddressField(
                      controller: _address,
                      enabled: !_saving,
                      onPicked: (address) => setState(() {
                        _city.text = address.city;
                        _state.text = address.state;
                        _pincode.text = address.pincode;
                        _dirty = true;
                      }),
                      decoration: const InputDecoration(
                        labelText: 'Address',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                  ),
                  _field(_city, 'City', icon: Icons.location_city_outlined),
                  _field(_state, 'State', icon: Icons.map_outlined),
                  _field(
                    _pincode,
                    'PIN code',
                    icon: Icons.pin_drop_outlined,
                    keyboard: TextInputType.number,
                    maxLength: 6,
                    check: (v) => RegExp(r'^\d{6}$').hasMatch(v)
                        ? null
                        : 'Enter a 6-digit PIN code.',
                  ),
                  FieldCard(
                    label: 'Shop location',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _latitude == null || _longitude == null
                              ? 'Not set. Stand in your shop and use the '
                                    'button below.'
                              : 'Set at ${_latitude!.toStringAsFixed(5)}, '
                                    '${_longitude!.toStringAsFixed(5)}',
                        ),
                        TextButton.icon(
                          onPressed: _saving || _locating
                              ? null
                              : _useCurrentLocation,
                          icon: const Icon(Icons.my_location_rounded, size: 18),
                          label: Text(
                            _locating ? 'Finding you…' : 'Use current location',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              FormSection(
                title: 'Categories you sell',
                icon: Icons.category_outlined,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final category in widget.config.categories)
                          FilterChip(
                            label: Text(
                              '${category.metal.label} · ${category.name}',
                            ),
                            selected: _categories.contains(category.id),
                            onSelected: (on) => setState(() {
                              on
                                  ? _categories.add(category.id)
                                  : _categories.remove(category.id);
                              _dirty = true;
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_failure != null)
                NoticeCard(tone: Tone.danger, title: _failure!),
            ],
          ),
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        children: [
          PrimaryButton(label: 'Save profile', busy: _saving, onPressed: _save),
        ],
      ),
    ),
  );
}
