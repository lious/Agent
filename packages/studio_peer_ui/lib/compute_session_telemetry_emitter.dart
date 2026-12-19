/// Pure-Dart, Web-safe incremental telemetry broadcast emitter for XD10
/// same-session cross-device compute diagnostics.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and are never retried or bypassed.
/// This library holds no wall-clock calls, no timers, and no platform I/O.
library;

import 'dart:async';

import 'compute_session_audit_bundle_builder.dart';
import 'compute_session_diagnostics_adapter.dart';
import 'compute_session_lease_watchdog.dart';
import 'compute_session_multi_workload_scheduler.dart';
import 'compute_workload_chunk_assembler.dart';
import 'compute_workload_execution_finalizer.dart';
import 'compute_workload_partition_planner.dart';

/// Broadcast stream emitter that maintains canonical
/// [ComputeSessionTelemetryInputs] state for host and main-shell subscribers
/// such as `StudioDesktopShellApp(computeTelemetryEvents: ...)`.
///
/// Starts in an honest empty state (`latestTelemetry == null`) unless
/// [initialTelemetry] is explicitly provided. Rejects negative `snapshotAtMs`
/// fail-closed before mutating state or emitting on [telemetryEvents].
final class ComputeSessionTelemetryEmitter {
  ComputeSessionTelemetryEmitter({
    ComputeSessionTelemetryInputs? initialTelemetry,
  }) : _controller = StreamController<ComputeSessionTelemetryInputs?>.broadcast() {
    if (initialTelemetry != null) {
      _validateSnapshotAtMs(initialTelemetry.snapshotAtMs);
      _latestTelemetry = _freezeInputs(initialTelemetry);
    }
  }

  final StreamController<ComputeSessionTelemetryInputs?> _controller;
  ComputeSessionTelemetryInputs? _latestTelemetry;
  bool _isClosed = false;
  int _emittedCount = 0;

  /// Broadcast stream of immutable [ComputeSessionTelemetryInputs] snapshots
  /// (or `null` when reset to an honest empty state via [clearTelemetry]).
  Stream<ComputeSessionTelemetryInputs?> get telemetryEvents =>
      _controller.stream;

  /// Most recent valid telemetry snapshot, or `null` when uncollected/cleared.
  ComputeSessionTelemetryInputs? get latestTelemetry => _latestTelemetry;

  /// Whether [close] has been invoked.
  bool get isClosed => _isClosed;

  /// Number of non-error snapshots emitted on [telemetryEvents].
  int get emittedCount => _emittedCount;

  /// Validates and broadcasts a full [ComputeSessionTelemetryInputs] snapshot.
  ///
  /// Throws [ArgumentError] fail-closed when `telemetry.snapshotAtMs` is
  /// negative, leaving [latestTelemetry] untouched and emitting nothing.
  /// Returns the previous [latestTelemetry] as a safe no-op after [close].
  ComputeSessionTelemetryInputs? emitTelemetry(
    ComputeSessionTelemetryInputs telemetry,
  ) {
    _validateSnapshotAtMs(telemetry.snapshotAtMs);
    if (_isClosed || _controller.isClosed) {
      return _latestTelemetry;
    }
    final frozen = _freezeInputs(telemetry);
    _latestTelemetry = frozen;
    _emittedCount += 1;
    _controller.add(frozen);
    return frozen;
  }

  /// Incrementally merges workload partition/assembly progress into
  /// [latestTelemetry] and broadcasts the resulting immutable snapshot.
  ComputeSessionTelemetryInputs? updateWorkloadProgress({
    ComputeWorkloadPartitionPlan? activePartitionPlan,
    ComputeWorkloadAssemblyReport? activeAssemblyReport,
    int? snapshotAtMs,
  }) {
    _validateSnapshotAtMs(snapshotAtMs);
    if (_isClosed || _controller.isClosed) {
      return _latestTelemetry;
    }
    final prev = _latestTelemetry;
    final next = ComputeSessionTelemetryInputs(
      activePartitionPlan: activePartitionPlan ?? prev?.activePartitionPlan,
      prioritizedWorkloads: prev?.prioritizedWorkloads,
      activeAssemblyReport: activeAssemblyReport ?? prev?.activeAssemblyReport,
      peerHeartbeats: prev?.peerHeartbeats,
      activeLeases: prev?.activeLeases,
      finalizationReceipts: prev?.finalizationReceipts,
      baselineAuditBundle: prev?.baselineAuditBundle,
      snapshotAtMs: snapshotAtMs ?? prev?.snapshotAtMs,
    );
    return emitTelemetry(next);
  }

