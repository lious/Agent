import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_editor_ui/hdr_color_capability_panel.dart';

Widget _host(EditorHdrColorController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: HdrColorCapabilityPanel(controller: controller),
    ),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  EditorHdrColorController controller,
) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(controller));
}

void main() {
  testWidgets('panel shows the planned numerical HDR honesty badge', (
    tester,
  ) async {
    final controller = EditorHdrColorController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('hdr-color-capability-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('i059-honesty-badge')), findsOneWidget);
    expect(
      find.text('code-layer numerical HDR / I-059 remains planned'),
      findsOneWidget,
    );
    expect(controller.i059Claimed, isFalse);
    expect(controller.v006Claimed, isFalse);
    expect(controller.appearanceQualified, isFalse);
  });

  testWidgets('unverified host is labeled SDR-only', (tester) async {
    final controller = EditorHdrColorController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('hdr-color-capability-panel')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rec.2020 PQ (ST 2084)'), findsOneWidget);
    expect(find.textContaining('SDR-only (unverified)'), findsOneWidget);
    expect(controller.hdrDisplayVerifiedOnHost, isFalse);
  });

  testWidgets('tone-map without confirmation reports the required code', (
    tester,
  ) async {
    final controller = EditorHdrColorController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('hdr-color-capability-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('hdr-preview-sdr')));
    await tester.tap(find.byKey(const Key('hdr-preview-sdr')));
    await tester.pump();
    expect(find.byKey(const Key('hdr-tonemap-error')), findsOneWidget);
    expect(find.text(hdrTonemapConfirmationRequired), findsOneWidget);
    expect(controller.lastReceipt, isNull);
  });

  testWidgets('confirmed preview shows a numerical EETF readout', (
    tester,
  ) async {
    final controller = EditorHdrColorController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('hdr-color-capability-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('hdr-tonemap-confirm')));
    await tester.tap(find.byKey(const Key('hdr-tonemap-confirm')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('hdr-preview-sdr')));
    await tester.tap(find.byKey(const Key('hdr-preview-sdr')));
    await tester.pump();
    expect(find.byKey(const Key('hdr-eetf-readout')), findsOneWidget);
    expect(find.textContaining('bt2390Eetf @ 100 nits'), findsOneWidget);
    expect(controller.lastReceipt, isNotNull);
    expect(controller.lastReceipt!.curve.last.outputNits, closeTo(100, 1e-9));
  });
}
