import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_mode.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/tone.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../../../shared/widgets/states.dart';
import '../../auth/providers/session_controller.dart';
import '../providers/support_providers.dart';
import 'support_requests.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key, this.subject});

  /// Already written, for example when reporting an enquiry.
  final String? subject;

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  late final _subject = TextEditingController(text: widget.subject);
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
      ref.invalidate(supportRequestsProvider);
      _subject.clear();
      _message.clear();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _open(Uri uri) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      showMessage(context, 'This device cannot open that app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final support = config.value?.support;
    // Only an active merchant has an account to send a request from.
    final canSend =
        ref.watch(appModeProvider) != AppMode.live ||
        (ref.watch(sessionProvider).session?.isActive ?? false);
    return Scaffold(
      appBar: const HubAppBar(title: 'Help and support'),
      body: support == null
          ? AsyncView(
              value: config,
              onRetry: () => ref.invalidate(appConfigProvider),
              builder: (_) => const SizedBox.shrink(),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.page),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (support.hours.isNotEmpty)
                    Text(
                      'Support hours: ${support.hours}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  const SectionHeader('Contact MGO'),
                  SoftCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        if (support.phone.isNotEmpty)
                          ListTile(
                            leading: const Icon(Icons.call_outlined),
                            title: const Text('Call'),
                            subtitle: Text(support.phone),
                            onTap: () =>
                                _open(Uri(scheme: 'tel', path: support.phone)),
                          ),
                        if (support.email.isNotEmpty)
                          ListTile(
                            leading: const Icon(Icons.mail_outline_rounded),
                            title: const Text('Email'),
                            subtitle: Text(support.email),
                            onTap: () => _open(
                              Uri(scheme: 'mailto', path: support.email),
                            ),
                          ),
                        if (support.phone.isEmpty && support.email.isEmpty)
                          const ListTile(
                            leading: Icon(Icons.info_outline_rounded),
                            title: Text(
                              'Contact details are not available right now.',
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (canSend) const SupportRequestList(),
                  if (support.faqs.isNotEmpty)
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
                  if (canSend) ...[
                    const SizedBox(height: AppSpacing.lg),
                    FormSection(
                      title: 'Send a request',
                      icon: Icons.support_agent_rounded,
                      children: [
                        TextField(
                          controller: _subject,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Subject',
                          ),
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
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ),
                    if (_error != null) ...[
                      NoticeCard(tone: Tone.danger, title: _error!),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (_reference != null) ...[
                      NoticeCard(
                        tone: Tone.success,
                        title: ref.watch(appModeProvider) == AppMode.live
                            ? 'Request sent: $_reference'
                            : 'Request checked: $_reference',
                        message: ref.watch(appModeProvider) == AppMode.live
                            ? 'MGO’s reply will appear under Your requests.'
                            : 'This is sample mode, so MGO did not receive it.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    PrimaryButton(
                      label: 'Send request',
                      busy: _sending,
                      onPressed: _send,
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
