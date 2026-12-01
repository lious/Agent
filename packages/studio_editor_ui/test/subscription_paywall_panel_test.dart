import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_billing/studio_billing.dart';
import 'package:studio_editor_ui/subscription_paywall.dart';

Widget _host(EditorSubscriptionController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: SubscriptionPaywallPanel(controller: controller),
    ),
  ),
);

void main() {
  testWidgets('paywall shows simulated badge, free plan, and local editing', (
    tester,
  ) async {
    final controller = EditorSubscriptionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('subscription-paywall-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('subscription-simulated-badge')), findsOneWidget);
    expect(
      find.text('simulated / not connected to live store'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('subscription-tier')), findsOneWidget);
    expect(find.textContaining('Current plan: Free'), findsOneWidget);
    expect(find.textContaining('Entitlement: free'), findsOneWidget);
    expect(find.textContaining('Local editing available: true'), findsOneWidget);
    expect(controller.liveStoreConnected, isFalse);
    expect(controller.simulated, isTrue);
  });

  testWidgets('purchase, quota, restore, and cancel renewal are inspectable', (
    tester,
  ) async {
    final controller = EditorSubscriptionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('subscription-paywall-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('subscription-purchase-sku-pro-monthly')),
    );
    await tester.tap(
      find.byKey(const Key('subscription-purchase-sku-pro-monthly')),
    );
    await tester.pumpAndSettle();
    expect(controller.snapshot.state, SubscriptionEntitlementState.active);
    expect(find.textContaining('Current plan: Pro Monthly'), findsOneWidget);
    expect(find.textContaining('Cloud credits: 100 / 100'), findsOneWidget);
    controller.debit(
      idempotencyKey: 'ui-debit',
      featureId: 'cloudCredits',
      units: 25,
    );
    await tester.pump();
    expect(find.textContaining('Cloud credits: 75 / 100'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('subscription-restore')));
    await tester.tap(find.byKey(const Key('subscription-restore')));
    await tester.pumpAndSettle();
    expect(controller.snapshot.state, SubscriptionEntitlementState.active);

    await tester.tap(find.byKey(const Key('subscription-manage')));
    await tester.pumpAndSettle();
    expect(controller.snapshot.renewalCancelled, isTrue);
    expect(controller.snapshot.state, SubscriptionEntitlementState.active);
    expect(controller.localEditingAvailable, isTrue);
  });

  testWidgets('revocation display keeps local features available', (
    tester,
  ) async {
    final controller = EditorSubscriptionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('subscription-paywall-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('subscription-purchase-sku-pro-annual')),
    );
    await tester.tap(
      find.byKey(const Key('subscription-purchase-sku-pro-annual')),
    );
    await tester.pumpAndSettle();
    await controller.service.refundCurrent();
    controller.refresh();
    await tester.pump();
    expect(find.byKey(const Key('subscription-revocation')), findsOneWidget);
    expect(controller.localEditingAvailable, isTrue);
    expect(controller.snapshot.state, SubscriptionEntitlementState.refunded);
  });
}
