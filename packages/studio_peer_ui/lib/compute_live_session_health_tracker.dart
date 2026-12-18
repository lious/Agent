/// Pure-Dart (zero platform I/O, zero FFI, zero Flutter UI) XD10 same-session
/// cross-device compute scheduling health
/// and failover tracker.
///
/// Consumes validated [ComputeSessionScheduleSnapshot] frames and isolated
/// [StudioException] rejections (from [ComputeLiveStreamConsumer] or direct
/// calls) to maintain an immutable [ComputeLiveSessionHealthReport]
/// (`studio.computeLiveHealth.v1`) and a bounded transition timeline while
/// preserving the `directRtcAvailable == false` invariant.
library;

import 'dart:async';

import 'package:studio_contracts/studio_contracts.dart';

import 'compute_live_stream_consumer.dart';
import 'compute_schedule_view_model.dart';

/// Honest session-level health status for XD10 compute scheduling.
enum ComputeSessionHealthStatus {
  awaitingSnapshot,
  peerOffloadActive,
  localFallbackActive,
  degradedPolicyViolations,
}

/// Classification of a recorded XD10 scheduling transition or frame rejection.
enum ComputeScheduleTransitionKind {
  initialSnapshot,
  modeChanged,
  peerCountChanged,
  sessionSwitched,
  frameRejected,
}

/// Immutable audit entry in the bounded XD10 scheduling transition timeline.
final class ComputeScheduleTransitionEvent {
  const ComputeScheduleTransitionEvent({
    required this.sequence,
    required this.kind,
    this.sessionId,
    this.fromMode,
    this.toMode,
    this.connectedPeerCount,
    this.availableRemoteWorkerCount,
    this.reason,
    this.errorCode,
  });

  final int sequence;
  final ComputeScheduleTransitionKind kind;
  final String? sessionId;
  final ComputeExecutionMode? fromMode;
  final ComputeExecutionMode? toMode;
  final int? connectedPeerCount;
  final int? availableRemoteWorkerCount;
  final String? reason;
  final String? errorCode;

  Map<String, Object?> toJson() => <String, Object?>{
    'sequence': sequence,
    'kind': kind.name,
    'sessionId': sessionId,
    'fromMode': fromMode?.name,
    'toMode': toMode?.name,
    'connectedPeerCount': connectedPeerCount,
    'availableRemoteWorkerCount': availableRemoteWorkerCount,
    'reason': reason,
    'errorCode': errorCode,
  };
}

/// Immutable XD10 same-session cross-device compute health & failover report
/// (`studio.computeLiveHealth.v1`).
final class ComputeLiveSessionHealthReport {
  ComputeLiveSessionHealthReport({
    required this.sessionId,
    required this.healthStatus,
    required this.currentMode,
    required this.connectedPeerCount,
    required this.availableRemoteWorkerCount,
    required this.peerOffloadTransitionCount,
    required this.localFallbackTransitionCount,
    required this.totalAcceptedSnapshots,
    required this.totalRejectedFrames,
    required this.directRtcPolicyViolationCount,
    required this.lastRejectedErrorCode,
    required this.lastRejectedErrorMessage,
    required List<ComputeScheduleTransitionEvent> recentTransitions,
  }) : directRtcAvailable = false,
       directRtcPolicyReason =
           ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
       recentTransitions = List<ComputeScheduleTransitionEvent>.unmodifiable(
         recentTransitions,
       );

  static const String schemaId = 'studio.computeLiveHealth.v1';

  final String? sessionId;
  final ComputeSessionHealthStatus healthStatus;
  final ComputeExecutionMode? currentMode;
  final int connectedPeerCount;
  final int availableRemoteWorkerCount;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;
  final String directRtcPolicyReason;

  final int peerOffloadTransitionCount;
  final int localFallbackTransitionCount;
  final int totalAcceptedSnapshots;
  final int totalRejectedFrames;
  final int directRtcPolicyViolationCount;
  final String? lastRejectedErrorCode;
  final String? lastRejectedErrorMessage;
  final List<ComputeScheduleTransitionEvent> recentTransitions;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'healthStatus': healthStatus.name,
    'currentMode': currentMode?.name,
    'connectedPeerCount': connectedPeerCount,
    'availableRemoteWorkerCount': availableRemoteWorkerCount,
    'directRtcAvailable': directRtcAvailable,
    'directRtcPolicyReason': directRtcPolicyReason,
    'peerOffloadTransitionCount': peerOffloadTransitionCount,
    'localFallbackTransitionCount': localFallbackTransitionCount,
    'totalAcceptedSnapshots': totalAcceptedSnapshots,
    'totalRejectedFrames': totalRejectedFrames,
    'directRtcPolicyViolationCount': directRtcPolicyViolationCount,
    'lastRejectedErrorCode': lastRejectedErrorCode,
    'lastRejectedErrorMessage': lastRejectedErrorMessage,
    'recentTransitions': <Map<String, Object?>>[
      for (final event in recentTransitions) event.toJson(),
    ],
  };
}

