import 'dart:convert';

import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';
import 'package:test/test.dart';

List<I023PulsePhaseSample> _cleanRunSamples() => const [
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
        underflowCount: 0,
        presentedFrames: 0,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 40,
        underflowCount: 0,
        presentedFrames: 1920,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.resume,
        timestampMs: 120,
        underflowCount: 0,
        presentedFrames: 5760,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.steadyState,
        timestampMs: 240,
        underflowCount: 0,
        presentedFrames: 11520,
      ),
    ];

List<I023PulsePhaseSample> _intermittentStartupResumeSamples() => const [
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
        underflowCount: 0,
        presentedFrames: 0,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 40,
        underflowCount: 2,
        presentedFrames: 960,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.resume,
        timestampMs: 120,
        underflowCount: 3,
        presentedFrames: 2880,
      ),
      I023PulsePhaseSample(
        phase: I023PulseLifecyclePhase.steadyState,
        timestampMs: 200,
        underflowCount: 3,
        presentedFrames: 6720,
      ),
    ];

void main() {
  group('I-023 Slice 5: I023PulseMultiRunSoakEvaluator', () {
    test(
      'T1: rejects <5 clean runs (no single-run greenwashing) and passes 5 clean runs while keeping honesty flags closed',
      () {
        final singleRun = I023PulseMultiRunSoakEvaluator.evaluate([
          I023PulseSoakRunInput(runId: 'run-1', samples: _cleanRunSamples()),
        ]);
        expect(singleRun.totalRuns, equals(1));
        expect(singleRun.minRequiredRuns, equals(5));
        expect(singleRun.passedRuns, equals(1));
        expect(singleRun.failedRuns, equals(0));
        expect(singleRun.soakGatePassed, isFalse);
        expect(singleRun.failureReasons, contains('INSUFFICIENT_SOAK_RUNS'));
        expect(singleRun.singleRunPassIsSufficient, isFalse);
        expect(singleRun.i023Closed, isFalse);
        expect(singleRun.physicalPresentationVerified, isFalse);
        expect(singleRun.verifiedOnLinuxNullSinkOnly, isTrue);

        final fourRuns = I023PulseMultiRunSoakEvaluator.evaluate([
          for (var i = 1; i <= 4; i++)
            I023PulseSoakRunInput(
              runId: 'run-$i',
              samples: _cleanRunSamples(),
            ),
        ]);
        expect(fourRuns.soakGatePassed, isFalse);
        expect(fourRuns.failureReasons, contains('INSUFFICIENT_SOAK_RUNS'));

        final fiveRuns = I023PulseMultiRunSoakEvaluator.evaluate([
          for (var i = 1; i <= 5; i++)
            I023PulseSoakRunInput(
              runId: 'run-$i',
              samples: _cleanRunSamples(),
            ),
        ]);
        expect(fiveRuns.totalRuns, equals(5));
        expect(fiveRuns.passedRuns, equals(5));
        expect(fiveRuns.failedRuns, equals(0));
        expect(fiveRuns.intermittencyRate, equals(0.0));
        expect(fiveRuns.soakGatePassed, isTrue);
        expect(fiveRuns.failureReasons, isEmpty);
        expect(fiveRuns.clockSource, equals(i023ExpectedPulseClockSource));
        expect(fiveRuns.physicalPresentationVerified, isFalse);
        expect(fiveRuns.i023Closed, isFalse);
        expect(fiveRuns.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(fiveRuns.singleRunPassIsSufficient, isFalse);
      },
    );

    test(
      'T2: captures intermittent startup/resume underrun in 1 of 5 runs with deterministic toJson()',
      () {
        final runs = [
          I023PulseSoakRunInput(runId: 'run-1', samples: _cleanRunSamples()),
          I023PulseSoakRunInput(runId: 'run-2', samples: _cleanRunSamples()),
          I023PulseSoakRunInput(runId: 'run-3', samples: _cleanRunSamples()),
          I023PulseSoakRunInput(
            runId: 'run-4',
            samples: _intermittentStartupResumeSamples(),
          ),
          I023PulseSoakRunInput(runId: 'run-5', samples: _cleanRunSamples()),
        ];

        final r1 = I023PulseMultiRunSoakEvaluator.evaluate(runs);
        final r2 = I023PulseMultiRunSoakEvaluator.evaluate(runs);

        expect(r1.totalRuns, equals(5));
        expect(r1.passedRuns, equals(4));
        expect(r1.failedRuns, equals(1));
        expect(r1.intermittencyRate, closeTo(0.2, 1e-12));
        expect(r1.soakGatePassed, isFalse);
        expect(
          r1.failureReasons,
          containsAll(<String>[
            'INTERMITTENT_UNDERRUN_DETECTED:startup',
            'INTERMITTENT_UNDERRUN_DETECTED:resume',
          ]),
        );

        final startupSummary =
            r1.summaryFor(I023PulseLifecyclePhase.startup);
        expect(startupSummary.affectedRunCount, equals(1));
        expect(startupSummary.affectedRunIds, equals(['run-4']));
        expect(startupSummary.totalUnderruns, equals(2));
        expect(startupSummary.maxSingleRunUnderruns, equals(2));

        final resumeSummary = r1.summaryFor(I023PulseLifecyclePhase.resume);
        expect(resumeSummary.affectedRunCount, equals(1));
        expect(resumeSummary.affectedRunIds, equals(['run-4']));
        expect(resumeSummary.totalUnderruns, equals(1));
        expect(resumeSummary.maxSingleRunUnderruns, equals(1));

        final j1 = jsonEncode(r1.toJson());
        final j2 = jsonEncode(r2.toJson());
        expect(j1, equals(j2));
        expect(r1.toJson()['schema'], equals('studio.audio.i023MultiRunSoak.v1'));
        expect(r1.toJson()['i023Closed'], isFalse);
        expect(r1.toJson()['singleRunPassIsSufficient'], isFalse);
      },
    );

    test(
      'T3: fail-closed matrix rejects minRequiredRuns < 5, blank/duplicate runIds, and forged clockSource runs',
      () {
        expect(
          () => I023PulseMultiRunSoakEvaluator.evaluate(
            [I023PulseSoakRunInput(runId: 'run-1', samples: _cleanRunSamples())],
            minRequiredRuns: 1,
          ),
          throwsArgumentError,
        );
        expect(
          () => I023PulseMultiRunSoakEvaluator.evaluate([
            I023PulseSoakRunInput(runId: '   ', samples: _cleanRunSamples()),
          ]),
          throwsArgumentError,
        );
        expect(
          () => I023PulseMultiRunSoakEvaluator.evaluate([
            I023PulseSoakRunInput(runId: 'dup', samples: _cleanRunSamples()),
            I023PulseSoakRunInput(runId: 'dup', samples: _cleanRunSamples()),
          ]),
          throwsArgumentError,
        );

        final forgedRuns = [
          for (var i = 1; i <= 4; i++)
            I023PulseSoakRunInput(
              runId: 'run-$i',
              samples: _cleanRunSamples(),
            ),
          const I023PulseSoakRunInput(
            runId: 'run-5-forged',
            samples: [
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 0,
                underflowCount: 0,
                presentedFrames: 0,
                clockSource: 'interpolated-fake-clock',
              ),
            ],
          ),
        ];

        final report = I023PulseMultiRunSoakEvaluator.evaluate(forgedRuns);
        expect(report.totalRuns, equals(5));
        expect(report.passedRuns, equals(4));
        expect(report.failedRuns, equals(1));
        expect(report.soakGatePassed, isFalse);
        expect(
          report.failureReasons,
          contains('INVALID_RUN_TELEMETRY:run-5-forged'),
        );
        expect(report.i023Closed, isFalse);
      },
    );
  });
}
