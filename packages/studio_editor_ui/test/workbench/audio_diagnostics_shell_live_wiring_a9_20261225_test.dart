import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_diagnostics_host_adapter.dart';
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_editor_ui/audio_i023_multi_run_soak_strip.dart';
import 'package:studio_editor_ui/audio_i023_soak_trend_strip.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

Map<String, Object?> _validPulseSnapshot({
  int presentedSample = 960,
  int underruns = 0,
}) {
  return <String, Object?>{
    'clockSource': i023ExpectedPulseClockSource,
    'pumpPolicy': i023ExpectedPulsePumpPolicy,
    'presentedSample': presentedSample,
    'underruns': underruns,
    'physicalPresentationVerified': false,
  };
}

List<I023PulseSoakRunInput> _buildBaselineRuns() {
  return List<I023PulseSoakRunInput>.generate(5, (i) {
    return I023PulseSoakRunInput(
      runId: 'baseline-run-${i + 1}',
      samples: <I023PulsePhaseSample>[
        I023PulsePhaseSample(
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
          underflowCount: i == 0 ? 1 : 0,
          presentedFrames: 960,
        ),
        const I023PulsePhaseSample(
          phase: I023PulseLifecyclePhase.steadyState,
          timestampMs: 100,
          underflowCount: 0,
          presentedFrames: 4800,
        ),
      ],
    );
  });
}

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _scrollToAudioDiagnosticsDock(
  WidgetTester tester,
  DesktopWorkbenchSession session,
) async {
  final compactInspector = find.byKey(const Key('workbench-compact-inspector-tab'));
  if (compactInspector.evaluate().isNotEmpty) {
    await tester.tap(compactInspector.first);
    await tester.pumpAndSettle();
  }
  if (session.professional.inspectorTab != '混音') {
    session.professional.selectInspector('混音');
    await tester.pumpAndSettle();
  }
  final verticalScroll = find.descendant(
    of: find.byType(ProfessionalInspector),
    matching: find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ),
  );
  if (verticalScroll.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      find.byKey(AudioDiagnosticsDock.toggleHeaderKey),
      250,
      scrollable: verticalScroll.first,
      maxScrolls: 40,
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  group('Slice A9: StudioDesktopShellApp live audio diagnostics passthrough', () {
    testWidgets(
      'T1: backward compatible static mode keeps default collapsed and renders static audioDiagnostics',
      (tester) async {
        await _setViewport(tester, const Size(1280, 800));
        final session = DesktopWorkbenchSession();
        session.professional.selectInspector('混音');
        final staticBundle =
            AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
          
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            session: session,
            audioDiagnostics: staticBundle,
          ),
        );
        await tester.pumpAndSettle();

        await _scrollToAudioDiagnosticsDock(tester, session);
        final toggle = find.byKey(AudioDiagnosticsDock.toggleHeaderKey);
        expect(toggle, findsOneWidget);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsNothing);

        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsNothing);
        expect(find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: 4-hop passthrough refreshes all 6 strips live via StudioDesktopShellApp and resets to honest empty state',
      (tester) async {
        await _setViewport(tester, const Size(1280, 800));
        final session = DesktopWorkbenchSession();
        session.professional.selectInspector('混音');
        final staleStaticBundle =
            AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
          
        );
        final liveController = AudioDiagnosticsLiveSessionController(
          v024DurationSeconds: 0.25,
          includeV024QualificationBundle: true,
          baselineSoakRuns: _buildBaselineRuns(),
        );
        addTearDown(liveController.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            session: session,
            audioDiagnostics: staleStaticBundle,
            audioDiagnosticsListenable: liveController.bundleListenable,
            onResetAudioLiveCapture: liveController.resetLiveCapture,
          ),
        );
        await tester.pumpAndSettle();

        // Confirm ShellPanelControllers received the exact listenable & callback.
        final shellState = tester.state<StudioDesktopShellAppState>(
          find.byType(StudioDesktopShellApp),
        );
        expect(
          shellState.controllers.audioDiagnosticsListenable,
          same(liveController.bundleListenable),
        );
        expect(shellState.controllers.onResetAudioLiveCapture, isNotNull);

        // Expand dock inside 混音 inspector: live listenable (null) must strictly
        // override stale static bundle and show honest empty state.
        await _scrollToAudioDiagnosticsDock(tester, session);
        final toggle = find.byKey(AudioDiagnosticsDock.toggleHeaderKey);
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(
          find.byKey(AudioDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsNothing);

        // Record real Pulse snapshots and complete 5 runs -> all 6 strips appear,
        // V-024 evaluated lazily once.
        for (var i = 0; i < 5; i++) {
          final ingest = liveController.recordPulseStatusJson(
            _validPulseSnapshot(presentedSample: 960 * (i + 1)),
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: i * 50,
          );
          expect(ingest.accepted, isTrue);
          final run = liveController.completeRun(runId: 'a9-run-${i + 1}');
          expect(run, isNotNull);
        }
        await tester.pumpAndSettle();

        expect(liveController.v024EvaluationCount, 1);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsOneWidget);
        expect(find.byType(AudioV024QualificationBundleStrip), findsOneWidget);
        expect(find.byType(AudioI023UnderrunPhaseStrip), findsOneWidget);
        expect(find.byType(AudioI023MultiRunSoakStrip), findsOneWidget);
        expect(find.byType(AudioI023SoakTrendStrip), findsOneWidget);
        expect(find.byType(AudioI023ClosureEvidenceGateStrip), findsOneWidget);

        // Tap reset button -> immediately returns to honest empty state.
        final resetBtn = find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey);
        expect(resetBtn, findsOneWidget);
        await tester.ensureVisible(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(liveController.bundleListenable.value, isNull);
        expect(
          find.byKey(AudioDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: isWebHost=true controller fails closed with WEB_HOST_PULSE_UNAVAILABLE and keeps honest empty state',
      (tester) async {
        await _setViewport(tester, const Size(1280, 800));
        final session = DesktopWorkbenchSession();
        session.professional.selectInspector('混音');
        final webController = AudioDiagnosticsLiveSessionController(
          isWebHost: true,
        );
        addTearDown(webController.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            session: session,
            audioDiagnosticsListenable: webController.bundleListenable,
            onResetAudioLiveCapture: webController.resetLiveCapture,
          ),
        );
        await tester.pumpAndSettle();

        await _scrollToAudioDiagnosticsDock(tester, session);
        final toggle = find.byKey(AudioDiagnosticsDock.toggleHeaderKey);
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        final rejected = webController.recordPulseStatusJson(
          _validPulseSnapshot(),
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
        );
        expect(rejected.accepted, isFalse);
        expect(rejected.rejectionCode, 'WEB_HOST_PULSE_UNAVAILABLE');
        await tester.pumpAndSettle();

        expect(webController.bundleListenable.value, isNull);
        expect(
          find.byKey(AudioDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(find.byType(AudioI023UnderrunPhaseStrip), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) keep zero overflow, zero dialogs, and >=48x48dp touch targets',
      (tester) async {
        final liveController = AudioDiagnosticsLiveSessionController(
          v024DurationSeconds: 0.25,
          includeV024QualificationBundle: true,
          baselineSoakRuns: _buildBaselineRuns(),
        );
        addTearDown(liveController.dispose);
        liveController.recordPulseStatusJson(
          _validPulseSnapshot(),
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
        );

        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          session.professional.selectInspector('混音');

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<Size>(size),
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: ProfessionalInspector(
                  controller: session.professional,
                  tab: '混音',
                  audioDiagnosticsListenable: liveController.bundleListenable,
                  onResetAudioLiveCapture: liveController.resetLiveCapture,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await _scrollToAudioDiagnosticsDock(tester, session);
        final toggle = find.byKey(AudioDiagnosticsDock.toggleHeaderKey);
          expect(toggle, findsOneWidget);
          final toggleSize = tester.getSize(toggle);
          expect(toggleSize.width, greaterThanOrEqualTo(48.0));
          expect(toggleSize.height, greaterThanOrEqualTo(48.0));

          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
          await tester.pumpAndSettle();

          final resetBtn = find.byKey(
            AudioDiagnosticsDock.resetLiveCaptureKey,
          );
          expect(resetBtn, findsOneWidget);
          final resetSize = tester.getSize(resetBtn);
          expect(resetSize.width, greaterThanOrEqualTo(48.0));
          expect(resetSize.height, greaterThanOrEqualTo(48.0));

          expect(find.byType(Dialog), findsNothing);
          expect(tester.takeException(), isNull);
        }

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      },
    );

    test(
      'T5: static Web-safe & redline guard on all 4 modified studio_editor_ui files',
      () {
        const files = <String>[
          'lib/studio_desktop_shell_app.dart',
          'lib/shell_panel_host.dart',
          'lib/desktop_workbench_shell.dart',
          'lib/professional_workbench_panels.dart',
        ];
        const forbiddenImports = <String>[
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          "import 'package:flutter/material.dart'",
          "import 'package:studio_sdk/studio_sdk.dart'",
        ];

        for (final path in files) {
          final src = File(path).readAsStringSync();
          for (final forbidden in forbiddenImports) {
            expect(
              src.contains(forbidden),
              isFalse,
              reason: '$path must not import $forbidden',
            );
          }
          expect(
            src.contains('syncLock'),
            isFalse,
            reason: '$path must not touch syncLock',
          );
        }
      },
    );
  });
}
