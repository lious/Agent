import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_demo/linux_audio_diagnostics_live_bridge.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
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
      runId: 'a10-baseline-${i + 1}',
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
  final compactInspector = find.byKey(
    const Key('workbench-compact-inspector-tab'),
  );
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
  group('Slice A10: apps/studio_demo live audio diagnostics wiring', () {
    test(
      'T1: desktop bridge captures 5 Pulse runs, derives live AudioDiagnosticsBundleData with all honesty locks, and resets to honest empty state',
      () {
        final bridge = LinuxAudioDiagnosticsLiveBridge(
          isWebHost: false,
          v024DurationSeconds: 0.25,
          includeV024QualificationBundle: true,
          baselineSoakRuns: _buildBaselineRuns(),
        );
        addTearDown(bridge.dispose);

        expect(bridge.isWebHost, isFalse);
        expect(bridge.isDisposed, isFalse);
        expect(bridge.currentBundle, isNull);
        expect(bridge.diagnosticsListenable.value, isNull);
        expect(bridge.v024EvaluationCount, 0);

        // Permanent honesty locks.
        expect(bridge.expectedClockSource, 'pulse-service-noninterpolated');
        expect(bridge.expectedPumpPolicy, 'pulse-event-poll-max2000us');
        expect(bridge.i023Closed, isFalse);
        expect(bridge.canCloseI023, isFalse);
        expect(bridge.physicalPresentationVerified, isFalse);
        expect(bridge.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(bridge.singleRunPassIsSufficient, isFalse);
        expect(bridge.provesPhysicalHardwareFix, isFalse);
        expect(bridge.defaultExportUsesLimiter, isFalse);
        expect(bridge.v024OfficialGateFlipped, isFalse);
        expect(bridge.verifiedOnLinuxCpuOnly, isTrue);
        expect(bridge.platformReviewAccepted, isFalse);

        for (var i = 0; i < 5; i++) {
          final ingest = bridge.recordPulseStatusJson(
            _validPulseSnapshot(presentedSample: 960 * (i + 1)),
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: i * 50,
          );
          expect(ingest.accepted, isTrue);
          final completed = bridge.completePulseSoakRun(
            runId: 'a10-live-run-${i + 1}',
          );
          expect(completed, isNotNull);
        }

        final bundle = bridge.currentBundle;
        expect(bundle, isNotNull);
        expect(bridge.v024EvaluationCount, 1);
        expect(bundle!.underrunSamples, isNotNull);
        expect(bundle.underrunSamples!.length, 5);
        expect(bundle.soakRuns, isNotNull);
        expect(bundle.soakRuns!.length, 5);
        expect(bundle.closureSoakReport, isNotNull);
        expect(bundle.closureTrendReport, isNotNull);
        expect(bundle.v024ParityReport, isNotNull);
        expect(bundle.v024QualificationRecords, isNotNull);
        expect(bundle.v024QualificationRecords!.length, 4);

        // Honesty locks inside derived reports.
        expect(bundle.closureSoakReport!.i023Closed, isFalse);
        expect(bundle.closureSoakReport!.physicalPresentationVerified, isFalse);
        expect(bundle.closureSoakReport!.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(bundle.closureSoakReport!.singleRunPassIsSufficient, isFalse);
        expect(bundle.v024ParityReport!.defaultExportUsesLimiter, isFalse);
        expect(bundle.v024ParityReport!.v024OfficialGateFlipped, isFalse);

        // Fallback static bundle remains backward-compatible and honest.
        final fallback = bridge.fallbackStaticBundle;
        expect(fallback.v024ParityReport, isNotNull);
        expect(fallback.underrunSamples, isNull);

        // Reset returns immediately to honest empty state.
        bridge.resetLiveCapture();
        expect(bridge.currentBundle, isNull);
        expect(bridge.diagnosticsListenable.value, isNull);
      },
    );

    testWidgets(
      'T2: StudioDesktopShellApp wired with LinuxAudioDiagnosticsLiveBridge refreshes all 6 strips inline and resets with >=48dp touch target',
      (tester) async {
        await _setViewport(tester, const Size(1280, 800));
        final session = DesktopWorkbenchSession();
        session.professional.selectInspector('混音');
        final bridge = LinuxAudioDiagnosticsLiveBridge(
          isWebHost: false,
          v024DurationSeconds: 0.25,
          includeV024QualificationBundle: true,
          baselineSoakRuns: _buildBaselineRuns(),
        );
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            session: session,
            audioDiagnostics: bridge.fallbackStaticBundle,
            audioDiagnosticsListenable: bridge.diagnosticsListenable,
            onResetAudioLiveCapture: bridge.resetLiveCapture,
          ),
        );
        await tester.pumpAndSettle();

        await _scrollToAudioDiagnosticsDock(tester, session);
        final toggle = find.byKey(AudioDiagnosticsDock.toggleHeaderKey);
        expect(toggle, findsOneWidget);
        // Default collapsed (Jianying alignment).
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsNothing);

        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(
          find.byKey(AudioDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );

        for (var i = 0; i < 5; i++) {
          final ingest = bridge.recordPulseStatusJson(
            _validPulseSnapshot(presentedSample: 960 * (i + 1)),
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: i * 50,
          );
          expect(ingest.accepted, isTrue);
          expect(
            bridge.completePulseSoakRun(runId: 'a10-shell-run-${i + 1}'),
            isNotNull,
          );
        }
        await tester.pumpAndSettle();

        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsOneWidget);
        expect(find.byType(AudioV024QualificationBundleStrip), findsOneWidget);
        expect(find.byType(AudioI023UnderrunPhaseStrip), findsOneWidget);
        expect(find.byType(AudioI023MultiRunSoakStrip), findsOneWidget);
        expect(find.byType(AudioI023SoakTrendStrip), findsOneWidget);
        expect(find.byType(AudioI023ClosureEvidenceGateStrip), findsOneWidget);

        final resetBtn = find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey);
        expect(resetBtn, findsOneWidget);
        final resetSize = tester.getSize(resetBtn);
        expect(resetSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(
          resetSize.height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
        );

        await tester.ensureVisible(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(bridge.currentBundle, isNull);
        expect(
          find.byKey(AudioDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'T3: Web host fail-closed, forged Pulse snapshot rejection, and idempotent dispose()',
      () {
        final webBridge = LinuxAudioDiagnosticsLiveBridge(isWebHost: true);
        addTearDown(webBridge.dispose);

        final webReject = webBridge.recordPulseStatusJson(
          _validPulseSnapshot(),
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
        );
        expect(webReject.accepted, isFalse);
        expect(webReject.rejectionCode, 'WEB_HOST_PULSE_UNAVAILABLE');
        expect(webBridge.completePulseSoakRun(runId: 'web-run'), isNull);
        expect(webBridge.currentBundle, isNull);

        final desktopBridge = LinuxAudioDiagnosticsLiveBridge(isWebHost: false);
        final forgedClock = desktopBridge.recordPulseStatusJson(
          <String, Object?>{
            'clockSource': 'interpolated-fake',
            'pumpPolicy': i023ExpectedPulsePumpPolicy,
            'presentedSample': 960,
            'underruns': 0,
            'physicalPresentationVerified': false,
          },
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 10,
        );
        expect(forgedClock.accepted, isFalse);
        expect(desktopBridge.currentBundle, isNull);

        final forgedPump = desktopBridge.recordPulseStatusJson(
          <String, Object?>{
            'clockSource': i023ExpectedPulseClockSource,
            'pumpPolicy': 'iterate-sleep',
            'presentedSample': 960,
            'underruns': 0,
            'physicalPresentationVerified': false,
          },
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 20,
        );
        expect(forgedPump.accepted, isFalse);
        expect(desktopBridge.currentBundle, isNull);

        // Idempotent dispose() + post-dispose fail-closed.
        desktopBridge.dispose();
        desktopBridge.dispose();
        expect(desktopBridge.isDisposed, isTrue);

        final afterDispose = desktopBridge.recordPulseStatusJson(
          _validPulseSnapshot(),
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 30,
        );
        expect(afterDispose.accepted, isFalse);
        expect(afterDispose.rejectionCode, 'CONTROLLER_DISPOSED');
        expect(
          desktopBridge.completePulseSoakRun(runId: 'after-dispose'),
          isNull,
        );
        expect(() => desktopBridge.resetLiveCapture(), returnsNormally);
      },
    );

    testWidgets(
      'T4: StudioDesktopShellApp with live bridge has zero overflow, zero dialogs, and >=48dp touch targets across 1280x800, 390x844, and 844x390',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          await _setViewport(tester, size);
          final session = DesktopWorkbenchSession();
          session.professional.selectInspector('混音');
          final bridge = LinuxAudioDiagnosticsLiveBridge(
            isWebHost: false,
            v024DurationSeconds: 0.25,
            includeV024QualificationBundle: true,
          );
          final ingest = bridge.recordPulseStatusJson(
            _validPulseSnapshot(),
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 0,
          );
          expect(ingest.accepted, isTrue);

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<Size>(size),
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: ProfessionalInspector(
                  controller: session.professional,
                  tab: '混音',
                  audioDiagnostics: bridge.fallbackStaticBundle,
                  audioDiagnosticsListenable: bridge.diagnosticsListenable,
                  onResetAudioLiveCapture: bridge.resetLiveCapture,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await _scrollToAudioDiagnosticsDock(tester, session);
          final toggle = find.byKey(AudioDiagnosticsDock.toggleHeaderKey);
          expect(toggle, findsOneWidget);
          final toggleSize = tester.getSize(toggle);
          expect(
            toggleSize.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );

          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
          await tester.pumpAndSettle();

          final resetBtn = find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey);
          expect(resetBtn, findsOneWidget);
          final resetSize = tester.getSize(resetBtn);
          expect(
            resetSize.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          expect(
            resetSize.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          expect(find.byType(Dialog), findsNothing);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          bridge.dispose();
        }
      },
    );

    test(
      'T5: static wiring guard on main.dart and Web-safe redline guard on linux_audio_diagnostics_live_bridge.dart',
      () {
        final mainSrc = File('lib/main.dart').readAsStringSync();
        expect(mainSrc, contains('LinuxAudioDiagnosticsLiveBridge'));
        expect(mainSrc, contains('audioDiagnosticsListenable:'));
        expect(mainSrc, contains('onResetAudioLiveCapture:'));

        final bridgeSrc = File(
          'lib/linux_audio_diagnostics_live_bridge.dart',
        ).readAsStringSync();
        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_editor_ui/studio_editor_ui.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'Timer.',
          'DateTime.now',
          'syncLock',
        ];
        for (final token in forbidden) {
          expect(
            bridgeSrc.contains(token),
            isFalse,
            reason:
                'linux_audio_diagnostics_live_bridge.dart must not contain $token',
          );
        }
      },
    );
  });
}
