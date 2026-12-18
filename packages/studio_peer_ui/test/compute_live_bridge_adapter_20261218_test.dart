import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_ui/compute_live_bridge_adapter.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

void main() {
  group('computeScheduleSnapshotFromLiveJson & parseComputeLiveJobs', () {
    test('projects standalone initial live JSON without loss', () {
      final liveJson = <String, Object?>{
        'sessionId': 'sess-standalone-1',
        'localRole': 'standalone',
        'connectedPeerCount': 0,
        'availableRemoteWorkerCount': 0,
        'directRtcAvailable': false,
        'directRtcPolicyReason':
            ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
        'queuedJobs': 1,
        'runningJobs': 0,
        'completedJobs': 0,
        'cancelledJobs': 0,
        'totalJobs': 1,
        'executionMode': 'localFallback',
        'fallbackReason':
            'Session is running in standalone mode; executing locally.',
        'jobs': <Map<String, Object?>>[
          <String, Object?>{
            'jobId': 'node-a',
            'state': 'queued',
            'rawHarnessStatus': 'pending',
            'assignedPeerId': null,
            'lane': 'localCpu',
          },
        ],
      };

      final snapshot = computeScheduleSnapshotFromLiveJson(liveJson);

      expect(snapshot.sessionId, 'sess-standalone-1');
      expect(snapshot.localRole, ComputeSessionRole.standalone);
      expect(snapshot.connectedPeerCount, 0);
      expect(snapshot.availableRemoteWorkerCount, 0);
      expect(snapshot.directRtcAvailable, isFalse);
      expect(snapshot.queuedJobs, 1);
      expect(snapshot.runningJobs, 0);
      expect(snapshot.completedJobs, 0);
      expect(snapshot.cancelledJobs, 0);
      expect(snapshot.totalJobs, 1);
      expect(snapshot.executionMode, ComputeExecutionMode.localFallback);
      expect(snapshot.isLocalFallback, isTrue);
      expect(
        snapshot.fallbackReason,
        'Session is running in standalone mode; executing locally.',
      );
    });

    test('projects runLocalNodeAndRefresh live JSON with completed local job', () {
      final liveJson = <String, Object?>{
        'sessionId': 'sess-local-run-1',
        'localRole': 'standalone',
        'connectedPeerCount': 0,
        'availableRemoteWorkerCount': 0,
        'directRtcAvailable': false,
        'executionMode': 'localFallback',
        'fallbackReason':
            'Session is running in standalone mode; executing locally.',
        'jobs': <Map<String, Object?>>[
          <String, Object?>{
            'jobId': 'node-local-1',
            'state': 'completed',
            'rawHarnessStatus': 'committed',
            'assignedPeerId': null,
            'lane': 'localCpu',
          },
          <String, Object?>{
            'jobId': 'node-local-2',
            'state': 'running',
            'rawHarnessStatus': 'running',
            'assignedPeerId': null,
            'lane': 'localCpu',
          },
        ],
      };

      final jobs = parseComputeLiveJobs(liveJson['jobs']);
      expect(jobs, hasLength(2));
      expect(jobs[0].jobId, 'node-local-1');
      expect(jobs[0].state, ComputeJobState.completed);
      expect(jobs[0].lane, 'localCpu');
      expect(jobs[1].state, ComputeJobState.running);

      final snapshot = computeScheduleSnapshotFromLiveJson(liveJson);
      expect(snapshot.completedJobs, 1);
      expect(snapshot.runningJobs, 1);
      expect(snapshot.totalJobs, 2);
      expect(snapshot.directRtcAvailable, isFalse);
      expect(snapshot.isLocalFallback, isTrue);
    });

    test('projects loopback mTLS peerOffload JSON with assigned peer and lane', () {
      final liveJson = <String, Object?>{
        'sessionId': 'sess-mtls-1',
        'localRole': 'coordinator',
        'connectedPeerCount': 1,
        'availableRemoteWorkerCount': 1,
        'directRtcAvailable': false,
        'executionMode': 'peerOffload',
        'fallbackReason': null,
        'jobs': <Map<String, Object?>>[
          <String, Object?>{
            'jobId': 'node-digest-1',
            'state': 'completed',
            'rawHarnessStatus': 'committed',
            'assignedPeerId': 'peer-worker-1',
            'lane': 'peerOffload',
          },
        ],
      };

      final jobs = parseComputeLiveJobs(liveJson['jobs']);
      expect(jobs, hasLength(1));
      expect(jobs.single.assignedPeerId, 'peer-worker-1');
      expect(jobs.single.lane, 'peerOffload');
      expect(jobs.single.state, ComputeJobState.completed);

      final snapshot = computeScheduleSnapshotFromLiveJson(liveJson);
      expect(snapshot.localRole, ComputeSessionRole.coordinator);
      expect(snapshot.connectedPeerCount, 1);
      expect(snapshot.availableRemoteWorkerCount, 1);
      expect(snapshot.executionMode, ComputeExecutionMode.peerOffload);
      expect(snapshot.isPeerOffload, isTrue);
      expect(snapshot.fallbackReason, isNull);
      expect(snapshot.directRtcAvailable, isFalse);
      expect(snapshot.completedJobs, 1);
    });

    test('projects offline localFallback JSON with custom fallback reason', () {
      final liveJson = <String, Object?>{
        'sessionId': 'sess-offline-1',
        'localRole': 'coordinator',
        'connectedPeerCount': 0,
        'availableRemoteWorkerCount': 0,
        'directRtcAvailable': false,
        'executionMode': 'localFallback',
        'fallbackReason': 'Peer worker-1 went offline; falling back locally.',
        'jobs': <Map<String, Object?>>[
          <String, Object?>{
            'jobId': 'node-cancelled-1',
            'state': 'cancelled',
            'rawHarnessStatus': 'cancelled',
            'assignedPeerId': 'peer-worker-1',
            'lane': 'localCpu',
          },
        ],
      };

      final snapshot = computeScheduleSnapshotFromLiveJson(liveJson);
      expect(snapshot.localRole, ComputeSessionRole.coordinator);
      expect(snapshot.connectedPeerCount, 0);
      expect(snapshot.availableRemoteWorkerCount, 0);
      expect(snapshot.executionMode, ComputeExecutionMode.localFallback);
      expect(snapshot.isLocalFallback, isTrue);
      expect(
        snapshot.fallbackReason,
        'Peer worker-1 went offline; falling back locally.',
      );
      expect(snapshot.cancelledJobs, 1);
      expect(snapshot.directRtcAvailable, isFalse);
    });

    test('rejects forged directRtcAvailable: true with DIRECT_RTC_POLICY_DISABLED', () {
      final forged = <String, Object?>{
        'sessionId': 'sess-forged',
        'localRole': 'coordinator',
        'connectedPeerCount': 1,
        'availableRemoteWorkerCount': 1,
        'directRtcAvailable': true,
        'jobs': <Map<String, Object?>>[],
      };

      expect(
        () => computeScheduleSnapshotFromLiveJson(forged),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'DIRECT_RTC_POLICY_DISABLED',
          ),
        ),
      );
    });

    test('rejects missing sessionId or invalid job state with COMPUTE_LIVE_SNAPSHOT_INVALID', () {
      final missingSession = <String, Object?>{
        'sessionId': '   ',
        'localRole': 'standalone',
        'connectedPeerCount': 0,
        'directRtcAvailable': false,
        'jobs': <Map<String, Object?>>[],
      };

      expect(
        () => computeScheduleSnapshotFromLiveJson(missingSession),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'COMPUTE_LIVE_SNAPSHOT_INVALID',
          ),
        ),
      );

      final invalidJobState = <Object?>[
        <String, Object?>{
          'jobId': 'node-bad',
          'state': 'teleported',
          'lane': 'localCpu',
        },
      ];

      expect(
        () => parseComputeLiveJobs(invalidJobState),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'COMPUTE_LIVE_SNAPSHOT_INVALID',
          ),
        ),
      );

      expect(
        () => parseComputeLiveJobs('not-a-list'),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'COMPUTE_LIVE_SNAPSHOT_INVALID',
          ),
        ),
      );
    });
  });
}
