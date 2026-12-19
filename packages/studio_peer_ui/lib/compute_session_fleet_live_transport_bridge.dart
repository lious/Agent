/// Pure-Dart, Web-safe, timer-free bidirectional cross-device live transport
/// bridge for XD10 same-session fleet diagnostics and remediation.
///
/// Connects outbound local diagnostics publishing
/// ([ComputeSessionCoordinator] + optional [ComputeSessionTelemetryEmitter] ->
/// [ComputeSessionDiagnosticsAdapter.project] ->
/// [ComputeSessionDiagnosticsWireCodec.encode]) with inbound remote wire-frame
/// ingestion and deterministic fleet control cycles
/// ([ComputeSessionFleetControlLoop]) over abstract `Stream<String>` transports.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and are never retried or bypassed.
library;

import 'dart:async';
import 'dart:convert';

import 'compute_session_coordinator.dart';
import 'compute_session_diagnostics_adapter.dart';
import 'compute_session_diagnostics_fleet_aggregator.dart';
import 'compute_session_diagnostics_wire_codec.dart';
import 'compute_session_fleet_control_loop.dart';
import 'compute_session_fleet_remediation_coordinator_bridge.dart';
import 'compute_session_telemetry_emitter.dart';

/// Callback invoked synchronously when a serialized diagnostics wire JSON frame
/// is published by [ComputeSessionFleetLiveTransportBridge].
typedef ComputeFleetWireFrameSink = void Function(String wireJsonFrame);

/// Pure-Dart, Web-safe, timer-free live transport bridge for XD10 same-session
/// cross-device compute fleet diagnostics and control loops.
final class ComputeSessionFleetLiveTransportBridge {
  static const String inboundStreamErrorCode = 'INBOUND_STREAM_ERROR';

  ComputeSessionFleetLiveTransportBridge({
    required ComputeSessionCoordinator coordinator,
    required String localPeerId,
    ComputeSessionFleetControlLoop? controlLoop,
    ComputeSessionTelemetryEmitter? telemetryEmitter,
    ComputeFleetWireFrameSink? onOutboundWireJson,
  })  : _coordinator = coordinator,
        localPeerId = _validateLocalPeerId(localPeerId),
        _controlLoop = _validateControlLoop(coordinator, controlLoop),
        _emitter = telemetryEmitter,
        _outboundSink = onOutboundWireJson,
        _outboundController = StreamController<String>.broadcast(),
        _snapshotController =
            StreamController<ComputeSessionFleetControlLoopSnapshot>.broadcast();

