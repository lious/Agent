import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'compute_session_coordinator.dart';
import 'compute_session_diagnostics_adapter.dart';
import 'compute_session_diagnostics_fleet_aggregator.dart';
import 'compute_session_diagnostics_fleet_remediation_executor.dart';
import 'compute_session_diagnostics_fleet_remediation_planner.dart';
import 'compute_session_diagnostics_remote_receiver.dart';
import 'compute_session_diagnostics_wire_codec.dart';
import 'compute_session_fleet_remediation_coordinator_bridge.dart';

/// Immutable end-to-end snapshot produced by [ComputeSessionFleetControlLoop.runCycle].
///
/// Links the four deterministic fleet diagnostics & remediation stages
/// (Batch 32 summary -> Batch 33 plan -> Batch 34 execution -> Batch 35 sync)
/// together with [coordinatorDiagnosticsSnapshot] and a canonical SHA-256 [loopDigest].
final class ComputeSessionFleetControlLoopSnapshot {
  static const String schemaId = 'xd10.fleet_control_loop.v1';

  ComputeSessionFleetControlLoopSnapshot({
    required this.sessionId,
    required this.cycleSequence,
    required this.receiverGeneration,
    required this.evaluatedAtMs,
    required this.receiverClosed,
    required this.summary,
    required this.remediationPlan,
    required this.executionReport,
    required this.coordinatorSyncReport,
    required this.coordinatorDiagnosticsSnapshot,
    required List<String> quarantinedPeerIds,
    required this.loopDigest,
  }) : quarantinedPeerIds = List<String>.unmodifiable(quarantinedPeerIds);

  final String sessionId;
  final int cycleSequence;
  final int receiverGeneration;
  final int evaluatedAtMs;
  final bool receiverClosed;
  final ComputeSessionDiagnosticsFleetSummary summary;
  final ComputeSessionFleetRemediationPlan remediationPlan;
  final ComputeSessionFleetRemediationExecutionReport executionReport;
  final ComputeSessionFleetCoordinatorSyncReport coordinatorSyncReport;
  final ComputeSessionDiagnosticsSnapshot coordinatorDiagnosticsSnapshot;
  final List<String> quarantinedPeerIds;
  final String loopDigest;

  /// Permanent honesty invariants (cannot be overridden by callers).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  Map<String, Object?> toJson() => <String, Object?>{
        'schemaId': schemaId,
        'sessionId': sessionId,
        'cycleSequence': cycleSequence,
        'receiverGeneration': receiverGeneration,
        'evaluatedAtMs': evaluatedAtMs,
        'receiverClosed': receiverClosed,
        'quarantinedPeerIds': List<String>.from(quarantinedPeerIds),
        'summaryDigest': summary.summaryDigest,
        'planDigest': remediationPlan.planDigest,
        'reportDigest': executionReport.reportDigest,
        'syncDigest': coordinatorSyncReport.syncDigest,
        'summary': summary.toJson(),
        'remediationPlan': remediationPlan.toJson(),
        'executionReport': executionReport.toJson(),
        'coordinatorSyncReport': coordinatorSyncReport.toJson(),
        'coordinatorDiagnosticsSnapshot':
            coordinatorDiagnosticsSnapshot.toJson(),
        'directRtcAvailable': directRtcAvailable,
        'sixPlatformVerified': sixPlatformVerified,
        'previewExportConsistent': previewExportConsistent,
        'loopDigest': loopDigest,
      };
}

/// Pure-Dart, Web-safe, timer-free end-to-end orchestrator for XD10 fleet
/// diagnostics ingestion, aggregation, remediation planning, execution, and
/// same-session [ComputeSessionCoordinator] synchronization.
///
/// All time values ([evaluatedAtMs]) and state-changing operator actions
/// ([runCycle], [releaseQuarantine], [closeReceiver], [rebuildReceiver]) are
/// explicitly invoked by callers. Never auto-rebuilds a closed receiver inside
/// [runCycle], and always preserves [quarantinedPeerIds] across [rebuildReceiver].
final class ComputeSessionFleetControlLoop {
  static const String invalidWireJsonErrorCode = 'INVALID_WIRE_JSON';

