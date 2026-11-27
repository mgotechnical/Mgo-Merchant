import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/tone.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/states.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  var _sending = false;
  String? _reference;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
      _reference = null;
    });
    try {
      final reference = await ref
          .read(supportRepositoryProvider)
          .createRequest(subject: _subject.text, message: _message.text);
      if (!mounted) return;
      setState(() => _reference = reference);
      _subject.clear();
      _message.clear();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final support = ref.watch(appConfigProvider).value?.support;
    return Scaffold(
      appBar: const HubAppBar(title: 'Help and support'),
      body: support == null
          ? const SkeletonList()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.page),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Support hours: ${support.hours}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                  ),
                  const SectionHeader('Common questions'),
                  for (final faq in support.faqs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: SoftCard(
                        padding: EdgeInsets.zero,
                        child: ExpansionTile(
                          shape: const Border(),
                          collapsedShape: const Border(),
                          title: Text(faq.question),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.lg,
                          ),
                          expandedAlignment: Alignment.centerLeft,
                          children: [Text(faq.answer)],
                        ),
                      ),
                    ),
                  const SectionHeader('Send a request'),
                  TextField(
                    controller: _subject,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Subject'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _message,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'How can we help?',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (_error != null) ...[
                    NoticeCard(tone: Tone.danger, title: _error!),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (_reference != null) ...[
                    NoticeCard(
                      tone: Tone.success,
                      title: 'Request checked: $_reference',
                      message:
                          'This is sample mode, so MGO did not receive it.',
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  PrimaryButton(
                    label: 'Send request',
                    busy: _sending,
                    onPressed: _send,
                  ),
                ],
              ),
            ),
    );
  }
}
