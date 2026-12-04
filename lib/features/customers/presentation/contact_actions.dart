import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_mode.dart';
import '../../../core/utils/clock.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/sheets.dart';
import 'crm_widgets.dart';

/// Call and WhatsApp. Disabled for sample records, whose numbers are made up,
/// and where there is no number.
class ContactButtons extends StatelessWidget {
  const ContactButtons({
    super.key,
    required this.phone,
    required this.isSample,
  });

  final String phone;
  final bool isSample;

  Future<void> _open(BuildContext context, Uri uri) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) {
      showMessage(context, 'This device cannot open that app.');
    }
  }

  bool get _off => isSample || phone.isEmpty;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _off
                  ? null
                  : () => _open(context, Uri.parse('tel:+91$phone')),
              icon: const Icon(Icons.call_outlined, size: 20),
              label: const Text('Call'),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _off
                  ? null
                  : () => _open(context, Uri.https('wa.me', '/91$phone')),
              icon: const Icon(Icons.chat_outlined, size: 20),
              label: const Text('WhatsApp'),
            ),
          ),
        ],
      ),
      if (_off)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            isSample
                ? 'Calling is off because this is a made-up sample number.'
                : 'This customer deleted their account.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ),
    ],
  );
}

/// Asks for a date and time in the merchant timezone; returns a UTC instant.
Future<DateTime?> pickFollowUp(
  BuildContext context,
  WidgetRef ref, {
  DateTime? current,
}) async {
  const zone = MerchantTime.ist;
  final clock = ref.read(clockProvider);
  final today = zone.today(clock);
  final initial = current == null ? null : zone.toWall(current);
  DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
  final first = local(today);
  var start = local(initial ?? today.add(const Duration(days: 1)));
  if (start.isBefore(first)) start = first;
  final date = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: first,
    lastDate: first.add(const Duration(days: 365)),
    currentDate: first,
    helpText: 'Follow-up date',
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: initial == null
        ? const TimeOfDay(hour: 11, minute: 0)
        : TimeOfDay(hour: initial.hour, minute: initial.minute),
    helpText: 'Follow-up time (IST)',
  );
  if (time == null || !context.mounted) return null;
  final at = zone.toUtc(
    DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
  );
  if (at.isBefore(clock.nowUtc())) {
    showMessage(context, 'Choose a time in the future.');
    return null;
  }
  return at;
}

class FollowUpCard extends StatelessWidget {
  const FollowUpCard({
    super.key,
    required this.followUp,
    required this.now,
    required this.onSet,
    required this.onClear,
  });

  final DateTime? followUp;
  final DateTime now;
  final VoidCallback? onSet;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (followUp == null)
          const Text('No follow-up scheduled.')
        else
          FollowUpLine(due: followUp!, now: now),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: onSet,
              icon: const Icon(Icons.event_outlined, size: 18),
              label: Text(followUp == null ? 'Schedule' : 'Change'),
            ),
            if (followUp != null)
              TextButton(onPressed: onClear, child: const Text('Mark done')),
          ],
        ),
        Text(
          isSampleMode
              ? 'Reminders show here and on Home. Sample mode sends no '
                    'notifications.'
              : 'Reminders show here and on Home, and you are notified when '
                    'one is due.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
      ],
    ),
  );
}

/// A sheet with one multiline note. Returns the text, or null.
Future<String?> askForNote(
  BuildContext context, {
  required String title,
  String confirmLabel = 'Save note',
  bool allowEmpty = false,
}) => showHubSheet<String>(
  context,
  title: title,
  builder: (_) => _NoteForm(confirmLabel: confirmLabel, allowEmpty: allowEmpty),
);

class _NoteForm extends StatefulWidget {
  const _NoteForm({required this.confirmLabel, required this.allowEmpty});

  final String confirmLabel;
  final bool allowEmpty;

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _text,
        autofocus: !widget.allowEmpty,
        minLines: 3,
        maxLines: 6,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: widget.allowEmpty ? 'Note (optional)' : 'Write a note',
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      FilledButton(
        onPressed: !widget.allowEmpty && _text.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _text.text.trim()),
        child: Text(widget.confirmLabel),
      ),
    ],
  );
}
