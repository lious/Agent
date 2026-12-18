import 'dart:async';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_ui/compute_live_stream_consumer.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _sampleLiveJson({
  String sessionId = 'session-batch10',
  String localRole = 'coordinator',
  int connectedPeerCount = 1,
  int availableRemoteWorkerCount = 1,
  Object? directRtcAvailable = false,
  String? fallbackReason,
  List<Map<String, Object?>> jobs = const <Map<String, Object?>>[],
}) {
  return <String, Object?>{
    'sessionId': sessionId,
    'localRole': localRole,
    'connectedPeerCount': connectedPeerCount,
    'availableRemoteWorkerCount': availableRemoteWorkerCount,
    'directRtcAvailable': directRtcAvailable,
    'fallbackReason': fallbackReason,
    'jobs': jobs,
  };
}

void main() {
  test(
    'T1: consumes valid live JSON stream across standalone, peerOffload, job states, and localFallback',
    () async {
      final upstream = StreamController<Map<String, Object?>>.broadcast();
      final consumer = ComputeLiveStreamConsumer(source: upstream.stream);
      final received = <ComputeSessionScheduleSnapshot>[];
      final sub = consumer.snapshots.listen(received.add);

      upstream.add(
        _sampleLiveJson(
          localRole: 'standalone',
          connectedPeerCount: 0,
          availableRemoteWorkerCount: 0,
          fallbackReason: 'Standalone local execution',
        ),
      );
      upstream.add(
        _sampleLiveJson(
          localRole: 'coordinator',
          connectedPeerCount: 1,
          availableRemoteWorkerCount: 1,
          jobs: <Map<String, Object?>>[
            <String, Object?>{
              'jobId': 'node-a',
              'state': 'running',
              'assignedPeerId': 'peer-1',
              'lane': 'peerOffload',
            },
          ],
        ),
      );
      upstream.add(
        _sampleLiveJson(
          localRole: 'coordinator',
          connectedPeerCount: 1,
          availableRemoteWorkerCount: 1,
          jobs: <Map<String, Object?>>[
            <String, Object?>{
              'jobId': 'node-a',
              'state': 'completed',
              'assignedPeerId': 'peer-1',
              'lane': 'peerOffload',
            },
          ],
        ),
      );
      upstream.add(
        _sampleLiveJson(
          localRole: 'coordinator',
          connectedPeerCount: 0,
          availableRemoteWorkerCount: 0,
          fallbackReason: 'No peer devices connected; falling back to local execution.',
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(received, hasLength(4));
      expect(received[0].executionMode, ComputeExecutionMode.localFallback);
      expect(received[1].executionMode, ComputeExecutionMode.peerOffload);
      expect(received[1].runningJobs, 1);
      expect(received[2].completedJobs, 1);
      expect(received[3].executionMode, ComputeExecutionMode.localFallback);
      expect(consumer.currentSnapshot?.sessionId, 'session-batch10');
      expect(consumer.acceptedEventCount, 4);
      expect(consumer.rejectedEventCount, 0);
      expect(consumer.lastError, isNull);

      await sub.cancel();
      await consumer.close();
      await upstream.close();
    },
  );

  test(
    'T2: isolates forged directRtcAvailable=true and malformed frames without polluting currentSnapshot, then recovers on next valid event',
    () async {
      final upstream = StreamController<Map<String, Object?>>.broadcast();
      final consumer = ComputeLiveStreamConsumer(source: upstream.stream);
      final received = <ComputeSessionScheduleSnapshot>[];
      final errors = <StudioException>[];
      final sub = consumer.snapshots.listen(received.add);
      final errSub = consumer.errors.listen(errors.add);

      // 1. Initial valid snapshot
      expect(consumer.ingestRawJson(_sampleLiveJson(sessionId: 'sess-ok')), isTrue);
      expect(consumer.currentSnapshot?.sessionId, 'sess-ok');
      expect(consumer.acceptedEventCount, 1);

      // 2. Forged directRtcAvailable: true -> DIRECT_RTC_POLICY_DISABLED
      upstream.add(_sampleLiveJson(sessionId: 'sess-forged', directRtcAvailable: true));
      // 3. Malformed missing sessionId -> COMPUTE_LIVE_SNAPSHOT_INVALID
      upstream.add(<String, Object?>{'localRole': 'coordinator', 'connectedPeerCount': 0, 'jobs': <Object?>[]});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(consumer.currentSnapshot?.sessionId, 'sess-ok');
      expect(consumer.acceptedEventCount, 1);
      expect(consumer.rejectedEventCount, 2);
      expect(errors.map((e) => e.code).toList(), <String>[
        'DIRECT_RTC_POLICY_DISABLED',
        'COMPUTE_LIVE_SNAPSHOT_INVALID',
      ]);
      expect(consumer.lastError?.code, 'COMPUTE_LIVE_SNAPSHOT_INVALID');

      // 4. Subsequent valid frame clears lastError and updates currentSnapshot
      upstream.add(_sampleLiveJson(sessionId: 'sess-recovered'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(consumer.currentSnapshot?.sessionId, 'sess-recovered');
      expect(consumer.acceptedEventCount, 2);
      expect(consumer.rejectedEventCount, 2);
      expect(consumer.lastError, isNull);
      expect(received.map((s) => s.sessionId).toList(), <String>[
        'sess-ok',
        'sess-recovered',
      ]);

      await sub.cancel();
      await errSub.cancel();
      await consumer.close();
      await upstream.close();
    },
  );

  test(
    'T3: close() is idempotent and suppresses subsequent upstream or direct events',
    () async {
      final upstream = StreamController<Map<String, Object?>>.broadcast();
      final consumer = ComputeLiveStreamConsumer(source: upstream.stream);
      final received = <ComputeSessionScheduleSnapshot>[];
      final sub = consumer.snapshots.listen(received.add);

      expect(consumer.ingestRawJson(_sampleLiveJson(sessionId: 'before-close')), isTrue);
      await consumer.close();
      await consumer.close();

      expect(consumer.isClosed, isTrue);
      expect(consumer.ingestRawJson(_sampleLiveJson(sessionId: 'after-close-direct')), isFalse);
      upstream.add(_sampleLiveJson(sessionId: 'after-close-upstream'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(consumer.acceptedEventCount, 1);
      expect(consumer.rejectedEventCount, 0);
      expect(consumer.currentSnapshot?.sessionId, 'before-close');
      expect(received, hasLength(1));

      await sub.cancel();
      await upstream.close();
    },
  );
}