  ComputeSessionFleetControlLoop({
    required ComputeSessionCoordinator coordinator,
    ComputeSessionDiagnosticsRemoteReceiver? receiver,
    ComputeSessionDiagnosticsFleetRemediationPlanner? planner,
    ComputeSessionDiagnosticsFleetRemediationExecutor? executor,
  })  : _coordinator = coordinator,
        _planner =
            planner ?? const ComputeSessionDiagnosticsFleetRemediationPlanner(),
        _executor =
            executor ?? ComputeSessionDiagnosticsFleetRemediationExecutor() {
    if (receiver != null && receiver.state.sessionId != coordinator.sessionId) {
      throw ArgumentError.value(
        receiver.state.sessionId,
        'receiver.state.sessionId',
        'Receiver sessionId (${receiver.state.sessionId}) must match '
            'coordinator sessionId (${coordinator.sessionId}).',
      );
    }
    _receiver = receiver ??
        ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: coordinator.sessionId,
        );
  }

  final ComputeSessionCoordinator _coordinator;
  final ComputeSessionDiagnosticsFleetRemediationPlanner _planner;
  final ComputeSessionDiagnosticsFleetRemediationExecutor _executor;
  late ComputeSessionDiagnosticsRemoteReceiver _receiver;

  int _cycleSequence = 0;
  int _receiverGeneration = 1;
  ComputeSessionFleetControlLoopSnapshot? _lastSnapshot;

  String get sessionId => _coordinator.sessionId;
  int get cycleSequence => _cycleSequence;
  int get receiverGeneration => _receiverGeneration;
  bool get isReceiverClosed => _receiver.state.isClosed;
  List<String> get quarantinedPeerIds => _executor.quarantinedPeerIds;
  ComputeSessionFleetControlLoopSnapshot? get lastSnapshot => _lastSnapshot;

  /// Permanent honesty invariants (cannot be overridden by callers).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  /// Ingests a decoded wire map into the active remote diagnostics receiver.
  ///
  /// Fails closed when the receiver is closed; never auto-rebuilds.
  ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireMap(
    Map<String, Object?> raw,
  ) =>
      _receiver.ingestWireMap(raw);

  /// Ingests a raw JSON string into the active remote diagnostics receiver.
  ///
  /// Returns a rejected [ComputeSessionDiagnosticsWireDecodeResult] when the
  /// receiver is closed or when [wireJson] is malformed or not a JSON object.
  ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireJson(
    String wireJson,
  ) {
    if (isReceiverClosed) {
      return _receiver.ingestWireMap(const <String, Object?>{});
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(wireJson);
    } on FormatException catch (error) {
      return ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode: invalidWireJsonErrorCode,
        reason: 'Malformed wire JSON: ${error.message}',
      );
    }
    if (decoded is! Map) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode: invalidWireJsonErrorCode,
        reason: 'Wire JSON root must be a JSON object.',
      );
    }
    final normalized = <String, Object?>{};
    for (final entry in decoded.entries) {
      normalized[entry.key.toString()] = entry.value;
    }
    return _receiver.ingestWireMap(normalized);
  }

  /// Admits or blocks a peer capability advertisement through the Batch 35
  /// quarantine guard so quarantined policy violators cannot silently re-enter.
  ComputeGuardedAdvertisementResult ingestPeerAdvertisement({
    required Map<String, Object?> advertisement,
    required bool online,
    required bool acceptsRemoteJobs,
    int maxConcurrentJobs = 1,
  }) =>
      ComputeSessionFleetRemediationCoordinatorBridge
          .ingestPeerAdvertisementGuarded(
        coordinator: _coordinator,
        executor: _executor,
        advertisement: advertisement,
        online: online,
        acceptsRemoteJobs: acceptsRemoteJobs,
        maxConcurrentJobs: maxConcurrentJobs,
      );

  /// Runs one deterministic end-to-end fleet diagnostics & remediation cycle:
  /// Aggregate -> Plan -> Execute -> Bridge-Sync.
  ///
  /// Validates timing arguments upfront so invalid inputs cause zero mutation.
  ComputeSessionFleetControlLoopSnapshot runCycle({
    required int evaluatedAtMs,
    int staleAfterMs =
        ComputeSessionDiagnosticsFleetAggregator.defaultStaleAfterMs,
    int maxFutureSkewMs =
        ComputeSessionDiagnosticsFleetAggregator.defaultMaxFutureSkewMs,
    bool allowAutoEvictStale = false,
  }) {
    if (evaluatedAtMs < 0) {
      throw ArgumentError.value(
        evaluatedAtMs,
        'evaluatedAtMs',
        'evaluatedAtMs must be non-negative.',
      );
    }
    if (staleAfterMs < 0) {
      throw ArgumentError.value(
        staleAfterMs,
        'staleAfterMs',
        'staleAfterMs must be non-negative.',
      );
    }
    if (maxFutureSkewMs < 0) {
      throw ArgumentError.value(
        maxFutureSkewMs,
        'maxFutureSkewMs',
        'maxFutureSkewMs must be non-negative.',
      );
    }

    final summary = ComputeSessionDiagnosticsFleetAggregator.aggregate(
      _receiver.state,
      nowMs: evaluatedAtMs,
      staleAfterMs: staleAfterMs,
      maxFutureSkewMs: maxFutureSkewMs,
    );
    final remediationPlan = _planner.plan(summary);
    final executionReport = _executor.execute(
      plan: remediationPlan,
      receiver: _receiver,
      executedAtMs: evaluatedAtMs,
      allowAutoEvictStale: allowAutoEvictStale,
    );
    final coordinatorSyncReport =
        ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
      coordinator: _coordinator,
      report: executionReport,
      appliedAtMs: evaluatedAtMs,
    );
    final coordinatorDiagnosticsSnapshot =
        ComputeSessionDiagnosticsAdapter.project(
      coordinator: _coordinator,
      telemetry: ComputeSessionTelemetryInputs(snapshotAtMs: evaluatedAtMs),
    );
    final quarantined = _executor.quarantinedPeerIds;

    _cycleSequence += 1;

    final digestPayload = <String, Object?>{
      'schemaId': ComputeSessionFleetControlLoopSnapshot.schemaId,
      'sessionId': sessionId,
      'cycleSequence': _cycleSequence,
      'receiverGeneration': _receiverGeneration,
      'evaluatedAtMs': evaluatedAtMs,
      'receiverClosed': _receiver.state.isClosed,
      'quarantinedPeerIds': quarantined,
      'summaryDigest': summary.summaryDigest,
      'planDigest': remediationPlan.planDigest,
      'reportDigest': executionReport.reportDigest,
      'syncDigest': coordinatorSyncReport.syncDigest,
      'directRtcAvailable': false,
      'sixPlatformVerified': false,
      'previewExportConsistent': false,
    };
    final loopDigest =
        sha256.convert(utf8.encode(_canonicalJson(digestPayload))).toString();

    final snapshot = ComputeSessionFleetControlLoopSnapshot(
      sessionId: sessionId,
      cycleSequence: _cycleSequence,
      receiverGeneration: _receiverGeneration,
      evaluatedAtMs: evaluatedAtMs,
      receiverClosed: _receiver.state.isClosed,
      summary: summary,
      remediationPlan: remediationPlan,
      executionReport: executionReport,
      coordinatorSyncReport: coordinatorSyncReport,
      coordinatorDiagnosticsSnapshot: coordinatorDiagnosticsSnapshot,
      quarantinedPeerIds: quarantined,
      loopDigest: loopDigest,
    );
    _lastSnapshot = snapshot;
    return snapshot;
  }

  /// Explicitly releases a quarantined peer so it may be re-admitted on its
  /// next valid online advertisement.
  bool releaseQuarantine(String peerId) => _executor.releaseQuarantine(peerId);

  /// Explicitly closes the active remote diagnostics receiver (idempotent).
  Future<void> closeReceiver() => _receiver.close();

  /// Explicitly replaces the remote diagnostics receiver with a fresh instance
  /// for [sessionId] and increments [receiverGeneration].
  ///
  /// Preserves [_coordinator] state and [_executor] quarantine registry so
  /// quarantined policy violators cannot bypass quarantine via rebuild.
  Future<int> rebuildReceiver() async {
    await _receiver.close();
    _receiver = ComputeSessionDiagnosticsRemoteReceiver(sessionId: sessionId);
    _receiverGeneration += 1;
    return _receiverGeneration;
  }
}

String _canonicalJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    final parts = <String>[];
    for (final key in keys) {
      parts.add('${jsonEncode(key)}:${_canonicalJson(value[key])}');
    }
    return '{${parts.join(',')}}';
  }
  if (value is List) {
    return '[${value.map(_canonicalJson).join(',')}]';
  }
  return jsonEncode(value);
}
