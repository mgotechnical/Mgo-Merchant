import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/tone.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/mock/mock_auth_repository.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/chips.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/sheets.dart';
import '../providers/session_controller.dart';

/// "+91" prefixed ten digit field shared by sign-in and registration.
class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    this.error,
    this.onSubmitted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String? error;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    keyboardType: TextInputType.phone,
    autofillHints: const [AutofillHints.telephoneNumberNational],
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(10),
    ],
    onSubmitted: onSubmitted,
    decoration: InputDecoration(
      labelText: 'Mobile number',
      prefixIcon: const Icon(Icons.phone_iphone_rounded),
      prefixText: '+91 ',
      errorText: error,
    ),
  );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  String? _error;
  var _sending = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final phone = _phone.text;
    if (!MockAuthRepository.isValidPhone(phone)) {
      setState(() => _error = 'Enter a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).requestOtp(phone);
      if (!mounted) return;
      context.push('${Routes.otp}?phone=$phone');
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickSample() async {
    final phone = await showHubSheet<String>(
      context,
      title: 'Sample accounts',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Made-up numbers for trying each account state.'),
          for (final account in MockAuthRepository.accounts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(Formatters.phone(account.phone)),
              trailing: StatusBadge(account.status.label, account.status.tone),
              onTap: () => Navigator.pop(context, account.phone),
            ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Any other number'),
            trailing: StatusBadge('Not registered', Tone.neutral),
          ),
        ],
      ),
    );
    if (phone != null) {
      setState(() {
        _phone.text = phone;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AuthScaffold(
      title: 'Hello!',
      subtitle: 'Sign in with your registered merchant mobile number.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sign in', style: text.headlineSmall),
          const SizedBox(height: AppSpacing.lg),
          PhoneField(
            controller: _phone,
            error: _error,
            enabled: !_sending,
            onSubmitted: (_) => _send(),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(label: 'Send code', busy: _sending, onPressed: _send),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Sample mode. No SMS is sent.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
          TextButton(
            onPressed: _pickSample,
            child: const Text('Use a sample account'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('New to MGO?'),
              TextButton(
                onPressed: () => context.push(Routes.register),
                child: const Text('Become a merchant'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
