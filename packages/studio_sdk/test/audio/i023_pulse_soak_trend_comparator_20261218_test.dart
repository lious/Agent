import 'dart:convert';

import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';
import 'package:test/test.dart';

I023PulseSoakRunInput _cleanRun(String runId) {
  return I023PulseSoakRunInput(
    runId: runId,
    samples: const <I023PulsePhaseSample>[
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
        underflowCount: 0,
        presentedFrames: 480,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.steadyState,
        timestampMs: 20,
        underflowCount: 0,
        presentedFrames: 1440,
      ),
    ],
  );
}

I023PulseSoakRunInput _runWithPhaseUnderrun(
  String runId,
  I023PulseLifecyclePhase phase,
  int underruns,
) {
  return I023PulseSoakRunInput(
    runId: runId,
    samples: <I023PulsePhaseSample>[
      I023PulsePhaseSample(
        phase: phase,
        timestampMs: 0,
        underflowCount: 0,
        presentedFrames: 480,
      ),
      I023PulsePhaseSample(
        phase: phase,
        timestampMs: 20,
        underflowCount: underruns,
        presentedFrames: 960,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.steadyState,
        timestampMs: 40,
        underflowCount: underruns,
        presentedFrames: 1920,
      ),
    ],
  );
}

void main() {
  group('I-023 Slice 6: Pulse soak trend comparator', () {
    test(
      'T1: >=5-run genuine improvement & unchanged comparison preserve all 6 honesty invariants and deterministic JSON',
      () {
        final baseline = I023PulseMultiRunSoakEvaluator.evaluate([
          _runWithPhaseUnderrun('b1', I023PulseLifecyclePhase.startup, 2),
          _runWithPhaseUnderrun('b2', I023PulseLifecyclePhase.seek, 1),
          _cleanRun('b3'),
          _cleanRun('b4'),
          _cleanRun('b5'),
        ]);
        final candidate = I023PulseMultiRunSoakEvaluator.evaluate([
          _cleanRun('c1'),
          _cleanRun('c2'),
          _cleanRun('c3'),
          _cleanRun('c4'),
          _cleanRun('c5'),
        ]);

        final reportA = I023PulseSoakTrendComparator.compare(
          baseline: baseline,
          candidate: candidate,
          baselineLabel: 'before-prefill-tune',
          candidateLabel: 'after-prefill-tune',
        );
        final reportB = I023PulseSoakTrendComparator.compare(
          baseline: baseline,
          candidate: candidate,
          baselineLabel: 'before-prefill-tune',
          candidateLabel: 'after-prefill-tune',
        );

        expect(reportA.schema, I023PulseSoakTrendComparisonReport.schemaId);
        expect(reportA.verdict, I023SoakTrendVerdict.improved);
        expect(reportA.regressedPhases, isEmpty);
        expect(
          reportA.improvedPhases,
          equals(<I023PulseLifecyclePhase>[
            I023PulseLifecyclePhase.startup,
            I023PulseLifecyclePhase.seek,
          ]),
        );
        expect(reportA.blockingReasons, isEmpty);
        expect(reportA.clockSource, i023ExpectedPulseClockSource);
        expect(reportA.physicalPresentationVerified, isFalse);
        expect(reportA.i023Closed, isFalse);
        expect(reportA.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(reportA.singleRunPassIsSufficient, isFalse);
        expect(reportA.provesPhysicalHardwareFix, isFalse);
        expect(
          reportA.phaseDeltas.length,
          I023PulseLifecyclePhase.values.length,
        );
        expect(jsonEncode(reportA.toJson()), jsonEncode(reportB.toJson()));

        // Identical 5-run clean reports -> unchanged.
        final unchanged = I023PulseSoakTrendComparator.compare(
          baseline: candidate,
          candidate: candidate,
        );
        expect(unchanged.verdict, I023SoakTrendVerdict.unchanged);
        expect(unchanged.regressedPhases, isEmpty);
        expect(unchanged.improvedPhases, isEmpty);
      },
    );

    test(
      'T2: single-phase regression cannot be masked by net total reduction, and <5 runs forces insufficientEvidence',
      () {
        // Baseline: 3 startup underruns in 1 run, 0 seek underruns.
        // Candidate: 0 startup underruns, but 1 new seek underrun -> net total drops 3 -> 1,
        // yet seek regressed so verdict MUST be regressed!
        final baseline = I023PulseMultiRunSoakEvaluator.evaluate([
          _runWithPhaseUnderrun('b1', I023PulseLifecyclePhase.startup, 3),
          _cleanRun('b2'),
          _cleanRun('b3'),
          _cleanRun('b4'),
          _cleanRun('b5'),
        ]);
        final regressedCandidate = I023PulseMultiRunSoakEvaluator.evaluate([
          _runWithPhaseUnderrun('c1', I023PulseLifecyclePhase.seek, 1),
          _cleanRun('c2'),
          _cleanRun('c3'),
          _cleanRun('c4'),
          _cleanRun('c5'),
        ]);

        final regressedReport = I023PulseSoakTrendComparator.compare(
          baseline: baseline,
          candidate: regressedCandidate,
        );
        expect(regressedReport.verdict, I023SoakTrendVerdict.regressed);
        expect(
          regressedReport.regressedPhases,
          equals(<I023PulseLifecyclePhase>[I023PulseLifecyclePhase.seek]),
        );
        expect(
          regressedReport.blockingReasons,
          contains('PHASE_REGRESSION:seek'),
        );

        // <5-run candidate (even 3/3 clean) MUST be insufficientEvidence.
        final shortCandidate = I023PulseMultiRunSoakEvaluator.evaluate([
          _cleanRun('s1'),
          _cleanRun('s2'),
          _cleanRun('s3'),
        ]);
        final shortReport = I023PulseSoakTrendComparator.compare(
          baseline: baseline,
          candidate: shortCandidate,
        );
        expect(shortReport.verdict, I023SoakTrendVerdict.insufficientEvidence);
        expect(
          shortReport.blockingReasons,
          contains('CANDIDATE_INSUFFICIENT_RUNS'),
        );
      },
    );

    test(
      'T3: fail-closed negative matrix rejects blank labels, incomplete phaseSummaries, or invalid minRequiredRuns',
      () {
        final clean5 = I023PulseMultiRunSoakEvaluator.evaluate([
          _cleanRun('r1'),
          _cleanRun('r2'),
          _cleanRun('r3'),
          _cleanRun('r4'),
          _cleanRun('r5'),
        ]);

        expect(
          () => I023PulseSoakTrendComparator.compare(
            baseline: clean5,
            candidate: clean5,
            baselineLabel: '   ',
          ),
          throwsArgumentError,
        );

        expect(
          () => I023PulseSoakTrendComparator.compare(
            baseline: clean5,
            candidate: clean5,
            candidateLabel: '',
          ),
          throwsArgumentError,
        );

        // Missing lifecycle phase summary -> fail-closed ArgumentError.
        final incompleteReport = I023PulseMultiRunSoakReport(
          totalRuns: 5,
          minRequiredRuns: 5,
          passedRuns: 5,
          failedRuns: 0,
          intermittencyRate: 0.0,
          soakGatePassed: true,
          failureReasons: const <String>[],
          phaseSummaries: const <I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{},
        );
        expect(
          () => I023PulseSoakTrendComparator.compare(
            baseline: incompleteReport,
            candidate: clean5,
          ),
          throwsArgumentError,
        );

        // Forged minRequiredRuns < 5 in manually constructed report -> insufficientEvidence.
        final forgedShortFloor = I023PulseMultiRunSoakReport(
          totalRuns: 5,
          minRequiredRuns: 1,
          passedRuns: 5,
          failedRuns: 0,
          intermittencyRate: 0.0,
          soakGatePassed: true,
          failureReasons: const <String>[],
          phaseSummaries: clean5.phaseSummaries,
        );
        final floorReport = I023PulseSoakTrendComparator.compare(
          baseline: forgedShortFloor,
          candidate: clean5,
        );
        expect(floorReport.verdict, I023SoakTrendVerdict.insufficientEvidence);
        expect(
          floorReport.blockingReasons,
          contains('BASELINE_INSUFFICIENT_RUNS'),
        );
      },
    );
  });
}