/// Pure-Dart XD10 same-session compute health & failover tracker.
final class ComputeLiveSessionHealthTracker {
  ComputeLiveSessionHealthTracker({
    ComputeLiveStreamConsumer? consumer,
    int maxTransitions = 32,
  }) : _maxTransitions = maxTransitions,
       _reportController =
           StreamController<ComputeLiveSessionHealthReport>.broadcast() {
    if (maxTransitions <= 0) {
      throw ArgumentError.value(
        maxTransitions,
        'maxTransitions',
        'must be > 0',
      );
    }
    _currentReport = _buildReport();

    if (consumer != null) {
      final initial = consumer.currentSnapshot;
      if (initial != null) {
        recordSnapshot(initial);
      }
      _snapshotSubscription = consumer.snapshots.listen(recordSnapshot);
      _errorSubscription = consumer.errors.listen(recordError);
    }
  }

  static const String _directRtcPolicyCode = 'DIRECT_RTC_POLICY_DISABLED';

  final int _maxTransitions;
  final StreamController<ComputeLiveSessionHealthReport> _reportController;
  final List<ComputeScheduleTransitionEvent> _transitions =
      <ComputeScheduleTransitionEvent>[];

  StreamSubscription<ComputeSessionScheduleSnapshot>? _snapshotSubscription;
  StreamSubscription<StudioException>? _errorSubscription;

  String? _sessionId;
  ComputeExecutionMode? _currentMode;
  int _connectedPeerCount = 0;
  int _availableRemoteWorkerCount = 0;
  int _peerOffloadTransitionCount = 0;
  int _localFallbackTransitionCount = 0;
  int _totalAcceptedSnapshots = 0;
  int _totalRejectedFrames = 0;
  int _directRtcPolicyViolationCount = 0;
  String? _lastRejectedErrorCode;
  String? _lastRejectedErrorMessage;
  int _nextSequence = 1;
  bool _closed = false;

  late ComputeLiveSessionHealthReport _currentReport;

  /// Latest immutable health report.
  ComputeLiveSessionHealthReport get currentReport => _currentReport;

  /// Broadcast stream of updated [ComputeLiveSessionHealthReport] snapshots.
  Stream<ComputeLiveSessionHealthReport> get reports =>
      _reportController.stream;

  /// Whether [close] has been called.
  bool get isClosed => _closed;

  /// Records a validated [ComputeSessionScheduleSnapshot] and updates failover
  /// metrics and bounded transition history.
  void recordSnapshot(ComputeSessionScheduleSnapshot snapshot) {
    if (_closed) return;

    final previousSessionId = _sessionId;
    final previousMode = _currentMode;
    final previousPeers = _connectedPeerCount;
    final previousWorkers = _availableRemoteWorkerCount;
    final isFirst = _totalAcceptedSnapshots == 0;

    _totalAcceptedSnapshots += 1;
    _sessionId = snapshot.sessionId;
    _currentMode = snapshot.executionMode;
    _connectedPeerCount = snapshot.connectedPeerCount;
    _availableRemoteWorkerCount = snapshot.availableRemoteWorkerCount;

    if (isFirst) {
      _appendTransition(
        ComputeScheduleTransitionEvent(
          sequence: _nextSequence++,
          kind: ComputeScheduleTransitionKind.initialSnapshot,
          sessionId: snapshot.sessionId,
          toMode: snapshot.executionMode,
          connectedPeerCount: snapshot.connectedPeerCount,
          availableRemoteWorkerCount: snapshot.availableRemoteWorkerCount,
          reason: snapshot.fallbackReason,
        ),
      );
    } else if (previousSessionId != snapshot.sessionId) {
      if (previousMode != snapshot.executionMode) {
        _incrementModeTransition(snapshot.executionMode);
      }
      _appendTransition(
        ComputeScheduleTransitionEvent(
          sequence: _nextSequence++,
          kind: ComputeScheduleTransitionKind.sessionSwitched,
          sessionId: snapshot.sessionId,
          fromMode: previousMode,
          toMode: snapshot.executionMode,
          connectedPeerCount: snapshot.connectedPeerCount,
          availableRemoteWorkerCount: snapshot.availableRemoteWorkerCount,
          reason: snapshot.fallbackReason,
        ),
      );
    } else if (previousMode != snapshot.executionMode) {
      _incrementModeTransition(snapshot.executionMode);
      _appendTransition(
        ComputeScheduleTransitionEvent(
          sequence: _nextSequence++,
          kind: ComputeScheduleTransitionKind.modeChanged,
          sessionId: snapshot.sessionId,
          fromMode: previousMode,
          toMode: snapshot.executionMode,
          connectedPeerCount: snapshot.connectedPeerCount,
          availableRemoteWorkerCount: snapshot.availableRemoteWorkerCount,
          reason: snapshot.fallbackReason,
        ),
      );
    } else if (previousPeers != snapshot.connectedPeerCount ||
        previousWorkers != snapshot.availableRemoteWorkerCount) {
      _appendTransition(
        ComputeScheduleTransitionEvent(
          sequence: _nextSequence++,
          kind: ComputeScheduleTransitionKind.peerCountChanged,
          sessionId: snapshot.sessionId,
          fromMode: previousMode,
          toMode: snapshot.executionMode,
          connectedPeerCount: snapshot.connectedPeerCount,
          availableRemoteWorkerCount: snapshot.availableRemoteWorkerCount,
          reason: snapshot.fallbackReason,
        ),
      );
    }

    _publish();
  }

