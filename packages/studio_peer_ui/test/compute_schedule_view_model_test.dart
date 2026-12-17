import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

void main() {
  group('ComputeSessionScheduleSnapshot (XD10 read-only view model)', () {
    test('reports peerOffload when remote worker is connected and keeps directRtcAvailable false', () {
      final snapshot = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-xd10-1',
        localRole: ComputeSessionRole.coordinator,
        connectedPeerCount: 2,
        availableRemoteWorkerCount: 1,
        jobs: const [
          ComputeScheduledJobView(jobId: 'j1', state: ComputeJobState.queued),
          ComputeScheduledJobView(
            jobId: 'j2',
            state: ComputeJobState.running,
            assignedPeerId: 'peer-mac-1',
            lane: 'peerCpu',
          ),
          ComputeScheduledJobView(
            jobId: 'j3',
            state: ComputeJobState.completed,
            assignedPeerId: 'peer-mac-1',
          ),
          ComputeScheduledJobView(
            jobId: 'j4',
            state: ComputeJobState.cancelled,
          ),
        ],
      );

      expect(snapshot.sessionId, 'sess-xd10-1');
      expect(snapshot.localRole, ComputeSessionRole.coordinator);
      expect(snapshot.connectedPeerCount, 2);
      expect(snapshot.availableRemoteWorkerCount, 1);
      expect(snapshot.directRtcAvailable, isFalse);
      expect(
        snapshot.directRtcPolicyReason,
        ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
      );
      expect(snapshot.executionMode, ComputeExecutionMode.peerOffload);
      expect(snapshot.isPeerOffload, isTrue);
      expect(snapshot.isLocalFallback, isFalse);
      expect(snapshot.fallbackReason, isNull);
      expect(snapshot.queuedJobs, 1);
      expect(snapshot.runningJobs, 1);
      expect(snapshot.completedJobs, 1);
      expect(snapshot.cancelledJobs, 1);
      expect(snapshot.totalJobs, 4);
      expect(snapshot.toJson()['directRtcAvailable'], isFalse);
    });

    test('falls back honestly to localFallback when all peers are offline', () {
      final snapshot = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-xd10-offline',
        localRole: ComputeSessionRole.coordinator,
        connectedPeerCount: 0,
        jobs: const [
          ComputeScheduledJobView(jobId: 'j1', state: ComputeJobState.running),
          ComputeScheduledJobView(
            jobId: 'j2',
            state: ComputeJobState.completed,
          ),
        ],
      );

      expect(snapshot.directRtcAvailable, isFalse);
      expect(snapshot.executionMode, ComputeExecutionMode.localFallback);
      expect(snapshot.isLocalFallback, isTrue);
      expect(snapshot.fallbackReason, contains('No peer devices connected'));
      expect(snapshot.runningJobs, 1);
      expect(snapshot.completedJobs, 1);
      expect(snapshot.totalJobs, 2);
    });

    test('falls back honestly to localFallback when peers are connected but no remote worker is available', () {
      final snapshot = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-xd10-no-worker',
        localRole: ComputeSessionRole.coordinator,
        connectedPeerCount: 2,
        availableRemoteWorkerCount: 0,
        jobs: const [
          ComputeScheduledJobView(
            jobId: 'j1',
            state: ComputeJobState.cancelled,
          ),
          ComputeScheduledJobView(
            jobId: 'j2',
            state: ComputeJobState.cancelled,
          ),
        ],
      );

      expect(snapshot.directRtcAvailable, isFalse);
      expect(snapshot.executionMode, ComputeExecutionMode.localFallback);
      expect(snapshot.fallbackReason, contains('No remote worker available'));
      expect(snapshot.cancelledJobs, 2);
      expect(snapshot.totalJobs, 2);
    });

    test('standalone role always uses localFallback and clamps negative/excess counts safely', () {
      final snapshot = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-xd10-standalone',
        localRole: ComputeSessionRole.standalone,
        connectedPeerCount: -3,
        availableRemoteWorkerCount: 5,
        jobs: const [],
      );

      expect(snapshot.directRtcAvailable, isFalse);
      expect(snapshot.connectedPeerCount, 0);
      expect(snapshot.availableRemoteWorkerCount, 0);
      expect(snapshot.executionMode, ComputeExecutionMode.localFallback);
      expect(snapshot.fallbackReason, contains('standalone'));
      expect(snapshot.totalJobs, 0);
    });
  });
}
