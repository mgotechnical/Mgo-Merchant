import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../data/http/browser_sign_in.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/headers.dart';
import '../../legal/presentation/legal_links.dart';
import '../providers/session_controller.dart';

/// Sign-in for Windows: the merchant verifies their number on the MGO website,
/// and this screen, which waits, continues by itself.
class BrowserSignInScreen extends ConsumerStatefulWidget {
  const BrowserSignInScreen({super.key});

  @override
  ConsumerState<BrowserSignInScreen> createState() =>
      _BrowserSignInScreenState();
}

class _BrowserSignInScreenState extends ConsumerState<BrowserSignInScreen> {
  BrowserSignInAttempt? _attempt;
  Timer? _timer;
  String? _error;
  String? _termsError;
  var _accepted = false;
  var _starting = false;
  var _checking = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting) return;
    if (!_accepted) {
      setState(
        () => _termsError =
            'Accept the terms and conditions to sign in.',
      );
      return;
    }
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final attempt = await ref.read(browserSignInProvider)!.start();
      if (!mounted) return;
      setState(() => _attempt = attempt);
      _timer?.cancel();
      _timer = Timer.periodic(attempt.pollEvery, (_) => _poll());
      await _openBrowser(attempt);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _openBrowser(BrowserSignInAttempt attempt) async {
    final opened = await launchUrl(
      attempt.loginUrl,
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      setState(
        () => _error =
            'The browser could not be opened. Copy the address shown below.',
      );
    }
  }

  Future<void> _poll() async {
    final attempt = _attempt;
    if (attempt == null || _checking) return;
    if (!DateTime.now().isBefore(attempt.expiresAt)) {
      _cancel(message: 'This sign-in has expired. Start again.');
      return;
    }
    _checking = true;
    try {
      final session = await ref.read(browserSignInProvider)!.check(attempt);
      if (session != null && mounted) {
        _timer?.cancel();
        ref.read(sessionProvider.notifier).completeBrowserSignIn(session);
      }
    } on AppException catch (error) {
      // A dropped connection is retried on the next tick; anything else ends it.
      if (!error.isOffline) _cancel(message: error.message);
    } finally {
      _checking = false;
    }
  }

  void _cancel({String? message}) {
    _timer?.cancel();
    if (!mounted) return;
    setState(() {
      _attempt = null;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final attempt = _attempt;
    return AuthScaffold(
      title: 'Hello!',
      subtitle: 'Sign in with your registered merchant mobile number.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sign in', style: text.headlineSmall),
          const SizedBox(height: AppSpacing.sm),
          if (attempt == null) ..._idle(text) else ..._waiting(text, attempt),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _error!,
              style: text.bodyMedium?.copyWith(color: AppColors.danger),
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

  List<Widget> _idle(TextTheme text) => [
    const Text(
      'We will open the MGO website in your browser. Verify your mobile '
      'number there and this app signs in by itself.',
    ),
    const SizedBox(height: AppSpacing.lg),
    Material(
      type: MaterialType.transparency,
      child: CheckboxListTile(
        key: const ValueKey('login-accept'),
        value: _accepted,
        onChanged: _starting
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
    PrimaryButton(
      label: 'Sign in with browser',
      busy: _starting,
      onPressed: _start,
    ),
    const SizedBox(height: AppSpacing.md),
    const Text(
      'New to MGO? Register your business in the MGO Merchant app on your '
      'phone, then sign in here once MGO approves it.',
      textAlign: TextAlign.center,
    ),
  ];

  List<Widget> _waiting(TextTheme text, BrowserSignInAttempt attempt) => [
    const Text('Finish signing in in your browser. Check that it shows this code:'),
    const SizedBox(height: AppSpacing.md),
    SelectableText(
      attempt.userCode,
      textAlign: TextAlign.center,
      style: text.headlineMedium?.copyWith(letterSpacing: 4),
    ),
    const SizedBox(height: AppSpacing.lg),
    const Center(child: CircularProgressIndicator()),
    const SizedBox(height: AppSpacing.sm),
    const Text('Waiting for you to sign in…', textAlign: TextAlign.center),
    const SizedBox(height: AppSpacing.lg),
    SecondaryButton(
      label: 'Open browser again',
      icon: Icons.open_in_browser_rounded,
      onPressed: () => _openBrowser(attempt),
    ),
    const SizedBox(height: AppSpacing.sm),
    SelectableText(
      attempt.loginUrl.toString(),
      textAlign: TextAlign.center,
      style: text.bodySmall,
    ),
    TextButton(onPressed: _cancel, child: const Text('Cancel')),
  ];
}
