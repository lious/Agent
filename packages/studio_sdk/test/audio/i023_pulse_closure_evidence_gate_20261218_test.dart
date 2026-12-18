import 'dart:convert';

import 'package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart';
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
  group('I-023 Slice 7: Pulse closure evidence gate', () {
    test(
      'T1: 5-run green null-sink soak + improved trend passes Linux soak gate yet hard-blocks closure with all 4 external gates and deterministic SHA-256',
      () {
        final baseline = I023PulseMultiRunSoakEvaluator.evaluate([
          _runWithPhaseUnderrun('b1', I023PulseLifecyclePhase.startup, 2),
          _cleanRun('b2'),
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
        final trend = I023PulseSoakTrendComparator.compare(
          baseline: baseline,
          candidate: candidate,
        );

        final reportA = I023PulseClosureEvidenceGate.evaluate(
          soakReport: candidate,
          trendReport: trend,
          releaseCandidateLabel: 'rc-20261218',
        );
        final reportB = I023PulseClosureEvidenceGate.evaluate(
          soakReport: candidate,
          trendReport: trend,
          releaseCandidateLabel: 'rc-20261218',
        );

        expect(reportA.schema, I023PulseClosureEvidenceReport.schemaId);
        expect(reportA.linuxNullSinkSoakPassed, isTrue);
        expect(reportA.trendVerdict, I023SoakTrendVerdict.improved);
        expect(reportA.canCloseI023, isFalse);
        expect(reportA.i023Closed, isFalse);
        expect(reportA.physicalPresentationVerified, isFalse);
        expect(reportA.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(reportA.singleRunPassIsSufficient, isFalse);
        expect(reportA.provesPhysicalHardwareFix, isFalse);
        expect(reportA.clockSource, i023ExpectedPulseClockSource);
        expect(
          reportA.remainingBlockingGates,
          equals(const <String>[
            'MANUAL_CLOSURE_SIGNOFF_PENDING',
            'PHYSICAL_HARDWARE_PRESENTATION_PENDING',
            'REAL_SINK_SOAK_PENDING',
            'SIX_PLATFORM_AUDIO_PARITY_PENDING',
          ]),
        );
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(reportA.evidenceSha256),
          isTrue,
        );
        expect(reportA.evidenceSha256, reportB.evidenceSha256);
        expect(jsonEncode(reportA.toJson()), jsonEncode(reportB.toJson()));
      },
    );

    test(
      'T2: <5 runs, intermittent underrun, or regressed/insufficient trend fails linuxNullSinkSoakPassed while preserving all 4 external gates',
      () {
        final shortSoak = I023PulseMultiRunSoakEvaluator.evaluate([
          _cleanRun('s1'),
          _cleanRun('s2'),
          _cleanRun('s3'),
        ]);
        final shortGate = I023PulseClosureEvidenceGate.evaluate(
          soakReport: shortSoak,
        );
        expect(shortGate.linuxNullSinkSoakPassed, isFalse);
        expect(shortGate.canCloseI023, isFalse);
        expect(
          shortGate.remainingBlockingGates,
          containsAll(const <String>[
            'LINUX_NULL_SINK_SOAK_INSUFFICIENT_RUNS',
            'LINUX_NULL_SINK_SOAK_FAILED',
            'MANUAL_CLOSURE_SIGNOFF_PENDING',
            'PHYSICAL_HARDWARE_PRESENTATION_PENDING',
            'REAL_SINK_SOAK_PENDING',
            'SIX_PLATFORM_AUDIO_PARITY_PENDING',
          ]),
        );

        final clean5 = I023PulseMultiRunSoakEvaluator.evaluate([
          _cleanRun('c1'),
          _cleanRun('c2'),
          _cleanRun('c3'),
          _cleanRun('c4'),
          _cleanRun('c5'),
        ]);
        final regressed5 = I023PulseMultiRunSoakEvaluator.evaluate([
          _runWithPhaseUnderrun('r1', I023PulseLifecyclePhase.seek, 1),
          _cleanRun('r2'),
          _cleanRun('r3'),
          _cleanRun('r4'),
          _cleanRun('r5'),
        ]);
        final regressedTrend = I023PulseSoakTrendComparator.compare(
          baseline: clean5,
          candidate: regressed5,
        );
        final regressedGate = I023PulseClosureEvidenceGate.evaluate(
          soakReport: clean5,
          trendReport: regressedTrend,
        );
        expect(regressedGate.linuxNullSinkSoakPassed, isFalse);
        expect(
          regressedGate.remainingBlockingGates,
          contains('SOAK_TREND_REGRESSED'),
        );

        final insufficientTrend = I023PulseSoakTrendComparator.compare(
          baseline: clean5,
          candidate: shortSoak,
        );
        final insufficientGate = I023PulseClosureEvidenceGate.evaluate(
          soakReport: clean5,
          trendReport: insufficientTrend,
        );
        expect(insufficientGate.linuxNullSinkSoakPassed, isFalse);
        expect(
          insufficientGate.remainingBlockingGates,
          contains('SOAK_TREND_INSUFFICIENT_EVIDENCE'),
        );
      },
    );

    test(
      'T3: fail-closed negative matrix rejects blank label and incomplete phaseSummaries',
      () {
        final clean5 = I023PulseMultiRunSoakEvaluator.evaluate([
          _cleanRun('c1'),
          _cleanRun('c2'),
          _cleanRun('c3'),
          _cleanRun('c4'),
          _cleanRun('c5'),
        ]);

        expect(
          () => I023PulseClosureEvidenceGate.evaluate(
            soakReport: clean5,
            releaseCandidateLabel: '   ',
          ),
          throwsArgumentError,
        );

        final incomplete = I023PulseMultiRunSoakReport(
          totalRuns: 5,
          minRequiredRuns: 5,
          passedRuns: 5,
          failedRuns: 0,
          intermittencyRate: 0.0,
          soakGatePassed: true,
          failureReasons: const <String>[],
          phaseSummaries:
              const <I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{},
        );
        expect(
          () => I023PulseClosureEvidenceGate.evaluate(soakReport: incomplete),
          throwsArgumentError,
        );
      },
    );
  });
}
