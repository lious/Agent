import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_ui/compute_live_session_health_tracker.dart';
import 'package:studio_peer_ui/compute_live_stream_consumer.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

ComputeSessionScheduleSnapshot _snapshot({
  required String sessionId,
  required int connectedPeers,
  required int remoteWorkers,
  int running = 0,
  int completed = 0,
  String? customFallbackReason,
}) {
  final jobs = <ComputeScheduledJobView>[
    for (var i = 0; i < running; i++)
      ComputeScheduledJobView(
        jobId: 'run-$i',
        state: ComputeJobState.running,
        assignedPeerId: remoteWorkers > 0 ? 'peer-1' : null,
      ),
    for (var i = 0; i < completed; i++)
      ComputeScheduledJobView(
        jobId: 'done-$i',
        state: ComputeJobState.completed,
      ),
  ];
  return ComputeSessionScheduleSnapshot.fromJobs(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    connectedPeerCount: connectedPeers,
    availableRemoteWorkerCount: remoteWorkers,
    jobs: jobs,
    customFallbackReason: customFallbackReason,
  );
}

Map<String, Object?> _liveJson({
  required String sessionId,
  required int connectedPeers,
  required int remoteWorkers,
  bool directRtcAvailable = false,
  String? fallbackReason,
}) {
  return <String, Object?>{
    'sessionId': sessionId,
    'localRole': 'coordinator',
    'connectedPeerCount': connectedPeers,
    'availableRemoteWorkerCount': remoteWorkers,
    'directRtcAvailable': directRtcAvailable,
    'fallbackReason': fallbackReason,
    'jobs': const <Map<String, Object?>>[],
  };
}

