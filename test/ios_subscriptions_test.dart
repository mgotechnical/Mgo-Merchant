import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgo_merchant/data/http/notification_mapper.dart';

import 'support/harness.dart';

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('the iPhone app offers nothing to pay for', (tester) async {
    usePhone(tester, size: const Size(402, 2600));
    final app = await pumpApp(tester);
    await app.signIn();
    expect(find.text('My plan'), findsNothing);
    expect(find.text('Promote your shop'), findsNothing);

    await app.open('/profile');
    expect(find.text('Subscription'), findsNothing);
    expect(find.text('Promotions'), findsNothing);

    await app.open('/profile/settings');
    expect(find.text('Plan and renewal'), findsNothing);

    await app.open('/delete-account');
    expect(find.text('Cancel your subscription first'), findsNothing);
    expect(tester.takeException(), isNull);

    expect(notificationTarget({'type': 'SUBSCRIPTION_EXPIRED'}).$2, isNull);
    expect(notificationTarget({'type': 'BANNER_STATUS'}).$2, isNull);
    // Let any messages finish.
    await tester.pump(const Duration(seconds: 6));
  }, variant: ios);
}
