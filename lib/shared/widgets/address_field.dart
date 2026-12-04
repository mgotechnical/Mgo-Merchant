import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/config/app_mode.dart';
import '../../core/models/address.dart';
import '../../data/providers/repository_providers.dart';
import 'cards.dart';
import 'sheets.dart';

/// A street address with suggestions while typing. Picking one fills the other
/// address fields; typing without picking works too, and is all that happens
/// when suggestions are unavailable.
class AddressField extends ConsumerStatefulWidget {
  const AddressField({
    super.key,
    required this.controller,
    required this.onPicked,
    required this.decoration,
    this.fieldKey,
    this.enabled = true,
    this.onChanged,
  });

  final TextEditingController controller;

  /// Called after the address field has been filled from a suggestion.
  final ValueChanged<PlaceAddress> onPicked;
  final InputDecoration decoration;
  final Key? fieldKey;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  /// How long typing pauses before asking, to avoid a request per letter.
  static const pause = Duration(milliseconds: 350);

  @override
  ConsumerState<AddressField> createState() => _AddressFieldState();
}

class _AddressFieldState extends ConsumerState<AddressField> {
  final _focus = FocusNode();
  Timer? _timer;
  var _suggestions = const <AddressSuggestion>[];

  /// One search, from the first letter to the chosen address.
  String? _session;

  /// Raised whenever earlier answers stop mattering.
  var _request = 0;
  var _manual = false;
  var _unavailable = false;
  var _filling = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _close();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _close() {
    _timer?.cancel();
    _request++;
    if (mounted && _suggestions.isNotEmpty) {
      setState(() => _suggestions = const []);
    }
  }

  void _typed(String text) {
    widget.onChanged?.call(text);
    final query = text.trim();
    // Clearing the field asks for suggestions again.
    if (query.isEmpty) _manual = false;
    if (query.length < 3 || _manual || _unavailable) return _close();
    _timer?.cancel();
    final request = ++_request;
    _timer = Timer(AddressField.pause, () => _search(query, request));
  }

  Future<void> _search(String query, int request) async {
    List<AddressSuggestion>? found;
    try {
      found = await ref
          .read(addressRepositoryProvider)
          .suggest(query, _session ??= const Uuid().v4());
      _unavailable = found == null;
    } catch (_) {
      // Typing the address still works, so nothing needs saying.
      found = const [];
    }
    if (!mounted || request != _request) return;
    setState(() => _suggestions = found ?? const []);
  }

  Future<void> _pick(AddressSuggestion suggestion) async {
    final session = _session ?? const Uuid().v4();
    _session = null;
    _close();
    setState(() => _filling = true);
    try {
      final address = await ref
          .read(addressRepositoryProvider)
          .details(suggestion.placeId, session);
      if (!mounted) return;
      widget.controller.text = address.addressLine;
      widget.onPicked(address);
      _focus.unfocus();
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Couldn’t load that address. Type it instead.');
      }
    } finally {
      if (mounted) setState(() => _filling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sample = ref.watch(appModeProvider) == AppMode.sample;
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted);
    // Tapping a suggestion must not count as leaving the field.
    return TextFieldTapRegion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: widget.fieldKey,
            controller: widget.controller,
            focusNode: _focus,
            enabled: widget.enabled && !_filling,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.streetAddress,
            inputFormatters: [LengthLimitingTextInputFormatter(160)],
            // Leaves room below the field for the suggestions.
            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 260),
            onChanged: _typed,
            decoration: widget.decoration,
          ),
          if (_filling) const LinearProgressIndicator(minHeight: 2),
          if (_suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: SoftCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (final suggestion in _suggestions)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.location_on_outlined),
                          title: Text(suggestion.title),
                          subtitle: suggestion.subtitle.isEmpty
                              ? null
                              : Text(suggestion.subtitle),
                          onTap: () => _pick(suggestion),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                // Google requires its name beside its results.
                                sample ? 'Sample suggestions' : 'Google Maps',
                                style: muted,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                _manual = true;
                                _close();
                              },
                              child: const Text('Enter manually'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
