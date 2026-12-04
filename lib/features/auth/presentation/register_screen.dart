import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_mode.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/address.dart';
import '../../../core/models/kyc.dart';
import '../../../core/models/registration.dart';
import '../../../core/models/tone.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/address_field.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/jewellery.dart';
import '../../kyc/presentation/document_widgets.dart';
import '../../legal/presentation/legal_links.dart';
import '../providers/session_controller.dart';
import 'login_screen.dart';

/// A new business registers; MGO approves or rejects it.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _business = TextEditingController();
  final _owner = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pincode = TextEditingController();
  final _gst = TextEditingController();
  final _documents = <KycUpload>[];
  var _errors = <String, String>{};
  String? _failure;
  var _sending = false;
  var _done = false;
  var _accepted = false;

  @override
  void initState() {
    super.initState();
    // Live registrations are for the number that was just verified.
    final session = ref.read(sessionProvider).session;
    _phone.text = session?.phone ?? '';
    _business.text = session?.businessName ?? '';
  }

  @override
  void dispose() {
    for (final c in [
      _business,
      _owner,
      _phone,
      _email,
      _address,
      _city,
      _state,
      _pincode,
      _gst,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addDocument() async {
    final upload = await pickDocument(context, ref);
    if (upload == null || !mounted) return;
    setState(() {
      _documents.add(upload);
      _errors.remove('documents');
    });
  }

  void _clearError(String name) {
    if (_errors.containsKey(name)) setState(() => _errors.remove(name));
  }

  void _fillAddress(PlaceAddress address) => setState(() {
    _city.text = address.city;
    _state.text = address.state;
    _pincode.text = address.pincode;
    for (final name in ['addressLine', 'city', 'state', 'pincode']) {
      _errors.remove(name);
    }
  });

  Future<void> _submit() async {
    if (_sending) return;
    final registration = MerchantRegistration(
      businessName: _business.text,
      ownerName: _owner.text,
      phone: _phone.text,
      email: _email.text,
      addressLine: _address.text,
      city: _city.text,
      state: _state.text,
      pincode: _pincode.text,
      gstNumber: _gst.text,
      documents: List.of(_documents),
    );
    final errors = {
      ...registration.validate(),
      if (!_accepted)
        'terms': 'Accept the terms and the privacy policy to register.',
    };
    setState(() {
      _errors = errors;
      _failure = errors.isEmpty
          ? null
          : 'Check the highlighted details and try again.';
    });
    if (errors.isNotEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    try {
      await ref.read(authRepositoryProvider).register(registration);
      if (mounted) setState(() => _done = true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failure = errorMessage(error);
        if (error is AppException) _errors = Map.of(error.fieldErrors);
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _field(
    String name,
    TextEditingController controller,
    String label, {
    IconData? icon,
    TextInputType? keyboard,
    int maxLength = 120,
    TextCapitalization capitalization = TextCapitalization.words,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextField(
      key: ValueKey('register-$name'),
      controller: controller,
      enabled: !_sending,
      keyboardType: keyboard,
      textCapitalization: capitalization,
      textInputAction: TextInputAction.next,
      inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
      onChanged: (_) => _clearError(name),
      decoration: InputDecoration(
        labelText: label,
        errorText: _errors[name],
        prefixIcon: icon == null ? null : Icon(icon),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(appModeProvider) == AppMode.live;
    final verified = ref.watch(sessionProvider).session != null;
    final text = Theme.of(context).textTheme;
    final back = TextButton(
      onPressed: () async {
        if (!live || !verified) return context.go(Routes.login);
        final router = GoRouter.of(context);
        if (_done) await ref.read(sessionProvider.notifier).refresh();
        router.go(Routes.accountStatus);
      },
      child: Text(
        !live || !verified
            ? 'Back to sign in'
            : _done
            ? 'Done'
            : 'Back',
      ),
    );
    return AuthScaffold(
      title: 'Register',
      subtitle: 'Tell us about your business. MGO verifies it before you sell.',
      sheetColor: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _done
            ? [
                NoticeCard(
                  tone: Tone.success,
                  title: live ? 'Registration sent' : 'Details checked',
                  message: live
                      ? 'MGO checks your details and documents, then approves '
                            'or rejects the registration.'
                      : 'This is sample mode, so nothing was sent. Once '
                            'connected, MGO reviews your registration.',
                ),
                const SizedBox(height: AppSpacing.lg),
                back,
              ]
            : [
                FormSection(
                  title: 'Business',
                  icon: Icons.storefront_outlined,
                  children: [
                    _field(
                      'businessName',
                      _business,
                      'Business name',
                      icon: Icons.storefront_outlined,
                    ),
                    _field(
                      'ownerName',
                      _owner,
                      'Owner name',
                      icon: Icons.person_outline_rounded,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: PhoneField(
                        controller: _phone,
                        error: _errors['phone'],
                        enabled: !_sending && !(live && verified),
                      ),
                    ),
                    _field(
                      'email',
                      _email,
                      'Email (optional)',
                      icon: Icons.mail_outline_rounded,
                      keyboard: TextInputType.emailAddress,
                      capitalization: TextCapitalization.none,
                    ),
                    _field(
                      'gstNumber',
                      _gst,
                      'GST number (optional)',
                      icon: Icons.receipt_long_outlined,
                      maxLength: 15,
                      capitalization: TextCapitalization.characters,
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
                        fieldKey: const ValueKey('register-addressLine'),
                        controller: _address,
                        enabled: !_sending,
                        onChanged: (_) => _clearError('addressLine'),
                        onPicked: _fillAddress,
                        decoration: InputDecoration(
                          labelText: 'Address',
                          errorText: _errors['addressLine'],
                          prefixIcon: const Icon(Icons.location_on_outlined),
                        ),
                      ),
                    ),
                    _field(
                      'city',
                      _city,
                      'City',
                      icon: Icons.location_city_outlined,
                      maxLength: 80,
                    ),
                    _field(
                      'state',
                      _state,
                      'State',
                      icon: Icons.map_outlined,
                      maxLength: 80,
                    ),
                    _field(
                      'pincode',
                      _pincode,
                      'PIN code',
                      icon: Icons.pin_drop_outlined,
                      keyboard: TextInputType.number,
                      maxLength: 6,
                    ),
                  ],
                ),
                FormSection(
                  title: 'Documents',
                  subtitle: 'Only MGO staff who verify merchants see them.',
                  icon: Icons.verified_user_outlined,
                  children: [
                    for (final (index, upload) in _documents.indexed)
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
                              : () =>
                                    setState(() => _documents.removeAt(index)),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    if (_documents.length < maxKycDocuments)
                      SecondaryButton(
                        label: 'Add document',
                        icon: Icons.add_a_photo_outlined,
                        onPressed: _sending ? null : _addDocument,
                      ),
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.sm,
                        bottom: AppSpacing.sm,
                      ),
                      child: Text(
                        _errors['documents'] ??
                            'Add your identity and business documents.',
                        style: text.bodySmall?.copyWith(
                          color: _errors.containsKey('documents')
                              ? AppColors.danger
                              : AppColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                Material(
                  type: MaterialType.transparency,
                  child: CheckboxListTile(
                    key: const ValueKey('register-accept'),
                    value: _accepted,
                    onChanged: _sending
                        ? null
                        : (value) => setState(() {
                            _accepted = value ?? false;
                            _errors.remove('terms');
                          }),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    isError: _errors.containsKey('terms'),
                    title: Text(
                      'I accept the terms and conditions and the privacy policy.',
                      style: text.bodyMedium,
                    ),
                    subtitle: _errors['terms'] == null
                        ? null
                        : Text(
                            _errors['terms']!,
                            style: text.bodySmall?.copyWith(
                              color: AppColors.danger,
                            ),
                          ),
                  ),
                ),
                const LegalLinks(),
                const SizedBox(height: AppSpacing.md),
                if (_failure != null) ...[
                  NoticeCard(tone: Tone.danger, title: _failure!),
                  const SizedBox(height: AppSpacing.md),
                ],
                PrimaryButton(
                  label: 'Submit for approval',
                  busy: _sending,
                  onPressed: _submit,
                ),
                const SizedBox(height: AppSpacing.sm),
                back,
              ],
      ),
    );
  }
}