  static String _validateLocalPeerId(String peerId) {
    final trimmed = peerId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        peerId,
        'localPeerId',
        'localPeerId must not be empty or whitespace',
      );
    }
    return trimmed;
  }

  static ComputeSessionFleetControlLoop _validateControlLoop(
    ComputeSessionCoordinator coordinator,
    ComputeSessionFleetControlLoop? controlLoop,
  ) {
    if (controlLoop == null) {
      return ComputeSessionFleetControlLoop(coordinator: coordinator);
    }
    if (controlLoop.sessionId != coordinator.sessionId) {
      throw ArgumentError.value(
        controlLoop.sessionId,
        'controlLoop',
        'controlLoop.sessionId (${controlLoop.sessionId}) must match '
            'coordinator.sessionId (${coordinator.sessionId})',
      );
    }
    return controlLoop;
  }

  final ComputeSessionCoordinator _coordinator;
  final ComputeSessionFleetControlLoop _controlLoop;
  final ComputeSessionTelemetryEmitter? _emitter;
  final ComputeFleetWireFrameSink? _outboundSink;
  final StreamController<String> _outboundController;
  final StreamController<ComputeSessionFleetControlLoopSnapshot>
      _snapshotController;
  final Set<StreamSubscription<String>> _inboundSubscriptions =
      <StreamSubscription<String>>{};

  /// Normalized (trimmed) local peer identifier used as `senderPeerId`.
  final String localPeerId;

  bool _isClosed = false;
  int _outboundSequenceNumber = 0;
  int _publishedFrameCount = 0;
  int _acceptedInboundFrameCount = 0;
  int _rejectedInboundFrameCount = 0;
  ComputeSessionDiagnosticsWireDecodeResult? _lastInboundDecodeResult;

  String get sessionId => _coordinator.sessionId;
  ComputeSessionFleetControlLoop get controlLoop => _controlLoop;
  bool get isClosed => _isClosed;
  bool get isReceiverClosed => _controlLoop.isReceiverClosed;
  int get outboundSequenceNumber => _outboundSequenceNumber;
  int get publishedFrameCount => _publishedFrameCount;
  int get acceptedInboundFrameCount => _acceptedInboundFrameCount;
  int get rejectedInboundFrameCount => _rejectedInboundFrameCount;
  int get attachedInboundStreamCount => _inboundSubscriptions.length;
  ComputeSessionDiagnosticsWireDecodeResult? get lastInboundDecodeResult =>
      _lastInboundDecodeResult;
  ComputeSessionFleetControlLoopSnapshot? get lastSnapshot =>
      _controlLoop.lastSnapshot;
  List<String> get quarantinedPeerIds => _controlLoop.quarantinedPeerIds;

  /// Broadcast stream of serialized `xd10.diagnostics_wire.v1` JSON frames
  /// published by [publishLocalDiagnostics].
  Stream<String> get outboundWireJsonFrames => _outboundController.stream;

  /// Broadcast stream of immutable [ComputeSessionFleetControlLoopSnapshot]
  /// values emitted by [runCycle].
  Stream<ComputeSessionFleetControlLoopSnapshot> get snapshots =>
      _snapshotController.stream;

  /// Permanent honesty invariants (cannot be overridden by callers).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  /// Projects local coordinator diagnostics, encodes a monotonically sequenced
  /// wire envelope, notifies [onOutboundWireJson], and broadcasts the JSON
  /// frame on [outboundWireJsonFrames].
  ///
  /// Throws [ArgumentError] fail-closed with zero side effects when
  /// [emittedAtMs] is negative. Returns `null` as a safe no-op after [close].
  ComputeSessionDiagnosticsWireEnvelope? publishLocalDiagnostics({
    required int emittedAtMs,
    ComputeSessionTelemetryInputs? telemetry,
  }) {
    if (emittedAtMs < 0) {
      throw ArgumentError.value(
        emittedAtMs,
        'emittedAtMs',
        'emittedAtMs must be non-negative',
      );
    }
    if (_isClosed || _outboundController.isClosed) {
      return null;
    }

    final effectiveTelemetry = telemetry ??
        _emitter?.latestTelemetry ??
        ComputeSessionTelemetryInputs(snapshotAtMs: emittedAtMs);
    final snapshot = ComputeSessionDiagnosticsAdapter.project(
      coordinator: _coordinator,
      telemetry: effectiveTelemetry,
    );
    final nextSeq = _outboundSequenceNumber + 1;
    final envelope = ComputeSessionDiagnosticsWireCodec.encode(
      snapshot: snapshot,
      senderPeerId: localPeerId,
      sequenceNumber: nextSeq,
      emittedAtMs: emittedAtMs,
    );
    final wireJson = jsonEncode(envelope.toJson());
    _outboundSequenceNumber = nextSeq;
    _publishedFrameCount += 1;
    _outboundSink?.call(wireJson);
    _outboundController.add(wireJson);
    return envelope;
  }

  /// Synchronously ingests a decoded remote diagnostics wire envelope map.
  ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireMap(
    Map<String, Object?> raw,
  ) {
    final result = _controlLoop.ingestRemoteWireMap(raw);
    _recordInboundDecodeResult(result);
    return result;
  }

  /// Synchronously ingests a serialized remote diagnostics wire JSON frame.
  /// Never throws on malformed JSON or invalid payloads.
  ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireJson(
    String wireJson,
  ) {
    final result = _controlLoop.ingestRemoteWireJson(wireJson);
    _recordInboundDecodeResult(result);
    return result;
  }

  /// Subscribes to an abstract inbound `Stream<String>` of serialized remote
  /// wire JSON frames, routing each frame fail-closed into
  /// [ingestRemoteWireJson]. Returns `null` when [isClosed] is `true`.
  StreamSubscription<String>? attachInboundWireJsonStream(
    Stream<String> inboundFrames, {
    void Function(ComputeSessionDiagnosticsWireDecodeResult result)?
        onFrameDecoded,
  }) {
    if (_isClosed) {
      return null;
    }
    late final StreamSubscription<String> subscription;
    subscription = inboundFrames.listen(
      (String frame) {
        if (_isClosed) {
          return;
        }
        final result = ingestRemoteWireJson(frame);
        onFrameDecoded?.call(result);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (_isClosed) {
          return;
        }
        final rejected = ComputeSessionDiagnosticsWireDecodeResult.rejected(
          errorCode: inboundStreamErrorCode,
          reason: 'Inbound transport stream error: $error',
        );
        _recordInboundDecodeResult(rejected);
        onFrameDecoded?.call(rejected);
      },
      onDone: () {
        _inboundSubscriptions.remove(subscription);
      },
      cancelOnError: false,
    );
    _inboundSubscriptions.add(subscription);
    return subscription;
  }

  /// Guards and forwards a peer capability advertisement to the control loop.
  ComputeGuardedAdvertisementResult ingestPeerAdvertisement({
    required Map<String, Object?> advertisement,
    required bool online,
    required bool acceptsRemoteJobs,
    int maxConcurrentJobs = 1,
  }) {
    return _controlLoop.ingestPeerAdvertisement(
      advertisement: advertisement,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      maxConcurrentJobs: maxConcurrentJobs,
    );
  }

  /// Executes one deterministic fleet control cycle and broadcasts the
  /// resulting immutable [ComputeSessionFleetControlLoopSnapshot] on
  /// [snapshots].
  ///
  /// Throws [ArgumentError] fail-closed with zero side effects when
  /// [evaluatedAtMs], [staleAfterMs], or [maxFutureSkewMs] is negative.
  /// Returns `null` as a safe no-op after [close].
  ComputeSessionFleetControlLoopSnapshot? runCycle({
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
        'evaluatedAtMs must be non-negative',
      );
    }
    if (staleAfterMs < 0) {
      throw ArgumentError.value(
        staleAfterMs,
        'staleAfterMs',
        'staleAfterMs must be non-negative',
      );
    }
    if (maxFutureSkewMs < 0) {
      throw ArgumentError.value(
        maxFutureSkewMs,
        'maxFutureSkewMs',
        'maxFutureSkewMs must be non-negative',
      );
    }
    if (_isClosed || _snapshotController.isClosed) {
      return null;
    }

    final snapshot = _controlLoop.runCycle(
      evaluatedAtMs: evaluatedAtMs,
      staleAfterMs: staleAfterMs,
      maxFutureSkewMs: maxFutureSkewMs,
      allowAutoEvictStale: allowAutoEvictStale,
    );
    _snapshotController.add(snapshot);
    return snapshot;
  }

  /// Explicitly releases a quarantined peer from the control loop.
  bool releaseQuarantine(String peerId) =>
      _controlLoop.releaseQuarantine(peerId);

  /// Explicitly closes the underlying remote diagnostics receiver.
  Future<void> closeReceiver() => _controlLoop.closeReceiver();

  /// Explicitly rebuilds the underlying receiver (preserving quarantined peers).
  /// Throws [StateError] when this bridge has already been closed via [close].
  Future<int> rebuildReceiver() async {
    if (_isClosed) {
      throw StateError(
        'Cannot rebuildReceiver() after ComputeSessionFleetLiveTransportBridge '
        'has been closed.',
      );
    }
    return _controlLoop.rebuildReceiver();
  }

  /// Idempotently closes the bridge, cancelling all attached inbound stream
  /// subscriptions, closing the underlying receiver, and closing broadcast
  /// controllers.
  Future<void> close() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    final subs = List<StreamSubscription<String>>.from(_inboundSubscriptions);
    _inboundSubscriptions.clear();
    for (final sub in subs) {
      await sub.cancel();
    }
    await _controlLoop.closeReceiver();
    if (!_outboundController.isClosed) {
      await _outboundController.close();
    }
    if (!_snapshotController.isClosed) {
      await _snapshotController.close();
    }
  }

  void _recordInboundDecodeResult(
    ComputeSessionDiagnosticsWireDecodeResult result,
  ) {
    _lastInboundDecodeResult = result;
    if (result.isValid) {
      _acceptedInboundFrameCount += 1;
    } else {
      _rejectedInboundFrameCount += 1;
    }
  }
}