  /// Records an isolated [StudioException] rejection without mutating the
  /// current session mode or peer counts.
  void recordError(StudioException error) {
    if (_closed) return;

    _totalRejectedFrames += 1;
    if (error.code == _directRtcPolicyCode) {
      _directRtcPolicyViolationCount += 1;
    }
    _lastRejectedErrorCode = error.code;
    _lastRejectedErrorMessage = error.toString();

    _appendTransition(
      ComputeScheduleTransitionEvent(
        sequence: _nextSequence++,
        kind: ComputeScheduleTransitionKind.frameRejected,
        sessionId: _sessionId,
        fromMode: _currentMode,
        toMode: _currentMode,
        connectedPeerCount: _connectedPeerCount,
        availableRemoteWorkerCount: _availableRemoteWorkerCount,
        reason: error.toString(),
        errorCode: error.code,
      ),
    );

    _publish();
  }

  void _incrementModeTransition(ComputeExecutionMode nextMode) {
    switch (nextMode) {
      case ComputeExecutionMode.peerOffload:
        _peerOffloadTransitionCount += 1;
      case ComputeExecutionMode.localFallback:
        _localFallbackTransitionCount += 1;
    }
  }

  void _appendTransition(ComputeScheduleTransitionEvent event) {
    _transitions.add(event);
    if (_transitions.length > _maxTransitions) {
      _transitions.removeAt(0);
    }
  }

  ComputeSessionHealthStatus _computeHealthStatus() {
    if (_directRtcPolicyViolationCount > 0) {
      return ComputeSessionHealthStatus.degradedPolicyViolations;
    }
    if (_totalAcceptedSnapshots == 0) {
      return ComputeSessionHealthStatus.awaitingSnapshot;
    }
    return _currentMode == ComputeExecutionMode.peerOffload
        ? ComputeSessionHealthStatus.peerOffloadActive
        : ComputeSessionHealthStatus.localFallbackActive;
  }

  ComputeLiveSessionHealthReport _buildReport() =>
      ComputeLiveSessionHealthReport(
        sessionId: _sessionId,
        healthStatus: _computeHealthStatus(),
        currentMode: _currentMode,
        connectedPeerCount: _connectedPeerCount,
        availableRemoteWorkerCount: _availableRemoteWorkerCount,
        peerOffloadTransitionCount: _peerOffloadTransitionCount,
        localFallbackTransitionCount: _localFallbackTransitionCount,
        totalAcceptedSnapshots: _totalAcceptedSnapshots,
        totalRejectedFrames: _totalRejectedFrames,
        directRtcPolicyViolationCount: _directRtcPolicyViolationCount,
        lastRejectedErrorCode: _lastRejectedErrorCode,
        lastRejectedErrorMessage: _lastRejectedErrorMessage,
        recentTransitions: _transitions,
      );

  void _publish() {
    _currentReport = _buildReport();
    if (!_closed && !_reportController.isClosed) {
      _reportController.add(_currentReport);
    }
  }

  /// Idempotently cancels stream subscriptions and closes [reports].
  ///
  /// Never closes an externally owned [ComputeLiveStreamConsumer].
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _snapshotSubscription?.cancel();
    _snapshotSubscription = null;
    await _errorSubscription?.cancel();
    _errorSubscription = null;
    await _reportController.close();
  }
}
