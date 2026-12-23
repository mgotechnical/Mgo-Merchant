import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/app/theme/app_theme.dart';
import 'package:mgo_merchant/core/models/money.dart';
import 'package:mgo_merchant/data/mock/mock_metal_rate_repository.dart';
import 'package:mgo_merchant/data/providers/repository_providers.dart';
import 'package:mgo_merchant/features/profile/presentation/metal_rates_screen.dart';

import 'support/harness.dart';

void main() {
  testWidgets('a merchant sets, switches off and clears their own rate', (
    tester,
  ) async {
    usePhone(tester);
    await loadAppFonts();
    final repository = MockMetalRateRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [metalRateRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const MetalRatesScreen(),
        ),
      ),
    );
    await settle(tester);

    // Every grade starts on MGO's rate.
    expect(find.text('My metal rates'), findsOneWidget);
    expect(find.text('MGO rate today: ₹7,400/g'), findsOneWidget);
    expect(find.text('MGO rate'), findsNWidgets(3));
    expect(find.text('Your rate'), findsNothing);

    // Entering a rate and saving switches it on.
    await tester.enterText(find.byType(TextField).first, '7500');
    await tester.tap(find.text('Save rate').first);
    await settle(tester);
    expect(find.text('Your rate'), findsOneWidget);
    expect(find.text('Customers see prices at your rate'), findsOneWidget);
    expect((await repository.list()).first.customRate, const Money.rupees(7500));
    expect((await repository.list()).first.effectiveRate, const Money.rupees(7500));

    // Switching off keeps the saved rate but prices at MGO's.
    await tester.tap(find.byType(Switch).first);
    await settle(tester);
    final off = (await repository.list()).first;
    expect(off.useCustom, isFalse);
    expect(off.customRate, const Money.rupees(7500));
    expect(off.effectiveRate, const Money.rupees(7400));

    // Clearing forgets it.
    await tester.tap(find.text('Use MGO rate'));
    await settle(tester);
    expect((await repository.list()).first.customRate, isNull);
    expect(find.text('Use MGO rate'), findsNothing);
  });

  testWidgets('an empty or zero rate is not saved', (tester) async {
    usePhone(tester);
    await loadAppFonts();
    final repository = MockMetalRateRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [metalRateRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const MetalRatesScreen(),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Save rate').first);
    await settle(tester);
    expect(find.text('Enter your rate per g'), findsOneWidget);
    expect((await repository.list()).first.customRate, isNull);
  });
}
