/// Broadcast event-stream wrapper over [ComputeScheduleLiveBridge] that emits
/// canonical `ComputeLiveScheduleSnapshot.toJson()` maps for host/UI
/// auto-refresh subscribers with zero UI or circular package dependencies.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and are never retried or bypassed.
library;

import 'dart:async';

import 'studio_peer_io.dart';

/// Emits immutable JSON snapshots from [ComputeScheduleLiveBridge] on a
/// broadcast [Stream] suitable for UI auto-refresh hooks.
final class ComputeLiveEventEmitter {
  ComputeLiveEventEmitter(this.bridge)
    : _controller = StreamController<Map<String, Object?>>.broadcast();

  final ComputeScheduleLiveBridge bridge;
  final StreamController<Map<String, Object?>> _controller;
  bool _closed = false;

  /// Broadcast stream of `ComputeLiveScheduleSnapshot.toJson()` payloads.
  Stream<Map<String, Object?>> get liveEvents => _controller.stream;

  /// Most recent canonical JSON snapshot from [bridge].
  Map<String, Object?> get latestEvent => bridge.snapshot.toJson();

  /// Whether [close] has been invoked.
  bool get isClosed => _closed;

  /// Emits the current [bridge.snapshot] JSON if not closed and returns it.
  Map<String, Object?> emitCurrentSnapshot() {
    final json = bridge.snapshot.toJson();
    if (!_closed && !_controller.isClosed) {
      _controller.add(json);
    }
    return json;
  }

  /// Validates and ingests a `studio.hwCodecCapability.v1` advertisement via
  /// [bridge], then emits the updated snapshot on [liveEvents].
  ///
  /// If [bridge.ingestPeerCapabilityAdvertisement] throws (for example
  /// `DIRECT_RTC_POLICY_DISABLED` on forged `directRtcAvailable: true`), no
  /// event is emitted.
  ComputeLiveScheduleSnapshot registerPeerCapabilityAndEmit(
    Map<String, Object?> advertisement,
  ) {
    final snap = bridge.ingestPeerCapabilityAdvertisement(advertisement);
    emitCurrentSnapshot();
    return snap;
  }

  /// Marks [peerId] offline via [bridge] and emits the updated snapshot.
  ComputeLiveScheduleSnapshot markPeerOfflineAndEmit(String peerId) {
    final snap = bridge.markPeerOffline(peerId);
    emitCurrentSnapshot();
    return snap;
  }

  /// Runs a local compute node via [bridge.runLocalNodeAndRefresh] and emits
  /// the resulting snapshot on completion.
  Future<String> runLocalNodeAndEmit(String nodeId) async {
    try {
      return await bridge.runLocalNodeAndRefresh(nodeId);
    } finally {
      emitCurrentSnapshot();
    }
  }

  /// Runs a loopback/LAN TLS peer digest via [bridge.runPeerDigestAndRefresh]
  /// and emits the resulting snapshot on completion.
  Future<Map<String, dynamic>> runPeerDigestAndEmit(
    PeerTlsClient client,
    Map<String, dynamic> invite,
    String nodeId, {
    required String operationId,
    String? peerId,
  }) async {
    try {
      return await bridge.runPeerDigestAndRefresh(
        client,
        invite,
        nodeId,
        operationId: operationId,
        peerId: peerId,
      );
    } finally {
      emitCurrentSnapshot();
    }
  }

  /// Idempotently closes [liveEvents] so no further snapshots are emitted.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _controller.close();
  }
}
