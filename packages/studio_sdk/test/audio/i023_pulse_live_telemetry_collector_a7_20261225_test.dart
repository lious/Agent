import 'dart:io';

import 'package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart';
import 'package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';
import 'package:test/test.dart';

Map<String, Object?> _validPulseJson({
  int presentedSample = 960,
  int underruns = 0,
  String clockSource = 'pulse-service-noninterpolated',
  String pumpPolicy = 'pulse-event-poll-max2000us',
  Object? physicalPresentationVerified,
}) {
  return <String, Object?>{
    'clockSource': clockSource,
    'pumpPolicy': pumpPolicy,
    'presentedSample': presentedSample,
    'underruns': underruns,
    'epoch': 1,
    'state': 'playing',
    'clockValid': true,
    'resumeRebuilt': false,
    'discontinuity': false,
    'maxWorkerLoopGapUsec': 1200,
    'uncorkPrebufferTargetFrames': 1920,
    'submittedAtUncorkFrames': 1920,
    'uncorkPrefillElapsedUsec': 600,
    'physicalPresentationVerified': ?physicalPresentationVerified,
  };
}

void main() {
  group('Slice A7: I023PulseLiveTelemetryCollector', () {
    test('T1: ingests valid Pulse JSON across lifecycle phases and feeds I-023 evaluators with honesty locks', () {
      final collector = I023PulseLiveTelemetryCollector();

      for (var runIdx = 1; runIdx <= 5; runIdx++) {
        final phases = <(I023PulseLifecyclePhase, int, int, int)>[
          (I023PulseLifecyclePhase.startup, 0, 960, 0),
          (I023PulseLifecyclePhase.steadyState, 20, 1920, 0),
          (I023PulseLifecyclePhase.seek, 40, 2880, 0),
          (I023PulseLifecyclePhase.resume, 60, 3840, 0),
          (I023PulseLifecyclePhase.deviceRebind, 80, 4800, 0),
        ];
        for (final (phase, ts, frames, underruns) in phases) {
          final result = collector.ingestPulseStatusJson(
            _validPulseJson(presentedSample: frames, underruns: underruns),
            phase: phase,
            timestampMs: ts,
          );
          expect(result.accepted, isTrue);
          expect(result.rejectionCode, isNull);
          expect(result.sample, isNotNull);
          expect(result.sample!.clockSource, 'pulse-service-noninterpolated');
          expect(result.sample!.physicalPresentationVerified, isFalse);
        }
        final run = collector.finalizeCurrentRun(runId: 'run-$runIdx');
        expect(run, isNotNull);
        expect(run!.samples.length, 5);
        expect(collector.activeSamples, isEmpty);
      }

      expect(collector.completedRuns.length, 5);
      expect(collector.rejectedSnapshotCount, 0);
      expect(collector.lastRejectionCode, isNull);

      // Honesty invariants permanently locked.
      expect(collector.i023Closed, isFalse);
      expect(collector.canCloseI023, isFalse);
      expect(collector.singleRunPassIsSufficient, isFalse);
      expect(collector.verifiedOnLinuxNullSinkOnly, isTrue);
      expect(collector.provesPhysicalHardwareFix, isFalse);

      // End-to-end feed into pure-Dart I-023 evaluators.
      final phaseReport = I023PulseUnderrunPhaseClassifier.evaluate(
        collector.completedRuns.first.samples,
      );
      expect(phaseReport.passed, isTrue);
      expect(phaseReport.i023Closed, isFalse);
      expect(phaseReport.physicalPresentationVerified, isFalse);

      final soakReport = I023PulseMultiRunSoakEvaluator.evaluate(
        collector.completedRuns,
      );
      expect(soakReport.soakGatePassed, isTrue);
      expect(soakReport.i023Closed, isFalse);
      expect(soakReport.singleRunPassIsSufficient, isFalse);
      expect(soakReport.verifiedOnLinuxNullSinkOnly, isTrue);

      final closureReport = I023PulseClosureEvidenceGate.evaluate(
        soakReport: soakReport,
      );
      expect(closureReport.canCloseI023, isFalse);
      expect(closureReport.i023Closed, isFalse);
      expect(closureReport.physicalPresentationVerified, isFalse);
      expect(closureReport.provesPhysicalHardwareFix, isFalse);
    });

    test('T2: fail-closed rejects invalid snapshots, empty runs, and out-of-range constructor bounds', () {
      expect(
        () => I023PulseLiveTelemetryCollector(maxActiveSamples: 0),
        throwsArgumentError,
      );
      expect(
        () => I023PulseLiveTelemetryCollector(maxActiveSamples: 1025),
        throwsArgumentError,
      );
      expect(
        () => I023PulseLiveTelemetryCollector(maxCompletedRuns: 0),
        throwsArgumentError,
      );
      expect(
        () => I023PulseLiveTelemetryCollector(maxCompletedRuns: 129),
        throwsArgumentError,
      );

      final collector = I023PulseLiveTelemetryCollector();

      // Empty finalize returns null fail-closed.
      expect(collector.finalizeCurrentRun(runId: 'empty-run'), isNull);

      // Bad clockSource.
      final badClock = collector.ingestPulseStatusJson(
        _validPulseJson(clockSource: 'interpolated-wall-clock'),
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
      );
      expect(badClock.accepted, isFalse);
      expect(badClock.rejectionCode, 'INVALID_CLOCK_SOURCE');

      // Non-official pumpPolicy bypass (iterate + sleep).
      final badPump = collector.ingestPulseStatusJson(
        _validPulseJson(pumpPolicy: 'iterate-sleep'),
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
      );
      expect(badPump.accepted, isFalse);
      expect(badPump.rejectionCode, 'INVALID_PUMP_POLICY');

      // Negative presentedSample.
      final badFrames = collector.ingestPulseStatusJson(
        _validPulseJson(presentedSample: -1),
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
      );
      expect(badFrames.accepted, isFalse);
      expect(badFrames.rejectionCode, 'INVALID_PRESENTED_SAMPLE');

      // Negative underruns.
      final badUnderruns = collector.ingestPulseStatusJson(
        _validPulseJson(underruns: -2),
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
      );
      expect(badUnderruns.accepted, isFalse);
      expect(badUnderruns.rejectionCode, 'INVALID_UNDERFLOW_COUNT');

      // Forged physicalPresentationVerified: true.
      final forgedPhysical = collector.ingestPulseStatusJson(
        _validPulseJson(physicalPresentationVerified: true),
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 0,
      );
      expect(forgedPhysical.accepted, isFalse);
      expect(forgedPhysical.rejectionCode, 'PHYSICAL_PRESENTATION_UNVERIFIED');

      // Seed one valid sample at ts=100, then test non-monotonic timestamp.
      final valid = collector.ingestPulseStatusJson(
        _validPulseJson(),
        phase: I023PulseLifecyclePhase.startup,
        timestampMs: 100,
      );
      expect(valid.accepted, isTrue);

      final backwardTs = collector.ingestPulseStatusJson(
        _validPulseJson(presentedSample: 1920),
        phase: I023PulseLifecyclePhase.steadyState,
        timestampMs: 99,
      );
      expect(backwardTs.accepted, isFalse);
      expect(backwardTs.rejectionCode, 'NON_MONOTONIC_TIMESTAMP');

      expect(collector.activeSamples.length, 1);
      expect(collector.rejectedSnapshotCount, 6);
      expect(collector.lastRejectionCode, 'NON_MONOTONIC_TIMESTAMP');

      // Blank runId fails closed without clearing active samples.
      expect(collector.finalizeCurrentRun(runId: '   '), isNull);
      expect(collector.activeSamples.length, 1);
    });

    test('T3: enforces bounded FIFO eviction for active samples and completed runs, and reset clears state', () {
      final collector = I023PulseLiveTelemetryCollector(
        maxActiveSamples: 3,
        maxCompletedRuns: 2,
      );

      for (var i = 0; i < 5; i++) {
        final res = collector.ingestPulseStatusJson(
          _validPulseJson(presentedSample: (i + 1) * 480),
          phase: I023PulseLifecyclePhase.steadyState,
          timestampMs: i * 10,
        );
        expect(res.accepted, isTrue);
      }
      expect(collector.activeSamples.length, 3);
      expect(
        collector.activeSamples.map((s) => s.timestampMs).toList(),
        [20, 30, 40],
      );

      for (var r = 1; r <= 3; r++) {
        if (collector.activeSamples.isEmpty) {
          collector.ingestPulseStatusJson(
            _validPulseJson(presentedSample: r * 480),
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 0,
          );
        }
        expect(collector.finalizeCurrentRun(runId: 'run-$r'), isNotNull);
      }
      expect(collector.completedRuns.length, 2);
      expect(
        collector.completedRuns.map((r) => r.runId).toList(),
        ['run-2', 'run-3'],
      );

      collector.reset();
      expect(collector.activeSamples, isEmpty);
      expect(collector.completedRuns, isEmpty);
      expect(collector.rejectedSnapshotCount, 0);
      expect(collector.lastRejectionCode, isNull);
    });

    test('T4: pure-Dart Web-safe static guard on collector source', () {
      final file = File(
        'lib/src/audio/i023_pulse_live_telemetry_collector.dart',
      );
      expect(file.existsSync(), isTrue);
      final source = file.readAsStringSync();
      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(
          source.contains(forbidden),
          isFalse,
          reason: 'Collector must stay 100% pure-Dart Web-safe: found $forbidden',
        );
      }
    });
  });
}