void main() {
  group('Batch 12: ComputeLiveSessionHealthTracker', () {
    test(
      'T1: tracks initial snapshot, peerOffload <-> localFallback failovers, peerCountChanged, and sessionSwitched',
      () async {
        final tracker = ComputeLiveSessionHealthTracker();
        addTearDown(tracker.close);

        expect(
          tracker.currentReport.healthStatus,
          ComputeSessionHealthStatus.awaitingSnapshot,
        );
        expect(tracker.currentReport.directRtcAvailable, isFalse);
        expect(tracker.currentReport.totalAcceptedSnapshots, 0);

        final emitted = <ComputeLiveSessionHealthReport>[];
        final sub = tracker.reports.listen(emitted.add);
        addTearDown(sub.cancel);

        // 1. Initial snapshot in peerOffload -> no mode transition yet
        tracker.recordSnapshot(
          _snapshot(
            sessionId: 'sess-a',
            connectedPeers: 2,
            remoteWorkers: 2,
            running: 1,
          ),
        );
        expect(
          tracker.currentReport.healthStatus,
          ComputeSessionHealthStatus.peerOffloadActive,
        );
        expect(tracker.currentReport.peerOffloadTransitionCount, 0);
        expect(tracker.currentReport.localFallbackTransitionCount, 0);
        expect(tracker.currentReport.recentTransitions, hasLength(1));
        expect(
          tracker.currentReport.recentTransitions.last.kind,
          ComputeScheduleTransitionKind.initialSnapshot,
        );

        // 2. Job count change only -> updates snapshot count, no noisy transition
        tracker.recordSnapshot(
          _snapshot(
            sessionId: 'sess-a',
            connectedPeers: 2,
            remoteWorkers: 2,
            running: 0,
            completed: 1,
          ),
        );
        expect(tracker.currentReport.totalAcceptedSnapshots, 2);
        expect(tracker.currentReport.recentTransitions, hasLength(1));

        // 3. Peer count changes while staying in peerOffload -> peerCountChanged
        tracker.recordSnapshot(
          _snapshot(
            sessionId: 'sess-a',
            connectedPeers: 1,
            remoteWorkers: 1,
            running: 1,
          ),
        );
        expect(tracker.currentReport.recentTransitions, hasLength(2));
        expect(
          tracker.currentReport.recentTransitions.last.kind,
          ComputeScheduleTransitionKind.peerCountChanged,
        );
        expect(tracker.currentReport.connectedPeerCount, 1);

        // 4. Failover to localFallback -> modeChanged
        tracker.recordSnapshot(
          _snapshot(
            sessionId: 'sess-a',
            connectedPeers: 0,
            remoteWorkers: 0,
            customFallbackReason: 'DIRECT_UNREACHABLE',
          ),
        );
        expect(
          tracker.currentReport.healthStatus,
          ComputeSessionHealthStatus.localFallbackActive,
        );
        expect(tracker.currentReport.localFallbackTransitionCount, 1);
        expect(tracker.currentReport.peerOffloadTransitionCount, 0);
        expect(
          tracker.currentReport.recentTransitions.last.kind,
          ComputeScheduleTransitionKind.modeChanged,
        );
        expect(
          tracker.currentReport.recentTransitions.last.fromMode,
          ComputeExecutionMode.peerOffload,
        );
        expect(
          tracker.currentReport.recentTransitions.last.toMode,
          ComputeExecutionMode.localFallback,
        );

        // 5. Recovery back to peerOffload -> modeChanged
        tracker.recordSnapshot(
          _snapshot(
            sessionId: 'sess-a',
            connectedPeers: 1,
            remoteWorkers: 1,
            running: 1,
          ),
        );
        expect(
          tracker.currentReport.healthStatus,
          ComputeSessionHealthStatus.peerOffloadActive,
        );
        expect(tracker.currentReport.peerOffloadTransitionCount, 1);
        expect(tracker.currentReport.localFallbackTransitionCount, 1);

        // 6. Session switch -> sessionSwitched + mode change counted
        tracker.recordSnapshot(
          _snapshot(
            sessionId: 'sess-b',
            connectedPeers: 0,
            remoteWorkers: 0,
          ),
        );
        expect(tracker.currentReport.sessionId, 'sess-b');
        expect(
          tracker.currentReport.recentTransitions.last.kind,
          ComputeScheduleTransitionKind.sessionSwitched,
        );
        expect(tracker.currentReport.localFallbackTransitionCount, 2);

        await Future<void>.delayed(Duration.zero);
        expect(emitted, hasLength(6));
      },
    );

    test(
      'T2: integrates with ComputeLiveStreamConsumer, isolates forged directRtcAvailable: true without polluting mode',
      () async {
        final consumer = ComputeLiveStreamConsumer();
        addTearDown(consumer.close);

        // Seed initial snapshot BEFORE constructing tracker to verify constructor capture
        expect(
          consumer.ingestRawJson(
            _liveJson(sessionId: 'sess-rtc', connectedPeers: 1, remoteWorkers: 1),
          ),
          isTrue,
        );

        final tracker = ComputeLiveSessionHealthTracker(consumer: consumer);
        addTearDown(tracker.close);

        expect(tracker.currentReport.sessionId, 'sess-rtc');
        expect(
          tracker.currentReport.healthStatus,
          ComputeSessionHealthStatus.peerOffloadActive,
        );
        expect(tracker.currentReport.totalAcceptedSnapshots, 1);

        // Forged directRtcAvailable: true -> rejected with DIRECT_RTC_POLICY_DISABLED
        expect(
          consumer.ingestRawJson(
            _liveJson(
              sessionId: 'sess-rtc',
              connectedPeers: 1,
              remoteWorkers: 1,
              directRtcAvailable: true,
            ),
          ),
          isFalse,
        );
        // Malformed frame -> rejected with generic code
        expect(
          consumer.ingestRawJson(<String, Object?>{'sessionId': ''}),
          isFalse,
        );
        await Future<void>.delayed(Duration.zero);

        final report = tracker.currentReport;
        expect(report.directRtcAvailable, isFalse);
        expect(report.directRtcPolicyViolationCount, 1);
        expect(report.totalRejectedFrames, 2);
        expect(
          report.healthStatus,
          ComputeSessionHealthStatus.degradedPolicyViolations,
        );
        expect(report.currentMode, ComputeExecutionMode.peerOffload);
        expect(report.connectedPeerCount, 1);
        expect(report.lastRejectedErrorCode, isNotNull);

        // Subsequent valid frame does not erase directRtcPolicyViolationCount audit
        expect(
          consumer.ingestRawJson(
            _liveJson(
              sessionId: 'sess-rtc',
              connectedPeers: 0,
              remoteWorkers: 0,
              fallbackReason: 'peer offline',
            ),
          ),
          isTrue,
        );
        await Future<void>.delayed(Duration.zero);

        expect(tracker.currentReport.directRtcPolicyViolationCount, 1);
        expect(
          tracker.currentReport.healthStatus,
          ComputeSessionHealthStatus.degradedPolicyViolations,
        );
        expect(
          tracker.currentReport.currentMode,
          ComputeExecutionMode.localFallback,
        );
        expect(tracker.currentReport.localFallbackTransitionCount, 1);
      },
    );

    test(
      'T3: enforces maxTransitions > 0 fail-closed, FIFO ring buffer eviction, and deterministic toJson()',
      () async {
        expect(
          () => ComputeLiveSessionHealthTracker(maxTransitions: 0),
          throwsArgumentError,
        );
        expect(
          () => ComputeLiveSessionHealthTracker(maxTransitions: -3),
          throwsArgumentError,
        );

        final tracker = ComputeLiveSessionHealthTracker(maxTransitions: 3);
        addTearDown(tracker.close);

        // Emit 5 distinct transition events (sequences 1..5)
        tracker.recordSnapshot(
          _snapshot(sessionId: 's1', connectedPeers: 1, remoteWorkers: 1),
        ); // seq 1: initialSnapshot
        tracker.recordSnapshot(
          _snapshot(sessionId: 's1', connectedPeers: 0, remoteWorkers: 0),
        ); // seq 2: modeChanged
        tracker.recordSnapshot(
          _snapshot(sessionId: 's1', connectedPeers: 1, remoteWorkers: 1),
        ); // seq 3: modeChanged
        tracker.recordError(
          const StudioException('DIRECT_RTC_POLICY_DISABLED', 'forged'),
        ); // seq 4: frameRejected
        tracker.recordSnapshot(
          _snapshot(sessionId: 's2', connectedPeers: 0, remoteWorkers: 0),
        ); // seq 5: sessionSwitched

        final transitions = tracker.currentReport.recentTransitions;
        expect(transitions.map((e) => e.sequence).toList(), <int>[3, 4, 5]);

        final json1 = jsonEncode(tracker.currentReport.toJson());
        final json2 = jsonEncode(tracker.currentReport.toJson());
        expect(json1, json2);
        final decoded = jsonDecode(json1) as Map<String, Object?>;
        expect(decoded['schema'], 'studio.computeLiveHealth.v1');
        expect(decoded['directRtcAvailable'], isFalse);
        expect(decoded['directRtcPolicyViolationCount'], 1);
      },
    );

    test(
      'T4: close() is idempotent, ignores post-close events, and never closes external consumer',
      () async {
        final consumer = ComputeLiveStreamConsumer();
        addTearDown(consumer.close);

        final tracker = ComputeLiveSessionHealthTracker(consumer: consumer);
        await tracker.close();
        await tracker.close(); // idempotent

        expect(tracker.isClosed, isTrue);
        expect(consumer.isClosed, isFalse);

        // External consumer still works normally after tracker closes
        expect(
          consumer.ingestRawJson(
            _liveJson(sessionId: 'sess-after', connectedPeers: 1, remoteWorkers: 1),
          ),
          isTrue,
        );
        tracker.recordSnapshot(
          _snapshot(sessionId: 'sess-ignored', connectedPeers: 1, remoteWorkers: 1),
        );
        tracker.recordError(
          const StudioException('DIRECT_RTC_POLICY_DISABLED', 'ignored'),
        );
        await Future<void>.delayed(Duration.zero);

        expect(tracker.currentReport.totalAcceptedSnapshots, 0);
        expect(tracker.currentReport.totalRejectedFrames, 0);
        expect(consumer.acceptedEventCount, 1);
      },
    );
  });
}
