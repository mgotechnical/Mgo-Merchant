import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/features/dashboard/providers/dashboard_providers.dart';

import 'support/harness.dart';

void main() {
  testWidgets('refreshing home leaves the header figures still', (
    tester,
  ) async {
    usePhone(tester, size: const Size(402, 1200));
    final app = await pumpApp(tester);
    await app.signIn();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('12,431'), findsWidgets);
    final cardTop = tester.getTopLeft(find.text('Listing views')).dy;

    app.container.invalidate(dashboardOverviewProvider);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.text('12,431'), findsWidgets);
    expect(tester.getTopLeft(find.text('Listing views')).dy, cardTop);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