  /// Incrementally merges peer heartbeat and chunk lease samples into
  /// [latestTelemetry] and broadcasts the resulting immutable snapshot.
  ComputeSessionTelemetryInputs? updateLeaseAndHeartbeats({
    List<ComputePeerHeartbeatSample>? peerHeartbeats,
    List<ComputeChunkLeaseSample>? activeLeases,
    required int snapshotAtMs,
  }) {
    _validateSnapshotAtMs(snapshotAtMs);
    if (_isClosed || _controller.isClosed) {
      return _latestTelemetry;
    }
    final prev = _latestTelemetry;
    final next = ComputeSessionTelemetryInputs(
      activePartitionPlan: prev?.activePartitionPlan,
      prioritizedWorkloads: prev?.prioritizedWorkloads,
      activeAssemblyReport: prev?.activeAssemblyReport,
      peerHeartbeats: peerHeartbeats != null
          ? List<ComputePeerHeartbeatSample>.unmodifiable(peerHeartbeats)
          : prev?.peerHeartbeats,
      activeLeases: activeLeases != null
          ? List<ComputeChunkLeaseSample>.unmodifiable(activeLeases)
          : prev?.activeLeases,
      finalizationReceipts: prev?.finalizationReceipts,
      baselineAuditBundle: prev?.baselineAuditBundle,
      snapshotAtMs: snapshotAtMs,
    );
    return emitTelemetry(next);
  }

  /// Incrementally merges prioritized multi-workload specs, finalization
  /// receipts, and audit baseline into [latestTelemetry] and broadcasts it.
  ComputeSessionTelemetryInputs? updateMultiWorkloadAndReceipts({
    List<ComputePrioritizedWorkloadSpec>? prioritizedWorkloads,
    List<ComputeWorkloadFinalizationReceipt>? finalizationReceipts,
    ComputeSessionAuditBundle? baselineAuditBundle,
    int? snapshotAtMs,
  }) {
    _validateSnapshotAtMs(snapshotAtMs);
    if (_isClosed || _controller.isClosed) {
      return _latestTelemetry;
    }
    final prev = _latestTelemetry;
    final next = ComputeSessionTelemetryInputs(
      activePartitionPlan: prev?.activePartitionPlan,
      prioritizedWorkloads: prioritizedWorkloads != null
          ? List<ComputePrioritizedWorkloadSpec>.unmodifiable(
              prioritizedWorkloads,
            )
          : prev?.prioritizedWorkloads,
      activeAssemblyReport: prev?.activeAssemblyReport,
      peerHeartbeats: prev?.peerHeartbeats,
      activeLeases: prev?.activeLeases,
      finalizationReceipts: finalizationReceipts != null
          ? List<ComputeWorkloadFinalizationReceipt>.unmodifiable(
              finalizationReceipts,
            )
          : prev?.finalizationReceipts,
      baselineAuditBundle: baselineAuditBundle ?? prev?.baselineAuditBundle,
      snapshotAtMs: snapshotAtMs ?? prev?.snapshotAtMs,
    );
    return emitTelemetry(next);
  }

  /// Resets [latestTelemetry] to `null` and broadcasts `null` so subscribers
  /// return to an honest empty state. Safe no-op after [close].
  void clearTelemetry() {
    if (_isClosed || _controller.isClosed) {
      return;
    }
    _latestTelemetry = null;
    _emittedCount += 1;
    _controller.add(null);
  }

  /// Forwards a transport or host error to active [telemetryEvents] listeners
  /// without mutating [latestTelemetry].
  ///
  /// Guards on `_controller.hasListener` so broadcasting an error with zero
  /// subscribers never leaks an uncaught Dart Zone exception.
  void emitStreamError(Object error, [StackTrace? stackTrace]) {
    if (!_isClosed && !_controller.isClosed && _controller.hasListener) {
      _controller.addError(error, stackTrace);
    }
  }

  /// Idempotently closes [telemetryEvents].
  Future<void> close() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    await _controller.close();
  }

  static void _validateSnapshotAtMs(int? snapshotAtMs) {
    if (snapshotAtMs != null && snapshotAtMs < 0) {
      throw ArgumentError.value(
        snapshotAtMs,
        'snapshotAtMs',
        'must be non-negative',
      );
    }
  }

  static ComputeSessionTelemetryInputs _freezeInputs(
    ComputeSessionTelemetryInputs inputs,
  ) {
    return ComputeSessionTelemetryInputs(
      activePartitionPlan: inputs.activePartitionPlan,
      prioritizedWorkloads: inputs.prioritizedWorkloads == null
          ? null
          : List<ComputePrioritizedWorkloadSpec>.unmodifiable(
              inputs.prioritizedWorkloads!,
            ),
      activeAssemblyReport: inputs.activeAssemblyReport,
      peerHeartbeats: inputs.peerHeartbeats == null
          ? null
          : List<ComputePeerHeartbeatSample>.unmodifiable(
              inputs.peerHeartbeats!,
            ),
      activeLeases: inputs.activeLeases == null
          ? null
          : List<ComputeChunkLeaseSample>.unmodifiable(inputs.activeLeases!),
      finalizationReceipts: inputs.finalizationReceipts == null
          ? null
          : List<ComputeWorkloadFinalizationReceipt>.unmodifiable(
              inputs.finalizationReceipts!,
            ),
      baselineAuditBundle: inputs.baselineAuditBundle,
      snapshotAtMs: inputs.snapshotAtMs,
    );
  }
}
