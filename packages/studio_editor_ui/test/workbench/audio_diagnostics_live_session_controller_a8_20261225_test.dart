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

void main() {
  group('Slice A8: AudioDiagnosticsLiveSessionController', () {
    test(
      'T1: live capture records samples, completes 5 soak runs, caches V-024 once, and preserves all honesty locks',
      () {
        final controller = AudioDiagnosticsLiveSessionController(
          v024DurationSeconds: 0.25,
          includeV024QualificationBundle: true,
        );
        addTearDown(controller.dispose);

        expect(controller.currentBundle, isNull);
        expect(controller.v024EvaluationCount, 0);
        expect(controller.i023Closed, isFalse);
        expect(controller.canCloseI023, isFalse);
        expect(controller.singleRunPassIsSufficient, isFalse);
        expect(controller.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(controller.provesPhysicalHardwareFix, isFalse);
        expect(controller.defaultExportUsesLimiter, isFalse);
        expect(controller.v024OfficialGateFlipped, isFalse);

        var notifications = 0;
        controller.bundleListenable.addListener(() {
          notifications += 1;
        });

        for (var runIndex = 1; runIndex <= 5; runIndex++) {
          final r1 = controller.recordPulseStatusJson(
            _validPulseSnapshot(presentedSample: 960, underruns: 0),
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 10,
          );
          expect(r1.accepted, isTrue);

          final r2 = controller.recordPulseStatusJson(
            _validPulseSnapshot(presentedSample: 4800, underruns: 0),
            phase: I023PulseLifecyclePhase.steadyState,
            timestampMs: 120,
          );
          expect(r2.accepted, isTrue);

          final completed = controller.completeRun(runId: 'live-run-$runIndex');
          expect(completed, isNotNull);
          expect(completed!.runId, 'live-run-$runIndex');
        }

        // V-024 DSP parity + 4-slice bundle evaluated lazily exactly ONCE.
        expect(controller.v024EvaluationCount, 1);
        expect(notifications, 15);

        final bundle = controller.currentBundle;
        expect(bundle, isNotNull);
        expect(bundle!.underrunSamples, hasLength(10));
        expect(bundle.soakRuns, hasLength(5));
        expect(bundle.closureSoakReport, isNotNull);
        expect(bundle.closureSoakReport!.totalRuns, 5);
        expect(bundle.closureSoakReport!.i023Closed, isFalse);
        expect(bundle.closureSoakReport!.singleRunPassIsSufficient, isFalse);
        expect(bundle.v024ParityReport, isNotNull);
        expect(bundle.v024ParityReport!.defaultExportUsesLimiter, isFalse);
        expect(bundle.v024ParityReport!.v024OfficialGateFlipped, isFalse);
        expect(bundle.v024QualificationRecords, hasLength(4));
      },
    );

    test(
      'T2: derives trendBaseline, trendCandidate, and closureTrendReport when baselineSoakRuns are supplied',
      () {
        final controller = AudioDiagnosticsLiveSessionController(
          baselineSoakRuns: _buildBaselineRuns(),
        );
        addTearDown(controller.dispose);

        for (var i = 1; i <= 5; i++) {
          controller.recordPulseStatusJson(
            _validPulseSnapshot(presentedSample: 960, underruns: 0),
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 0,
          );
          controller.recordPulseStatusJson(
            _validPulseSnapshot(presentedSample: 4800, underruns: 0),
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 80,
          );
          controller.completeRun(runId: 'candidate-run-$i');
        }

        final bundle = controller.currentBundle!;
        expect(bundle.trendBaseline, isNotNull);
        expect(bundle.trendCandidate, isNotNull);
        expect(bundle.closureTrendReport, isNotNull);
        expect(bundle.closureTrendReport!.i023Closed, isFalse);
        expect(bundle.closureTrendReport!.provesPhysicalHardwareFix, isFalse);
        expect(controller.v024EvaluationCount, 1);
      },
    );

    test(
      'T3: fail-closed rejects forged/invalid Pulse snapshots without dirty notifications and guards Web host',
      () {
        final desktop = AudioDiagnosticsLiveSessionController();
        addTearDown(desktop.dispose);

        var desktopNotifications = 0;
        desktop.bundleListenable.addListener(() {
          desktopNotifications += 1;
        });

        final badClock = desktop.recordPulseStatusJson(
          <String, Object?>{
            ..._validPulseSnapshot(),
            'clockSource': 'interpolated-fake',
          },
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
        );
        expect(badClock.accepted, isFalse);
        expect(badClock.rejectionCode, 'INVALID_CLOCK_SOURCE');

        final badPump = desktop.recordPulseStatusJson(
          <String, Object?>{
            ..._validPulseSnapshot(),
            'pumpPolicy': 'nonblocking-iterate-sleep',
          },
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 10,
        );
        expect(badPump.accepted, isFalse);
        expect(badPump.rejectionCode, 'INVALID_PUMP_POLICY');

        final forgedPhysical = desktop.recordPulseStatusJson(
          <String, Object?>{
            ..._validPulseSnapshot(),
            'physicalPresentationVerified': true,
          },
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 20,
        );
        expect(forgedPhysical.accepted, isFalse);
        expect(forgedPhysical.rejectionCode, 'PHYSICAL_PRESENTATION_UNVERIFIED');

        expect(desktopNotifications, 0);
        expect(desktop.currentBundle, isNull);
        expect(desktop.v024EvaluationCount, 0);
        expect(desktop.collector.rejectedSnapshotCount, 3);

        final web = AudioDiagnosticsLiveSessionController(isWebHost: true);
        addTearDown(web.dispose);

        var webNotifications = 0;
        web.bundleListenable.addListener(() {
          webNotifications += 1;
        });

        final webReject = web.recordPulseStatusJson(
          _validPulseSnapshot(),
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
        );
        expect(webReject.accepted, isFalse);
        expect(webReject.rejectionCode, 'WEB_HOST_PULSE_UNAVAILABLE');
        expect(web.completeRun(runId: 'web-run-1'), isNull);
        expect(web.currentBundle, isNull);
        expect(webNotifications, 0);
        expect(web.v024EvaluationCount, 0);
      },
    );

    testWidgets(
      'T4: end-to-end AudioDiagnosticsDock live refresh of all 6 strips and resetLiveCapture -> honest empty state',
      (tester) async {
        final controller = AudioDiagnosticsLiveSessionController(
          baselineSoakRuns: _buildBaselineRuns(),
          includeV024QualificationBundle: true,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioDiagnosticsDock(
                  dataListenable: controller.bundleListenable,
                  onResetLiveCapture: controller.resetLiveCapture,
                  initiallyExpanded: true,
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);

        controller.recordPulseStatusJson(
          _validPulseSnapshot(presentedSample: 960, underruns: 0),
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
        );
        controller.recordPulseStatusJson(
          _validPulseSnapshot(presentedSample: 4800, underruns: 0),
          phase: I023PulseLifecyclePhase.steadyState,
          timestampMs: 100,
        );
        controller.completeRun(runId: 'ui-live-run-1');
        await tester.pumpAndSettle();

        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsNothing);
        expect(find.byType(AudioI023UnderrunPhaseStrip), findsOneWidget);
        expect(find.byType(AudioI023MultiRunSoakStrip), findsOneWidget);
        expect(find.byType(AudioI023SoakTrendStrip), findsOneWidget);
        expect(find.byType(AudioI023ClosureEvidenceGateStrip), findsOneWidget);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsOneWidget);
        expect(
          find.byType(AudioV024QualificationBundleStrip),
          findsOneWidget,
        );
        expect(controller.v024EvaluationCount, 1);

        final resetFinder = find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey);
        expect(resetFinder, findsOneWidget);
        await tester.tap(resetFinder);
        await tester.pumpAndSettle();

        expect(controller.currentBundle, isNull);
        expect(controller.collector.activeSamples, isEmpty);
        expect(controller.collector.completedRuns, isEmpty);
        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
      },
    );

    test(
      'T5: dispose is idempotent and post-dispose mutations fail closed safely without throwing',
      () {
        final controller = AudioDiagnosticsLiveSessionController();
        controller.recordPulseStatusJson(
          _validPulseSnapshot(),
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 0,
        );
        expect(controller.currentBundle, isNotNull);

        controller.dispose();
        // Second dispose must be a safe no-op.
        expect(() => controller.dispose(), returnsNormally);

        final afterDispose = controller.recordPulseStatusJson(
          _validPulseSnapshot(),
          phase: I023PulseLifecyclePhase.steadyState,
          timestampMs: 50,
        );
        expect(afterDispose.accepted, isFalse);
        expect(afterDispose.rejectionCode, 'CONTROLLER_DISPOSED');
        expect(controller.completeRun(runId: 'after-dispose'), isNull);
        expect(() => controller.resetLiveCapture(), returnsNormally);
      },
    );

    test(
      'T6: static Web-safe & redline guard on audio_diagnostics_host_adapter.dart',
      () {
        final source = File('lib/audio_diagnostics_host_adapter.dart')
            .readAsStringSync();
        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'DateTime.now',
          'Timer.',
          'syncLock',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
        ]) {
          expect(
            source.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found in audio_diagnostics_host_adapter.dart: $forbidden',
          );
        }
      },
    );
  });
}
