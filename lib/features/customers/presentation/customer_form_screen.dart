import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/catalog_config.dart';
import '../../../core/models/crm.dart';
import '../../../core/models/tone.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../auth/presentation/login_screen.dart' show PhoneField;
import '../providers/customer_providers.dart';
import 'customers_screen.dart';

class CustomerFormScreen extends ConsumerWidget {
  const CustomerFormScreen({super.key, this.customerId});

  /// Null to add a new customer.
  final String? customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider).value;
    final title = customerId == null ? 'Add customer' : 'Edit customer';
    if (config == null) {
      return Scaffold(
        appBar: HubAppBar(title: title),
        body: const SkeletonList(),
      );
    }
    if (customerId == null) {
      return _Form(title: title, config: config);
    }
    final value = ref.watch(customerProvider(customerId!));
    final customer = value.value;
    if (customer == null) {
      return Scaffold(
        appBar: HubAppBar(title: title),
        body: AsyncView(
          value: value,
          onRetry: () => ref.invalidate(customerProvider(customerId!)),
          builder: (_) => const SkeletonList(),
        ),
      );
    }
    return _Form(title: title, config: config, customer: customer);
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.title, required this.config, this.customer});

  final String title;
  final AppConfig config;
  final Customer? customer;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _name = TextEditingController(text: widget.customer?.name);
  late final _phone = TextEditingController(text: widget.customer?.phone);
  late final _email = TextEditingController(text: widget.customer?.email);
  late final _city = TextEditingController(text: widget.customer?.city);
  final _note = TextEditingController();
  late var _source =
      widget.customer?.source ?? widget.config.customerSources.first;
  late final _tags = {...?widget.customer?.tags};
  var _errors = <String, String>{};
  String? _duplicateId;
  String? _failure;
  var _saving = false;
  var _dirty = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _city, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _touched() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _errors = {};
      _failure = null;
      _duplicateId = null;
    });
    final input = CustomerInput(
      name: _name.text,
      phone: _phone.text,
      source: _source,
      email: _email.text.trim(),
      city: _city.text,
      tags: _tags.toList(),
      note: _note.text,
    );
    final repository = ref.read(customerRepositoryProvider);
    try {
      final id = widget.customer?.id;
      final saved = id == null
          ? await repository.create(input)
          : await repository.update(id, input);
      ref.read(dataRevisionProvider.notifier).bump();
      if (!mounted) return;
      setState(() => _dirty = false);
      showMessage(context, 'Customer saved.');
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      if (id == null) {
        ref.read(customerTabProvider.notifier).select(true);
        context.pushReplacement(Routes.customer(saved.id));
      } else {
        context.pop();
      }
    } catch (error) {
      String? duplicate;
      if (error is AppException && error.kind == AppErrorKind.conflict) {
        try {
          duplicate = (await repository.findByPhone(input.phone))?.id;
        } catch (_) {
          // The message below still explains the problem.
        }
      }
      if (!mounted) return;
      setState(() {
        _duplicateId = duplicate;
        _errors = error is AppException ? {...error.fieldErrors} : {};
        _failure = _errors.isEmpty ? errorMessage(error) : null;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    String? errorKey,
    TextInputType? keyboard,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextField(
      controller: controller,
      enabled: !_saving,
      onChanged: (_) => _touched(),
      keyboardType: keyboard,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 3,
      inputFormatters: [
        LengthLimitingTextInputFormatter(lines == 1 ? 80 : 500),
      ],
      textCapitalization: keyboard == TextInputType.emailAddress
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      textInputAction: lines == 1 ? TextInputAction.next : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        errorText: errorKey == null ? null : _errors[errorKey],
      ),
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
        message: 'What you entered will be lost.',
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
              title: 'Contact',
              icon: Icons.person_outline_rounded,
              children: [
                _field(
                  _name,
                  'Name *',
                  Icons.person_outline_rounded,
                  errorKey: 'name',
                ),
                Listener(
                  onPointerDown: (_) => _touched(),
                  child: PhoneField(
                    controller: _phone,
                    enabled: !_saving,
                    error: _errors['phone'],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _field(
                  _email,
                  'Email',
                  Icons.mail_outline_rounded,
                  errorKey: 'email',
                  keyboard: TextInputType.emailAddress,
                ),
                _field(_city, 'City', Icons.location_on_outlined),
              ],
            ),
            FormSection(
              title: 'Details',
              icon: Icons.sell_outlined,
              children: [
                FieldCard(
                  label: 'How did you meet?',
                  child: ChipSelector<String>(
                    selected: _source,
                    onSelected: (v) => setState(() {
                      _source = v;
                      _dirty = true;
                    }),
                    items: [
                      for (final s in widget.config.customerSources)
                        ChoiceItem(s, s),
                    ],
                  ),
                ),
                FieldCard(
                  label: 'Tags',
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final tag in {
                        ...widget.config.customerTags,
                        ..._tags,
                      })
                        FilterChip(
                          label: Text(tag),
                          selected: _tags.contains(tag),
                          onSelected: (on) => setState(() {
                            on ? _tags.add(tag) : _tags.remove(tag);
                            _dirty = true;
                          }),
                        ),
                    ],
                  ),
                ),
                _field(
                  _note,
                  widget.customer == null ? 'Note' : 'Add a note',
                  Icons.notes_rounded,
                  lines: 2,
                ),
              ],
            ),
            if (_failure != null) ...[
              NoticeCard(
                tone: Tone.danger,
                title: _failure!,
                action: _duplicateId == null ? null : 'View existing customer',
                onAction: _duplicateId == null
                    ? null
                    : () => context.push(Routes.customer(_duplicateId!)),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ],
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        children: [
          PrimaryButton(
            label: 'Save customer',
            busy: _saving,
            onPressed: _save,
          ),
        ],
      ),
    ),
  );
}
