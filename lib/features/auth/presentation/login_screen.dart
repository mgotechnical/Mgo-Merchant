import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/phone.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/headers.dart';
import '../../legal/presentation/legal_links.dart';
import '../../../data/providers/repository_providers.dart';
import '../providers/session_controller.dart';
import 'browser_sign_in_screen.dart';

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
  String? _termsError;
  var _accepted = false;
  var _sending = false;

  /// A new business verifies its number first, then fills in the form.
  var _registering = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  bool _requireTerms() {
    if (_accepted) return true;
    setState(
      () => _termsError =
          'Accept the terms and conditions to sign in or create an account.',
    );
    return false;
  }

  Future<void> _send() async {
    if (_sending || !_requireTerms()) return;
    final phone = _phone.text;
    if (!isValidIndianMobile(phone)) {
      setState(() => _error = 'Enter a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    ref.read(registerIntentProvider.notifier).set(_registering);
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

  void _startRegister() {
    if (!_requireTerms()) return;
    setState(() {
      _registering = true;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Windows has no phone sign-in: verify the number on the website instead.
    if (ref.watch(browserSignInProvider) != null) {
      return const BrowserSignInScreen();
    }
    final text = Theme.of(context).textTheme;
    return PopScope(
      // Back leaves registration for sign-in rather than closing the app.
      canPop: !_registering,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _registering = false);
      },
      child: _screen(text),
    );
  }

  Widget _screen(TextTheme text) {
    return AuthScaffold(
      title: 'Hello!',
      subtitle: _registering
          ? 'Register your business with MGO.'
          : 'Sign in with your registered merchant mobile number.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _registering ? 'Register your business' : 'Sign in',
            style: text.headlineSmall,
          ),
          if (_registering) ...[
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'First verify your mobile number. Use one that has no customer '
              'account.',
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          PhoneField(
            controller: _phone,
            error: _error,
            enabled: !_sending,
            onSubmitted: (_) => _send(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              key: const ValueKey('login-accept'),
              value: _accepted,
              onChanged: _sending
                  ? null
                  : (value) => setState(() {
                      _accepted = value ?? false;
                      _termsError = null;
                    }),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              isError: _termsError != null,
              title: Text(
                'I accept the terms and conditions and the privacy policy.',
                style: text.bodyMedium,
              ),
              subtitle: _termsError == null
                  ? null
                  : Text(
                      _termsError!,
                      style: text.bodySmall?.copyWith(color: AppColors.danger),
                    ),
            ),
          ),
          const LegalLinks(),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(label: 'Send code', busy: _sending, onPressed: _send),
          const SizedBox(height: AppSpacing.md),
          if (_registering)
            TextButton(
              onPressed: _sending
                  ? null
                  : () => setState(() => _registering = false),
              child: const Text('Already registered? Sign in'),
            )
          else ...[
            const SizedBox(height: AppSpacing.sm),
            const Text('New to MGO?', textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: 'Register your business',
              icon: Icons.add_business_outlined,
              onPressed: _sending ? null : _startRegister,
            ),
          ],
          TextButton(
            onPressed: () => context.push(Routes.support),
            child: const Text('Help and support'),
          ),
        ],
      ),
    );
  }
}
