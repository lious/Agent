// ignore_for_file: implementation_imports

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/audio_i023_soak_trend_strip.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

I023PulseMultiRunSoakReport _makeSoakReport({
  required int totalRuns,
  int startupRuns = 0,
  int startupUnderruns = 0,
  int startupMax = 0,
  int resumeRuns = 0,
  int resumeUnderruns = 0,
  int resumeMax = 0,
  int seekRuns = 0,
  int seekUnderruns = 0,
  int seekMax = 0,
  bool incompletePhases = false,
}) {
  final summaries = <I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{
    I023PulseLifecyclePhase.startup: I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.startup,
      affectedRunCount: startupRuns,
      affectedRunIds: <String>[
        for (var i = 0; i < startupRuns; i++) 'run-startup-$i',
      ],
      totalUnderruns: startupUnderruns,
      maxSingleRunUnderruns: startupMax,
    ),
    I023PulseLifecyclePhase.resume: I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.resume,
      affectedRunCount: resumeRuns,
      affectedRunIds: <String>[
        for (var i = 0; i < resumeRuns; i++) 'run-resume-$i',
      ],
      totalUnderruns: resumeUnderruns,
      maxSingleRunUnderruns: resumeMax,
    ),
    if (!incompletePhases) ...<I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{
      I023PulseLifecyclePhase.seek: I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.seek,
        affectedRunCount: seekRuns,
        affectedRunIds: <String>[
          for (var i = 0; i < seekRuns; i++) 'run-seek-$i',
        ],
        totalUnderruns: seekUnderruns,
        maxSingleRunUnderruns: seekMax,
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
  final affectedRuns = <int>[startupRuns, resumeRuns, seekRuns].reduce(
    (a, b) => a > b ? a : b,
  );
  final passedRuns = (totalRuns - affectedRuns).clamp(0, totalRuns);
  return I023PulseMultiRunSoakReport(
    totalRuns: totalRuns,
    minRequiredRuns: 5,
    passedRuns: passedRuns,
    failedRuns: affectedRuns,
    intermittencyRate: totalRuns == 0 ? 0.0 : affectedRuns / totalRuns,
    soakGatePassed: totalRuns >= 5 && affectedRuns == 0,
    failureReasons: totalRuns < 5
        ? const <String>['INSUFFICIENT_RUNS']
        : (affectedRuns > 0
            ? const <String>['INTERMITTENT_UNDERRUN_OBSERVED']
            : const <String>[]),
    phaseSummaries: summaries,
  );
}

void main() {
  group('AudioI023SoakTrendStrip (Batch 13 TDD)', () {
    testWidgets(
      'T1: renders regressed/insufficient verdicts and highlights single-phase regression',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final baseline = _makeSoakReport(
          totalRuns: 5,
          startupRuns: 3,
          startupUnderruns: 6,
          startupMax: 2,
          resumeRuns: 0,
          resumeUnderruns: 0,
          resumeMax: 0,
        );
        // Net underruns drop (6 -> 2), yet resume regressed (0 -> 2): must show regressed.
        final regressedCandidate = _makeSoakReport(
          totalRuns: 5,
          startupRuns: 0,
          startupUnderruns: 0,
          startupMax: 0,
          resumeRuns: 2,
          resumeUnderruns: 2,
          resumeMax: 1,
        );

        var recheckCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023SoakTrendStrip(
                  baseline: baseline,
                  candidate: regressedCandidate,
                  baselineLabel: 'base-r1',
                  candidateLabel: 'cand-r2',
                  onRecheckRequested: () => recheckCount++,
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(AudioI023SoakTrendStrip.honestyBannerKey), findsOneWidget);
        expect(find.byKey(AudioI023SoakTrendStrip.verdictBadgeKey), findsOneWidget);
        expect(find.textContaining('regressed'), findsWidgets);
        expect(find.textContaining('resume'), findsWidgets);
        expect(find.textContaining('startup'), findsWidgets);

        await tester.tap(find.byKey(AudioI023SoakTrendStrip.recheckButtonKey));
        await tester.pump();
        expect(recheckCount, 1);

        // Insufficient runs (< 5) forces insufficientEvidence.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023SoakTrendStrip(
                  baseline: _makeSoakReport(totalRuns: 3),
                  candidate: _makeSoakReport(totalRuns: 5),
                ),
              ),
            ),
          ),
        );
        expect(find.textContaining('insufficientEvidence'), findsWidgets);
      },
    );

    testWidgets(
      'T2: fail-closed inline error block catches blank labels and incomplete phaseSummaries',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023SoakTrendStrip(
                  baseline: _makeSoakReport(totalRuns: 5),
                  candidate: _makeSoakReport(totalRuns: 5),
                  baselineLabel: '   ',
                ),
              ),
            ),
          ),
        );
        expect(find.byKey(AudioI023SoakTrendStrip.failClosedBlockKey), findsOneWidget);
        expect(find.byKey(AudioI023SoakTrendStrip.honestyBannerKey), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023SoakTrendStrip(
                  baseline: _makeSoakReport(totalRuns: 5, incompletePhases: true),
                  candidate: _makeSoakReport(totalRuns: 5),
                ),
              ),
            ),
          ),
        );
        expect(find.byKey(AudioI023SoakTrendStrip.failClosedBlockKey), findsOneWidget);
      },
    );

    testWidgets(
      'T3: enforces 6 non-dismissible honesty invariants, pure read-only controls, and >=48x48dp touch target',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023SoakTrendStrip(
                  baseline: _makeSoakReport(totalRuns: 5),
                  candidate: _makeSoakReport(totalRuns: 5),
                  onRecheckRequested: () {},
                ),
              ),
            ),
          ),
        );

        expect(find.textContaining('pulse-service-noninterpolated'), findsOneWidget);
        expect(find.textContaining('i023Closed=false'), findsOneWidget);
        expect(find.textContaining('physicalPresentationVerified=false'), findsOneWidget);
        expect(find.textContaining('verifiedOnLinuxNullSinkOnly=true'), findsOneWidget);
        expect(find.textContaining('singleRunPassIsSufficient=false'), findsOneWidget);
        expect(find.textContaining('provesPhysicalHardwareFix=false'), findsOneWidget);

        // Pure read-only: zero write toggles or sliders.
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);

        final recheckSize = tester.getSize(
          find.byKey(AudioI023SoakTrendStrip.recheckButtonKey),
        );
        expect(recheckSize.width, greaterThanOrEqualTo(48));
        expect(recheckSize.height, greaterThanOrEqualTo(48));
      },
    );
  });
}
