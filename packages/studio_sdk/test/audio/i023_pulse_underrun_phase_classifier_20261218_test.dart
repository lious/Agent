import 'dart:convert';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

void main() {
  group('I-023 Slice 4: PulseAudio underrun phase classifier', () {
    test(
      'T1: classifies transient startup/resume/seek underruns across all 5 phases '
      'with deterministic toJson() and keeps i023Closed == false',
      () {
        const samples = <I023PulsePhaseSample>[
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 0,
            underflowCount: 0,
            presentedFrames: 0,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 40,
            underflowCount: 1,
            presentedFrames: 0,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 120,
            underflowCount: 1,
            presentedFrames: 2048,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.steadyState,
            timestampMs: 300,
            underflowCount: 1,
            presentedFrames: 10240,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 500,
            underflowCount: 2,
            presentedFrames: 10240,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 590,
            underflowCount: 2,
            presentedFrames: 14336,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.seek,
            timestampMs: 800,
            underflowCount: 3,
            presentedFrames: 14336,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.seek,
            timestampMs: 880,
            underflowCount: 3,
            presentedFrames: 18432,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.deviceRebind,
            timestampMs: 1000,
            underflowCount: 3,
            presentedFrames: 22528,
          ),
        ];

        final reportA = I023PulseUnderrunPhaseClassifier.evaluate(
          samples,
          maxRecoveryWindowMs: 250,
        );
        final reportB = I023PulseUnderrunPhaseClassifier.evaluate(
          samples,
          maxRecoveryWindowMs: 250,
        );

        expect(reportA.totalSamples, equals(samples.length));
        expect(reportA.totalNewUnderruns, equals(3));
        expect(reportA.unrecoveredStallDetected, isFalse);
        expect(reportA.passed, isTrue);
        expect(reportA.i023Closed, isFalse);
        expect(reportA.physicalPresentationVerified, isFalse);
        expect(reportA.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(
          reportA.clockSource,
          equals('pulse-service-noninterpolated'),
        );

        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.startup).underrunEvents,
          equals(1),
        );
        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.startup).maxRecoveryMs,
          equals(80),
        );
        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.resume).underrunEvents,
          equals(1),
        );
        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.resume).maxRecoveryMs,
          equals(90),
        );
        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.seek).underrunEvents,
          equals(1),
        );
        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.seek).maxRecoveryMs,
          equals(80),
        );
        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.deviceRebind).underrunEvents,
          equals(0),
        );
        expect(
          reportA.bucketFor(I023PulseLifecyclePhase.steadyState).underrunEvents,
          equals(0),
        );

        expect(
          jsonEncode(reportA.toJson()),
          equals(jsonEncode(reportB.toJson())),
        );
        expect(reportA.toJson()['i023Closed'], isFalse);
        expect(reportA.toJson()['physicalPresentationVerified'], isFalse);
      },
    );

    test(
      'T2: flags unrecoveredStallDetected when recovery exceeds window or frames stall',
      () {
        const stalledSamples = <I023PulsePhaseSample>[
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 0,
            underflowCount: 0,
            presentedFrames: 4096,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 50,
            underflowCount: 2,
            presentedFrames: 4096,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 450,
            underflowCount: 2,
            presentedFrames: 4096,
          ),
        ];

        final stalledReport = I023PulseUnderrunPhaseClassifier.evaluate(
          stalledSamples,
          maxRecoveryWindowMs: 250,
        );
        expect(stalledReport.totalNewUnderruns, equals(2));
        expect(stalledReport.unrecoveredStallDetected, isTrue);
        expect(stalledReport.passed, isFalse);
        expect(stalledReport.i023Closed, isFalse);

        const slowRecoverySamples = <I023PulsePhaseSample>[
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.seek,
            timestampMs: 0,
            underflowCount: 0,
            presentedFrames: 1024,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.seek,
            timestampMs: 20,
            underflowCount: 1,
            presentedFrames: 1024,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.seek,
            timestampMs: 420,
            underflowCount: 1,
            presentedFrames: 3072,
          ),
        ];

        final slowReport = I023PulseUnderrunPhaseClassifier.evaluate(
          slowRecoverySamples,
          maxRecoveryWindowMs: 250,
        );
        expect(slowReport.unrecoveredStallDetected, isTrue);
        expect(slowReport.passed, isFalse);
        expect(
          slowReport.bucketFor(I023PulseLifecyclePhase.seek).maxRecoveryMs,
          equals(400),
        );
      },
    );

    test(
      'T3: negative fail-closed matrix rejects forged honesty flags, '
      'non-monotonic timestamps, regressed counts, and empty input',
      () {
        expect(
          () => I023PulseUnderrunPhaseClassifier.evaluate(const []),
          throwsArgumentError,
        );
        expect(
          () => I023PulseUnderrunPhaseClassifier.evaluate(
            const [
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 0,
                underflowCount: 0,
                presentedFrames: 0,
                clockSource: 'interpolated-fake',
              ),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => I023PulseUnderrunPhaseClassifier.evaluate(
            const [
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 0,
                underflowCount: 0,
                presentedFrames: 0,
                physicalPresentationVerified: true,
              ),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => I023PulseUnderrunPhaseClassifier.evaluate(
            const [
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 100,
                underflowCount: 0,
                presentedFrames: 0,
              ),
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 90,
                underflowCount: 0,
                presentedFrames: 1024,
              ),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => I023PulseUnderrunPhaseClassifier.evaluate(
            const [
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 100,
                underflowCount: 2,
                presentedFrames: 0,
              ),
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 200,
                underflowCount: 1,
                presentedFrames: 1024,
              ),
            ],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
