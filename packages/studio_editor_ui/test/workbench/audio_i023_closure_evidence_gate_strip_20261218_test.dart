// ignore_for_file: implementation_imports

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

I023PulseMultiRunSoakReport _makeSoakReport({
  int totalRuns = 5,
  int failedRuns = 0,
  bool incompletePhases = false,
}) {
  final summaries = <I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{
    I023PulseLifecyclePhase.startup: I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.startup,
      affectedRunCount: failedRuns,
      affectedRunIds: <String>[for (var i = 0; i < failedRuns; i++) 'r-$i'],
      totalUnderruns: failedRuns,
      maxSingleRunUnderruns: failedRuns > 0 ? 1 : 0,
    ),
    if (!incompletePhases) ...<I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{
      I023PulseLifecyclePhase.resume: const I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.resume,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
      I023PulseLifecyclePhase.seek: const I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.seek,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
      I023PulseLifecyclePhase.deviceRebind: const I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.deviceRebind,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
      I023PulseLifecyclePhase.steadyState: const I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.steadyState,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
    },
  };
  final passedRuns = (totalRuns - failedRuns).clamp(0, totalRuns);
  return I023PulseMultiRunSoakReport(
    totalRuns: totalRuns,
    minRequiredRuns: 5,
    passedRuns: passedRuns,
    failedRuns: failedRuns,
    intermittencyRate: totalRuns == 0 ? 0.0 : failedRuns / totalRuns,
    soakGatePassed: totalRuns >= 5 && failedRuns == 0,
    failureReasons: failedRuns > 0
        ? const <String>['INTERMITTENT_UNDERRUN_OBSERVED']
        : const <String>[],
    phaseSummaries: summaries,
  );
}

void main() {
  group('AudioI023ClosureEvidenceGateStrip (Batch 14 TDD)', () {
    testWidgets(
      'T1: renders SHA-256 evidence seal, trend verdict, and all 4 external blocking gates even when soak is green',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final baseline = _makeSoakReport(totalRuns: 5, failedRuns: 2);
        final candidate = _makeSoakReport(totalRuns: 5, failedRuns: 0);
        final trend = I023PulseSoakTrendComparator.compare(
          baseline: baseline,
          candidate: candidate,
        );
        final expected = I023PulseClosureEvidenceGate.evaluate(
          soakReport: candidate,
          trendReport: trend,
          releaseCandidateLabel: 'rc-20261218',
        );

        var recheckCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023ClosureEvidenceGateStrip(
                  soakReport: candidate,
                  trendReport: trend,
                  releaseCandidateLabel: 'rc-20261218',
                  onRecheckRequested: () => recheckCount++,
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(AudioI023ClosureEvidenceGateStrip.honestyBannerKey), findsOneWidget);
        expect(find.textContaining(expected.evidenceSha256), findsOneWidget);
        expect(find.textContaining('improved'), findsWidgets);
        for (final gate in i023ExternalClosureBlockingGates) {
          expect(find.textContaining(gate), findsOneWidget);
        }

        await tester.tap(find.byKey(AudioI023ClosureEvidenceGateStrip.recheckButtonKey));
        await tester.pump();
        expect(recheckCount, 1);
      },
    );

    testWidgets(
      'T2: fail-closed inline block catches blank releaseCandidateLabel and incomplete phaseSummaries',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023ClosureEvidenceGateStrip(
                  soakReport: _makeSoakReport(),
                  releaseCandidateLabel: '   ',
                ),
              ),
            ),
          ),
        );
        expect(find.byKey(AudioI023ClosureEvidenceGateStrip.failClosedBlockKey), findsOneWidget);
        expect(find.byKey(AudioI023ClosureEvidenceGateStrip.honestyBannerKey), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023ClosureEvidenceGateStrip(
                  soakReport: _makeSoakReport(incompletePhases: true),
                ),
              ),
            ),
          ),
        );
        expect(find.byKey(AudioI023ClosureEvidenceGateStrip.failClosedBlockKey), findsOneWidget);
      },
    );

    testWidgets(
      'T3: locks 7 non-dismissible honesty invariants, pure read-only controls, and >=48x48dp touch target',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023ClosureEvidenceGateStrip(
                  soakReport: _makeSoakReport(),
                  onRecheckRequested: () {},
                ),
              ),
            ),
          ),
        );

        expect(find.textContaining('canCloseI023=false'), findsOneWidget);
        expect(find.textContaining('i023Closed=false'), findsOneWidget);
        expect(find.textContaining('physicalPresentationVerified=false'), findsOneWidget);
        expect(find.textContaining('verifiedOnLinuxNullSinkOnly=true'), findsOneWidget);
        expect(find.textContaining('singleRunPassIsSufficient=false'), findsOneWidget);
        expect(find.textContaining('provesPhysicalHardwareFix=false'), findsOneWidget);
        expect(find.textContaining('pulse-service-noninterpolated'), findsOneWidget);

        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);

        final size = tester.getSize(
          find.byKey(AudioI023ClosureEvidenceGateStrip.recheckButtonKey),
        );
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      },
    );
  });
}
