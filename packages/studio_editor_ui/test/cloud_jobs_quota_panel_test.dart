import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_billing/studio_billing.dart';
import 'package:studio_cloud_ports/studio_cloud_ports.dart';
import 'package:studio_editor_ui/cloud_jobs_quota_panel.dart';

Widget _host(EditorCloudGatewayController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: CloudJobsQuotaPanel(controller: controller),
    ),
  ),
);

void main() {
  testWidgets('panel shows simulated badge and closed circuit breaker', (
    tester,
  ) async {
    final controller = EditorCloudGatewayController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('cloud-jobs-quota-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cloud-simulated-badge')), findsOneWidget);
    expect(
      find.text('simulated / live cloud provider disabled'),
      findsOneWidget,
    );
    expect(find.textContaining('Circuit breaker closed'), findsOneWidget);
    expect(controller.liveProviderConnected, isFalse);
    expect(controller.liveNetworkCalls, 0);
    expect(controller.paidApiSpendUsd, 0);
  });

  testWidgets('submit without confirmation refuses silent local-pack promotion', (
    tester,
  ) async {
    final billing = SubscriptionService.demo();
    await billing.purchase('sku-cloud-credits');
    final controller = EditorCloudGatewayController(billing: billing);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('cloud-jobs-quota-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('cloud-quote-image')));
    await tester.tap(find.byKey(const Key('cloud-quote-image')));
    await tester.pump();
    expect(find.byKey(const Key('cloud-quote-preview')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud-submit-job')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cloud-last-error')), findsOneWidget);
    expect(
      find.textContaining(localPackMissingNoCloudPromotion),
      findsOneWidget,
    );
    expect(controller.jobs, isEmpty);
  });

  testWidgets('confirm, submit, and dispatch update outbox status', (
    tester,
  ) async {
    final billing = SubscriptionService.demo();
    await billing.purchase('sku-cloud-credits');
    final controller = EditorCloudGatewayController(billing: billing);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('cloud-jobs-quota-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('cloud-quote-image')));
    await tester.tap(find.byKey(const Key('cloud-quote-image')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cloud-confirm-quote')));
    await tester.pump();
    expect(find.byKey(const Key('cloud-confirmation')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud-submit-job')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cloud-outbox-status')), findsOneWidget);
    expect(find.textContaining('Outbox: queued'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud-dispatch-job')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Outbox: completed'), findsOneWidget);
    expect(controller.lastJob!.state, CloudJobState.completed);
    expect(controller.liveNetworkCalls, 0);
  });
}
