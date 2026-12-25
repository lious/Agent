import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_editor_ui/audio_i023_multi_run_soak_strip.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

AudioDiagnosticsBundleData _buildBundleFromCollector(
  I023PulseLiveTelemetryCollector collector,
) {
  final allSamples = <I023PulsePhaseSample>[
    for (final run in collector.completedRuns) ...run.samples,
    ...collector.activeSamples,
  ];
  final runs = collector.completedRuns;
  final soakReport = runs.isNotEmpty
      ? I023PulseMultiRunSoakEvaluator.evaluate(runs)
      : null;
  return AudioDiagnosticsBundleData(
    underrunSamples: allSamples.isEmpty ? null : allSamples,
    soakRuns: runs.isEmpty ? null : runs,
    closureSoakReport: soakReport,
  );
}

void main() {
  group('Slice A7: AudioDiagnosticsDock live ValueListenable refresh', () {
    testWidgets('T5: backward compatible with static data and empty state (default collapsed)', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioDiagnosticsDock(),
            ),
          ),
        ),
      );

      expect(find.byKey(AudioDiagnosticsDock.dockKey), findsOneWidget);
      expect(find.byKey(AudioDiagnosticsDock.toggleHeaderKey), findsOneWidget);
      expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsNothing);

      await tester.tap(find.byKey(AudioDiagnosticsDock.toggleHeaderKey));
      await tester.pumpAndSettle();
      expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
      expect(find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey), findsNothing);
    });

    testWidgets('T6: dataListenable refreshes in place, strictly overrides static data (including null -> empty), and reset button works', (tester) async {
      final collector = I023PulseLiveTelemetryCollector();
      final staleStaticData = AudioDiagnosticsBundleData(
        underrunSamples: const [
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 0,
            underflowCount: 0,
            presentedFrames: 960,
          ),
        ],
      );
      final notifier = ValueNotifier<AudioDiagnosticsBundleData?>(null);
      var resetCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioDiagnosticsDock(
                data: staleStaticData,
                dataListenable: notifier,
                onResetLiveCapture: () {
                  resetCount++;
                  collector.reset();
                  notifier.value = null;
                },
              ),
            ),
          ),
        ),
      );

      // Expand dock: dataListenable.value == null must show honest empty state,
      // NOT fall back to staleStaticData.
      await tester.tap(find.byKey(AudioDiagnosticsDock.toggleHeaderKey));
      await tester.pumpAndSettle();
      expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
      expect(find.byType(AudioI023UnderrunPhaseStrip), findsNothing);

      // Ingest live Pulse snapshots and push new bundle via ValueNotifier.
      collector.ingestPulseStatusJson(
        const <String, Object?>{
          'clockSource': 'pulse-service-noninterpolated',
          'pumpPolicy': 'pulse-event-poll-max2000us',
          'presentedSample': 960,
          'underruns': 0,
        },
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
      );
      collector.ingestPulseStatusJson(
        const <String, Object?>{
          'clockSource': 'pulse-service-noninterpolated',
          'pumpPolicy': 'pulse-event-poll-max2000us',
          'presentedSample': 1920,
          'underruns': 0,
        },
        phase: I023PulseLifecyclePhase.resume,
        timestampMs: 25,
      );
      collector.finalizeCurrentRun(runId: 'live-run-1');
      notifier.value = _buildBundleFromCollector(collector);
      await tester.pumpAndSettle();

      expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsNothing);
      expect(find.byType(AudioI023UnderrunPhaseStrip), findsOneWidget);
      expect(find.byType(AudioI023MultiRunSoakStrip), findsOneWidget);
      expect(find.byType(AudioI023ClosureEvidenceGateStrip), findsOneWidget);
      expect(find.byKey(AudioDiagnosticsDock.liveSummaryKey), findsOneWidget);
      expect(find.textContaining('2 样本'), findsOneWidget);
      expect(find.textContaining('1 轮'), findsOneWidget);

      // Reset button >= 48x48dp and returns immediately to honest empty state.
      final resetFinder = find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey);
      expect(resetFinder, findsOneWidget);
      final resetSize = tester.getSize(resetFinder);
      expect(resetSize.width, greaterThanOrEqualTo(48));
      expect(resetSize.height, greaterThanOrEqualTo(48));

      await tester.ensureVisible(resetFinder);
      await tester.tap(resetFinder);
      await tester.pumpAndSettle();

      expect(resetCount, 1);
      expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
      expect(find.byType(AudioI023UnderrunPhaseStrip), findsNothing);

      notifier.dispose();
    });

    testWidgets('T7: three viewports zero overflow + >=48x48dp touch targets + UI static redline guard', (tester) async {
      final collector = I023PulseLiveTelemetryCollector();
      collector.ingestPulseStatusJson(
        const <String, Object?>{
          'clockSource': 'pulse-service-noninterpolated',
          'pumpPolicy': 'pulse-event-poll-max2000us',
          'presentedSample': 960,
          'underruns': 0,
        },
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
      );
      collector.finalizeCurrentRun(runId: 'vp-run-1');
      final notifier = ValueNotifier<AudioDiagnosticsBundleData?>(
        _buildBundleFromCollector(collector),
      );

      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioDiagnosticsDock(
                  initiallyExpanded: true,
                  dataListenable: notifier,
                  onResetLiveCapture: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final headerSize = tester.getSize(
          find.byKey(AudioDiagnosticsDock.toggleHeaderKey),
        );
        expect(headerSize.height, greaterThanOrEqualTo(48));
        final resetSize = tester.getSize(
          find.byKey(AudioDiagnosticsDock.resetLiveCaptureKey),
        );
        expect(resetSize.width, greaterThanOrEqualTo(48));
        expect(resetSize.height, greaterThanOrEqualTo(48));
      }

      notifier.dispose();

      // Static UI redline guard on audio_diagnostics_dock.dart.
      final source = File('lib/audio_diagnostics_dock.dart').readAsStringSync();
      expect(source.contains('package:material_ui/material_ui.dart'), isTrue);
      expect(source.contains('EditingBayTokens'), isTrue);
      for (final forbidden in const [
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'dart:io',
        'dart:ffi',
        'syncLock',
      ]) {
        expect(
          source.contains(forbidden),
          isFalse,
          reason: 'UI redline violated: found $forbidden',
        );
      }
    });
  });
}
