/// Pure-Dart (zero `dart:io`) read-only view model for XD10 same-session
/// cross-device compute scheduling state.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant). When no remote worker is
/// reachable, the view model explicitly reports [ComputeExecutionMode.localFallback]
/// with a human-readable reason rather than simulating remote acceleration.
library;

/// Active compute scheduling execution mode for a session.
enum ComputeExecutionMode { peerOffload, localFallback }

/// Role of the local device inside the compute session.
enum ComputeSessionRole { coordinator, worker, standalone }

/// Lifecycle state of an individual compute job in the session.
enum ComputeJobState { queued, running, completed, cancelled }

/// Read-only projection of a single scheduled compute job.
final class ComputeScheduledJobView {
  const ComputeScheduledJobView({
    required this.jobId,
    required this.state,
    this.assignedPeerId,
    this.lane = 'localCpu',
  });

  final String jobId;
  final ComputeJobState state;
  final String? assignedPeerId;
  final String lane;
}

/// Immutable read-only snapshot of XD10 same-session compute scheduling state.
final class ComputeSessionScheduleSnapshot {
  const ComputeSessionScheduleSnapshot._({
    required this.sessionId,
    required this.localRole,
    required this.connectedPeerCount,
    required this.availableRemoteWorkerCount,
    required this.directRtcPolicyReason,
    required this.queuedJobs,
    required this.runningJobs,
    required this.completedJobs,
    required this.cancelledJobs,
    required this.executionMode,
    this.fallbackReason,
  }) : directRtcAvailable = false;

  static const String directRtcUnavailableReason =
      'Direct RTC candidates are unavailable under hosted network policy.';

  final String sessionId;
  final ComputeSessionRole localRole;
  final int connectedPeerCount;
  final int availableRemoteWorkerCount;

  /// Always `false`: direct RTC candidates are disabled under hosted network
  /// policy and must not be retried or bypassed.
  final bool directRtcAvailable;
  final String directRtcPolicyReason;

  final int queuedJobs;
  final int runningJobs;
  final int completedJobs;
  final int cancelledJobs;
  final ComputeExecutionMode executionMode;
  final String? fallbackReason;

  int get totalJobs => queuedJobs + runningJobs + completedJobs + cancelledJobs;
  bool get isLocalFallback =>
      executionMode == ComputeExecutionMode.localFallback;
  bool get isPeerOffload => executionMode == ComputeExecutionMode.peerOffload;

  /// Builds an immutable scheduling snapshot from current session connectivity
  /// and job projections without mutating any protocol or coordinator state.
  factory ComputeSessionScheduleSnapshot.fromJobs({
    required String sessionId,
    required ComputeSessionRole localRole,
    required int connectedPeerCount,
    int? availableRemoteWorkerCount,
    required List<ComputeScheduledJobView> jobs,
    String? customFallbackReason,
  }) {
    final safePeers = connectedPeerCount < 0 ? 0 : connectedPeerCount;
    final rawWorkers = availableRemoteWorkerCount ?? safePeers;
    final safeWorkers = rawWorkers < 0
        ? 0
        : (rawWorkers > safePeers ? safePeers : rawWorkers);

    var queued = 0;
    var running = 0;
    var completed = 0;
    var cancelled = 0;
    for (final job in jobs) {
      switch (job.state) {
        case ComputeJobState.queued:
          queued += 1;
        case ComputeJobState.running:
          running += 1;
        case ComputeJobState.completed:
          completed += 1;
        case ComputeJobState.cancelled:
          cancelled += 1;
      }
    }

    final canOffload =
        localRole != ComputeSessionRole.standalone &&
        safePeers > 0 &&
        safeWorkers > 0;

    final mode = canOffload
        ? ComputeExecutionMode.peerOffload
        : ComputeExecutionMode.localFallback;

    final String? reason;
    if (canOffload) {
      reason = null;
    } else if (customFallbackReason != null &&
        customFallbackReason.trim().isNotEmpty) {
      reason = customFallbackReason.trim();
    } else if (localRole == ComputeSessionRole.standalone) {
      reason = 'Session is running in standalone mode; executing locally.';
    } else if (safePeers == 0) {
      reason = 'No peer devices connected; falling back to local execution.';
    } else {
      reason = 'No remote worker available; falling back to local execution.';
    }

    return ComputeSessionScheduleSnapshot._(
      sessionId: sessionId,
      localRole: localRole,
      connectedPeerCount: safePeers,
      availableRemoteWorkerCount: safeWorkers,
      directRtcPolicyReason: directRtcUnavailableReason,
      queuedJobs: queued,
      runningJobs: running,
      completedJobs: completed,
      cancelledJobs: cancelled,
      executionMode: mode,
      fallbackReason: reason,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'sessionId': sessionId,
    'localRole': localRole.name,
    'connectedPeerCount': connectedPeerCount,
    'availableRemoteWorkerCount': availableRemoteWorkerCount,
    'directRtcAvailable': directRtcAvailable,
    'directRtcPolicyReason': directRtcPolicyReason,
    'queuedJobs': queuedJobs,
    'runningJobs': runningJobs,
    'completedJobs': completedJobs,
    'cancelledJobs': cancelledJobs,
    'totalJobs': totalJobs,
    'executionMode': executionMode.name,
    'fallbackReason': fallbackReason,
  };
}
