import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/release_compliance_panel.dart';
import 'package:studio_release_compliance/studio_release_compliance.dart';

Widget _host(EditorComplianceController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: ReleaseCompliancePanel(controller: controller),
    ),
  ),
);

void main() {
  testWidgets('panel shows the code-layer preflight badge', (tester) async {
    final controller = EditorComplianceController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('release-compliance-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compliance-preflight-badge')), findsOneWidget);
    expect(
      find.text('code-layer preflight / not submitted to live stores'),
      findsOneWidget,
    );
    expect(controller.v022Claimed, isFalse);
    expect(controller.liveVendorConnected, isFalse);
    expect(controller.networkRequestCount, 0);
  });

  testWidgets('region selector updates the policy readout', (tester) async {
    final controller = EditorComplianceController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('release-compliance-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('compliance-region-cn')));
    await tester.tap(find.byKey(const Key('compliance-region-cn')));
    await tester.pump();
    expect(controller.region, ComplianceRegion.cn);
    expect(find.textContaining('storeRestricted=true'), findsOneWidget);
    expect(find.textContaining('cloudAi=false'), findsOneWidget);
  });

  testWidgets('preflight, redaction preview, and store-pass refusal', (
    tester,
  ) async {
    final controller = EditorComplianceController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('release-compliance-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('compliance-run-preflight')));
    await tester.tap(find.byKey(const Key('compliance-run-preflight')));
    await tester.pump();
    expect(find.byKey(const Key('compliance-preflight-result')), findsOneWidget);
    expect(find.textContaining('Manifest consistent'), findsOneWidget);
    expect(find.textContaining('commercialRisk=true'), findsOneWidget);
    expect(find.textContaining('storeReviewPassed=false'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('compliance-mark-store-pass')));
    await tester.tap(find.byKey(const Key('compliance-mark-store-pass')));
    await tester.pump();
    expect(find.byKey(const Key('compliance-last-error')), findsOneWidget);
    expect(find.textContaining(commercialRiskBlocksStorePass), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('compliance-preview-redaction')));
    await tester.tap(find.byKey(const Key('compliance-preview-redaction')));
    await tester.pump();
    expect(find.byKey(const Key('compliance-redaction-preview')), findsOneWidget);
    expect(find.textContaining('Bearer [REDACTED]'), findsOneWidget);
    expect(find.textContaining('sk-live-123'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('compliance-crash-opt-in')));
    await tester.tap(find.byKey(const Key('compliance-crash-opt-in')));
    await tester.pump();
    expect(controller.crashTelemetryOptIn, isTrue);
  });
}
