/// Pure-Dart, zero-platform-dependency fail-closed adapter from
/// `studio_peer_io.ComputeLiveScheduleSnapshot.toJson()` payloads to
/// `studio_peer_ui.ComputeSessionScheduleSnapshot`.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and any forged
/// `directRtcAvailable == true` payload is rejected with
/// `StudioException('DIRECT_RTC_POLICY_DISABLED')`.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'compute_schedule_view_model.dart';

/// Parses and validates the live `jobs` list emitted by
/// `ComputeLiveScheduleSnapshot.toJson()`.
///
/// Fails closed with `StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID')` if
/// [rawJobs] is not a list or any entry has a missing `jobId`, unknown `state`,
/// non-string `assignedPeerId`, or unsupported `lane`.
List<ComputeScheduledJobView> parseComputeLiveJobs(Object? rawJobs) {
  if (rawJobs is! List) {
    throw const StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID', 'jobs');
  }

  final parsed = <ComputeScheduledJobView>[];
  for (var i = 0; i < rawJobs.length; i++) {
    final entry = rawJobs[i];
    if (entry is! Map) {
      throw StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID', 'jobs[$i]');
    }

    final rawJobId = entry['jobId'];
    if (rawJobId is! String || rawJobId.trim().isEmpty) {
      throw StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID', 'jobs[$i].jobId');
    }

    final state = _parseJobState(entry['state'], 'jobs[$i].state');

    final rawPeerId = entry['assignedPeerId'];
    final String? assignedPeerId;
    if (rawPeerId == null) {
      assignedPeerId = null;
    } else if (rawPeerId is String) {
      assignedPeerId = rawPeerId;
    } else {
      throw StudioException(
        'COMPUTE_LIVE_SNAPSHOT_INVALID',
        'jobs[$i].assignedPeerId',
      );
    }

    final rawLane = entry['lane'];
    final String lane;
    if (rawLane == null) {
      lane = 'localCpu';
    } else if (rawLane == 'localCpu' || rawLane == 'peerOffload') {
      lane = rawLane as String;
    } else {
      throw StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID', 'jobs[$i].lane');
    }

    parsed.add(
      ComputeScheduledJobView(
        jobId: rawJobId.trim(),
        state: state,
        assignedPeerId: assignedPeerId,
        lane: lane,
      ),
    );
  }
  return List<ComputeScheduledJobView>.unmodifiable(parsed);
}

/// Projects a `ComputeLiveScheduleSnapshot.toJson()` map into an immutable
/// [ComputeSessionScheduleSnapshot] without importing `studio_peer_io` or
/// host I/O libraries.
ComputeSessionScheduleSnapshot computeScheduleSnapshotFromLiveJson(
  Map<String, Object?> liveJson,
) {
  final rawSessionId = liveJson['sessionId'];
  if (rawSessionId is! String || rawSessionId.trim().isEmpty) {
    throw const StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID', 'sessionId');
  }

  final rawDirectRtc = liveJson['directRtcAvailable'];
  if (rawDirectRtc == true) {
    throw const StudioException(
      'DIRECT_RTC_POLICY_DISABLED',
      'directRtcAvailable',
    );
  }
  if (rawDirectRtc != null && rawDirectRtc is! bool) {
    throw const StudioException(
      'COMPUTE_LIVE_SNAPSHOT_INVALID',
      'directRtcAvailable',
    );
  }

  final localRole = _parseSessionRole(liveJson['localRole']);

  final rawConnectedPeers = liveJson['connectedPeerCount'];
  if (rawConnectedPeers is! int || rawConnectedPeers < 0) {
    throw const StudioException(
      'COMPUTE_LIVE_SNAPSHOT_INVALID',
      'connectedPeerCount',
    );
  }

  final rawRemoteWorkers = liveJson['availableRemoteWorkerCount'];
  final int? remoteWorkers;
  if (rawRemoteWorkers == null) {
    remoteWorkers = null;
  } else if (rawRemoteWorkers is int && rawRemoteWorkers >= 0) {
    remoteWorkers = rawRemoteWorkers;
  } else {
    throw const StudioException(
      'COMPUTE_LIVE_SNAPSHOT_INVALID',
      'availableRemoteWorkerCount',
    );
  }

  final rawFallbackReason = liveJson['fallbackReason'];
  final String? fallbackReason;
  if (rawFallbackReason == null) {
    fallbackReason = null;
  } else if (rawFallbackReason is String) {
    fallbackReason = rawFallbackReason;
  } else {
    throw const StudioException(
      'COMPUTE_LIVE_SNAPSHOT_INVALID',
      'fallbackReason',
    );
  }

  final jobs = parseComputeLiveJobs(liveJson['jobs']);

  return ComputeSessionScheduleSnapshot.fromJobs(
    sessionId: rawSessionId.trim(),
    localRole: localRole,
    connectedPeerCount: rawConnectedPeers,
    availableRemoteWorkerCount: remoteWorkers,
    jobs: jobs,
    customFallbackReason: fallbackReason,
  );
}

ComputeSessionRole _parseSessionRole(Object? rawRole) {
  switch (rawRole) {
    case 'coordinator':
      return ComputeSessionRole.coordinator;
    case 'worker':
      return ComputeSessionRole.worker;
    case 'standalone':
      return ComputeSessionRole.standalone;
    default:
      throw const StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID', 'localRole');
  }
}

ComputeJobState _parseJobState(Object? rawState, String path) {
  switch (rawState) {
    case 'queued':
      return ComputeJobState.queued;
    case 'running':
      return ComputeJobState.running;
    case 'completed':
      return ComputeJobState.completed;
    case 'cancelled':
      return ComputeJobState.cancelled;
    default:
      throw StudioException('COMPUTE_LIVE_SNAPSHOT_INVALID', path);
  }
}
