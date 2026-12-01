import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';

Widget _host(EditorHwCodecController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: HwCodecDiagnosticsPanel(controller: controller),
    ),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  EditorHwCodecController controller,
) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(controller));
  await tester.pumpAndSettle();
}

Future<void> _expand(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('hw-codec-diagnostics-panel')));
  await tester.tap(find.byKey(const Key('hw-codec-diagnostics-panel')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('panel shows the planned hardware codec honesty badge', (
    tester,
  ) async {
    final controller = EditorHwCodecController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await _expand(tester);
    expect(find.byKey(const Key('hw-codec-honesty-badge')), findsOneWidget);
    expect(
      find.text('code-layer HW codec ports / I-016..I-019 remain planned'),
      findsOneWidget,
    );
    expect(controller.i016Claimed, isFalse);
    expect(controller.i017Claimed, isFalse);
    expect(controller.i018Claimed, isFalse);
    expect(controller.i019Claimed, isFalse);
    expect(controller.commercialCompliancePassed, isFalse);
    expect(controller.lastProbe?.commercialCompliancePassed, isFalse);
  });

  testWidgets(
    'default LGPL commercial gate surfaces HW_CODEC_GPL_FORBIDDEN',
    (tester) async {
      final controller = EditorHwCodecController();
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _expand(tester);
      expect(controller.requireLgplOnly, isTrue);
      expect(controller.lastErrorCode, hwCodecGplForbidden);
      expect(find.byKey(const Key('hw-codec-policy-error')), findsOneWidget);
      expect(find.text('HW_CODEC_GPL_FORBIDDEN'), findsOneWidget);
      expect(controller.commercialCompliancePassed, isFalse);
    },
  );

  testWidgets(
    'dev-only toggle shows a warning and never marks commercial compliance passed',
    (tester) async {
      final controller = EditorHwCodecController();
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _expand(tester);
      await tester.ensureVisible(find.byKey(const Key('hw-codec-lgpl-gate')));
      await tester.tap(find.byKey(const Key('hw-codec-lgpl-gate')));
      await tester.pumpAndSettle();
      expect(controller.requireLgplOnly, isFalse);
      expect(controller.devOnlyMode, isTrue);
      expect(find.byKey(const Key('hw-codec-dev-only-banner')), findsOneWidget);
      expect(find.text('dev-only / non-commercial'), findsOneWidget);
      expect(controller.commercialCompliancePassed, isFalse);
      expect(controller.lastProbe?.commercialCompliancePassed, isFalse);
      expect(controller.lastProbe?.gplEnabled, isTrue);
      expect(find.text('HW_CODEC_GPL_FORBIDDEN'), findsNothing);
    },
  );

  testWidgets(
    'inspecting the Linux bridge reports an explicit CPU fallback and zero ledger leaks',
    (tester) async {
      final controller = EditorHwCodecController();
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _expand(tester);
      await tester.ensureVisible(find.byKey(const Key('hw-codec-lgpl-gate')));
      await tester.tap(find.byKey(const Key('hw-codec-lgpl-gate')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-platform-linux')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-platform-linux')));
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-inspect-bridge')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-inspect-bridge')));
      await tester.pump();
      expect(controller.lastDiagnostic, isNotNull);
      expect(controller.lastDiagnostic!.platform, HwPortPlatform.linux);
      expect(
        controller.lastDiagnostic!.executionPath,
        HwExecutionPath.cpuFallback,
      );
      expect(controller.lastDiagnostic!.liveHandlesAfterClose, 0);
      expect(find.byKey(const Key('hw-codec-bridge-diagnostic')), findsOneWidget);
      expect(find.textContaining('ledger leaks 0'), findsOneWidget);
    },
  );

  testWidgets(
    'Apple / Android / Windows rows stay contract-only on this host',
    (tester) async {
      final controller = EditorHwCodecController();
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _expand(tester);
      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-platform-apple')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-platform-apple')));
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-inspect-bridge')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-inspect-bridge')));
      await tester.pump();
      expect(controller.lastDiagnostic!.platform, HwPortPlatform.apple);
      expect(
        controller.lastDiagnostic!.executionPath,
        HwExecutionPath.cpuFallback,
      );
      expect(
        controller.lastDiagnostic!.fallbackReason,
        contains('not this platform'),
      );
      expect(controller.lastDiagnostic!.liveHandlesAfterClose, 0);
      expect(controller.i016Claimed, isFalse);
    },
  );

  test(
    'the Web probe delegate reports hardware inspection as unavailable',
    () async {
      final controller = EditorHwCodecController(
        probe: const WebHwCodecProbeDelegate(),
      );
      addTearDown(controller.dispose);
      await controller.refreshProbe();
      expect(controller.lastProbe!.hostProbeAvailable, isFalse);
      expect(controller.lastProbe!.liveHostProbe, isFalse);
      expect(controller.lastProbe!.hostLabel, contains('Web'));
      expect(controller.lastProbe!.inventory, isNull);
      expect(controller.commercialCompliancePassed, isFalse);
      controller.applyPolicySelection();
      expect(controller.lastErrorCode, hwCodecNotAvailable);
    },
  );
}
