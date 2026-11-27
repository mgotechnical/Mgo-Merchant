import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/headers.dart';
import '../providers/session_controller.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final error = ref.watch(sessionProvider.select((s) => s.error));
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: HeroPanel(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/images/mgo_logo.jpg',
                      width: 132,
                      height: 132,
                      semanticLabel: 'My Gold Online',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'Merchant Hub',
                    style: text.displaySmall?.copyWith(color: AppColors.onDark),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (error == null)
                    const CircularProgressIndicator(
                      color: AppColors.goldLight,
                      semanticsLabel: 'Starting',
                    )
                  else ...[
                    Text(
                      errorMessage(error),
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(color: AppColors.onDark),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton(
                      onPressed: ref.read(sessionProvider.notifier).restore,
                      child: const Text('Try again'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
