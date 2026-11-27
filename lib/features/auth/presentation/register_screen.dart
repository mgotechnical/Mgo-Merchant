import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/tone.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/headers.dart';
import 'login_screen.dart';

/// An access request: MGO assigns the merchant role, so there is no sign-up.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _business = TextEditingController();
  final _owner = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  String? _error;
  var _sending = false;
  var _done = false;

  @override
  void dispose() {
    for (final c in [_business, _owner, _phone, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .registerInterest(
            businessName: _business.text,
            ownerName: _owner.text,
            phone: _phone.text,
            city: _city.text,
          );
      if (mounted) setState(() => _done = true);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final back = TextButton(
      onPressed: () => context.go(Routes.login),
      child: const Text('Back to sign in'),
    );
    return AuthScaffold(
      title: 'Join MGO',
      subtitle: 'Tell us about your business to request merchant access.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _done
            ? [
                const NoticeCard(
                  tone: Tone.success,
                  title: 'Details checked',
                  message:
                      'This is sample mode, so nothing was sent. Once connected, '
                      'MGO reviews the request and enables your number.',
                ),
                const SizedBox(height: AppSpacing.lg),
                back,
              ]
            : [
                _field(_business, 'Business name', Icons.storefront_outlined),
                _field(_owner, 'Owner name', Icons.person_outline_rounded),
                PhoneField(controller: _phone, enabled: !_sending),
                const SizedBox(height: AppSpacing.md),
                _field(_city, 'City', Icons.location_on_outlined),
                if (_error != null) ...[
                  NoticeCard(tone: Tone.danger, title: _error!),
                  const SizedBox(height: AppSpacing.md),
                ],
                PrimaryButton(
                  label: 'Request access',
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
