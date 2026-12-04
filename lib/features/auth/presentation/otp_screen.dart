import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/phone.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/otp.dart';
import '../../../shared/widgets/sheets.dart';
import '../providers/session_controller.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.phone});

  final String phone;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _length = 6;

  var _code = '';
  String? _error;
  var _verifying = false;
  var _wait = otpResendAfter.inSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _wait = otpResendAfter.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _digit(String digit) {
    if (_verifying || _code.length >= _length) return;
    setState(() {
      _code += digit;
      _error = null;
    });
  }

  void _backspace() {
    if (_verifying || _code.isEmpty) return;
    setState(() {
      _code = _code.substring(0, _code.length - 1);
      _error = null;
    });
  }

  Future<void> _verify() async {
    if (_verifying || _code.length != _length) return;
    setState(() => _verifying = true);
    try {
      await ref.read(sessionProvider.notifier).verifyOtp(widget.phone, _code);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(error);
        _code = '';
        _verifying = false;
      });
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(sessionProvider.notifier).requestOtp(widget.phone);
      if (!mounted) return;
      setState(() {
        _code = '';
        _error = null;
        _startTimer();
      });
      showMessage(
        context,
        ref.read(sampleSignInProvider) == null
            ? ref.read(authRepositoryProvider).codeNotice
            : 'New sample code ready.',
      );
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _backspace();
    } else if (event.logicalKey == LogicalKeyboardKey.enter) {
      _verify();
    } else if (RegExp(r'^\d$').hasMatch(event.character ?? '')) {
      _digit(event.character!);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(color: AppColors.inkMuted);
    return Scaffold(
      backgroundColor: AppColors.card,
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [CircleBackButton(), Spacer(), SampleDataBadge()],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  child: Column(
                    children: [
                      Semantics(
                        header: true,
                        child: Text('Verify code', style: text.headlineSmall),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text('Enter the code for', style: muted),
                      Text(
                        Formatters.phone(widget.phone),
                        style: text.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      OtpBoxes(code: _code, hasError: _error != null),
                      const SizedBox(height: AppSpacing.md),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error ??
                              ref.watch(authRepositoryProvider).codeNotice,
                          textAlign: TextAlign.center,
                          style: _error == null
                              ? muted
                              : muted?.copyWith(color: AppColors.danger),
                        ),
                      ),
                      if (_wait > 0)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Text('Resend code in ${_wait}s', style: muted),
                        )
                      else
                        TextButton(
                          onPressed: _resend,
                          child: const Text('Resend code'),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      NumericKeypad(onDigit: _digit, onBackspace: _backspace),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.sm,
                  AppSpacing.page,
                  AppSpacing.md,
                ),
                child: PrimaryButton(
                  label: 'Verify',
                  busy: _verifying,
                  onPressed: _code.length == _length ? _verify : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
