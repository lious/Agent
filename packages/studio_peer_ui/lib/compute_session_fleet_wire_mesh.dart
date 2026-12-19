/// Pure-Dart, Web-safe, timer-free multi-peer same-session wire router and
/// deterministic partition/hold-queue/reorder fault controller for XD10.
///
/// Connects N [ComputeSessionFleetLiveTransportBridge] instances belonging to
/// the same [sessionId] with automatic non-self-looping fan-out, full-duplex
/// peer isolation, directional asymmetric route partitioning, bounded hold
/// queues with explicit FIFO or reverse-order flushing, canonical SHA-256
/// `meshDigest`, and strict lifecycle isolation (detaching or closing the mesh
/// never closes external caller-owned bridges).
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and are never retried or bypassed.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'compute_session_fleet_live_transport_bridge.dart';

/// Immutable directional wire route between two distinct peers in a mesh.
final class ComputeSessionFleetWireRoute
    implements Comparable<ComputeSessionFleetWireRoute> {
  ComputeSessionFleetWireRoute({
    required String fromPeerId,
    required String toPeerId,
  })  : fromPeerId = _validatePeerId(fromPeerId, 'fromPeerId'),
        toPeerId = _validatePeerId(toPeerId, 'toPeerId') {
    if (this.fromPeerId == this.toPeerId) {
      throw ArgumentError.value(
        toPeerId,
        'toPeerId',
        'Route endpoints must be distinct (self-loops are forbidden)',
      );
    }
  }

  final String fromPeerId;
  final String toPeerId;

  static String _validatePeerId(String peerId, String name) {
    final trimmed = peerId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        peerId,
        name,
        '$name must not be empty or whitespace',
      );
    }
    return trimmed;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'fromPeerId': fromPeerId,
        'toPeerId': toPeerId,
      };

  @override
  int compareTo(ComputeSessionFleetWireRoute other) {
    final cmp = fromPeerId.compareTo(other.fromPeerId);
    if (cmp != 0) {
      return cmp;
    }
    return toPeerId.compareTo(other.toPeerId);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ComputeSessionFleetWireRoute &&
          fromPeerId == other.fromPeerId &&
          toPeerId == other.toPeerId;

  @override
  int get hashCode => Object.hash(fromPeerId, toPeerId);

  @override
  String toString() => 'ComputeSessionFleetWireRoute($fromPeerId -> $toPeerId)';
}

final class _AttachedPeerSlot {
  _AttachedPeerSlot({
    required this.peerId,
    required this.bridge,
    required this.inboundController,
    required this.inboundSubscription,
    required this.outboundSubscription,
  });

  final String peerId;
  final ComputeSessionFleetLiveTransportBridge bridge;
  final StreamController<String> inboundController;
  final StreamSubscription<String>? inboundSubscription;
  final StreamSubscription<String> outboundSubscription;
}

/// Pure-Dart, Web-safe, timer-free multi-peer wire mesh for XD10 same-session
/// cross-device compute scheduling.
final class ComputeSessionFleetWireMesh {
  static const int schemaVersion = 1;
  static const int defaultMaxHeldPerRoute = 128;

  ComputeSessionFleetWireMesh({
    required String sessionId,
    int maxHeldPerRoute = defaultMaxHeldPerRoute,
  })  : _sessionId = _validateSessionId(sessionId),
        _maxHeldPerRoute = _validateMaxHeldPerRoute(maxHeldPerRoute);

  static String _validateSessionId(String sessionId) {
    final trimmed = sessionId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        sessionId,
        'sessionId',
        'sessionId must not be empty or whitespace',
      );
    }
    return trimmed;
  }

  static int _validateMaxHeldPerRoute(int value) {
    if (value < 1) {
      throw ArgumentError.value(
        value,
        'maxHeldPerRoute',
        'maxHeldPerRoute must be >= 1',
      );
    }
    return value;
  }

  final String _sessionId;
  final int _maxHeldPerRoute;
  final Map<String, _AttachedPeerSlot> _peers = <String, _AttachedPeerSlot>{};
  final Set<String> _isolatedPeers = <String>{};
  final Set<ComputeSessionFleetWireRoute> _partitionedRoutes =
      <ComputeSessionFleetWireRoute>{};
  final Set<ComputeSessionFleetWireRoute> _heldRoutes =
      <ComputeSessionFleetWireRoute>{};
  final Map<ComputeSessionFleetWireRoute, ListQueue<String>> _heldQueues =
      <ComputeSessionFleetWireRoute, ListQueue<String>>{};

  bool _isClosed = false;
  int _routedFrameCount = 0;
  int _deliveredFrameCount = 0;
  int _droppedByPartitionCount = 0;
  int _droppedByHoldOverflowCount = 0;
  int _reorderedFlushCount = 0;

  String get sessionId => _sessionId;
  int get maxHeldPerRoute => _maxHeldPerRoute;
  bool get isClosed => _isClosed;

  List<String> get attachedPeerIds {
    final sorted = _peers.keys.toList()..sort();
    return List<String>.unmodifiable(sorted);
  }

  List<String> get isolatedPeerIds {
    final sorted = _isolatedPeers.toList()..sort();
    return List<String>.unmodifiable(sorted);
  }

  List<ComputeSessionFleetWireRoute> get partitionedRoutes {
    final sorted = _partitionedRoutes.toList()..sort();
    return List<ComputeSessionFleetWireRoute>.unmodifiable(sorted);
  }

  List<ComputeSessionFleetWireRoute> get heldRoutes {
    final sorted = _heldRoutes.toList()..sort();
    return List<ComputeSessionFleetWireRoute>.unmodifiable(sorted);
  }

  int get routedFrameCount => _routedFrameCount;
  int get deliveredFrameCount => _deliveredFrameCount;
  int get droppedByPartitionCount => _droppedByPartitionCount;
  int get droppedByHoldOverflowCount => _droppedByHoldOverflowCount;
  int get reorderedFlushCount => _reorderedFlushCount;

  int get heldFrameCount {
    var total = 0;
    for (final queue in _heldQueues.values) {
      total += queue.length;
    }
    return total;
  }

  /// Permanent honesty locks.
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  /// Canonical 64-hex lowercase SHA-256 digest of the deterministic mesh state.
  String get meshDigest {
    final payload = _canonicalPayloadWithoutDigest();
    final canonicalJson = jsonEncode(_canonicalizeValue(payload));
    return sha256.convert(utf8.encode(canonicalJson)).toString();
  }

  void _requireOpen() {
    if (_isClosed) {
      throw StateError('ComputeSessionFleetWireMesh is closed');
    }
  }

  String _requireAttachedPeer(String peerId, String argName) {
    final trimmed = peerId.trim();
    if (trimmed.isEmpty || !_peers.containsKey(trimmed)) {
      throw ArgumentError.value(
        peerId,
        argName,
        'Peer "$peerId" is not attached to mesh "$_sessionId"',
      );
    }
    return trimmed;
  }

  /// Attaches a same-session [bridge] to this mesh.
  void attachPeer(ComputeSessionFleetLiveTransportBridge bridge) {
    _requireOpen();
    if (bridge.isClosed) {
      throw StateError('Cannot attach a closed bridge ("${bridge.localPeerId}")');
    }
    if (bridge.sessionId != _sessionId) {
      throw ArgumentError.value(
        bridge.sessionId,
        'bridge.sessionId',
        'Bridge sessionId "${bridge.sessionId}" does not match mesh "$_sessionId"',
      );
    }
    final peerId = bridge.localPeerId;
    if (_peers.containsKey(peerId)) {
      throw StateError('Peer "$peerId" is already attached to mesh "$_sessionId"');
    }

    final inboundController = StreamController<String>();
    final inboundSub = bridge.attachInboundWireJsonStream(
      inboundController.stream,
    );
    final outboundSub = bridge.outboundWireJsonFrames.listen(
      (String wireFrame) => _routeOutboundFrame(peerId, wireFrame),
    );

    _peers[peerId] = _AttachedPeerSlot(
      peerId: peerId,
      bridge: bridge,
      inboundController: inboundController,
      inboundSubscription: inboundSub,
      outboundSubscription: outboundSub,
    );
  }

  /// Detaches [peerId] from the mesh without closing the external bridge.
  Future<bool> detachPeer(String peerId) async {
    final trimmed = peerId.trim();
    final slot = _peers.remove(trimmed);
    if (slot == null) {
      return false;
    }

    _isolatedPeers.remove(trimmed);
    _partitionedRoutes.removeWhere(
      (r) => r.fromPeerId == trimmed || r.toPeerId == trimmed,
    );
    _heldRoutes.removeWhere(
      (r) => r.fromPeerId == trimmed || r.toPeerId == trimmed,
    );
    _heldQueues.removeWhere(
      (r, _) => r.fromPeerId == trimmed || r.toPeerId == trimmed,
    );

    await slot.outboundSubscription.cancel();
    await slot.inboundSubscription?.cancel();
    if (!slot.inboundController.isClosed) {
      await slot.inboundController.close();
    }
    return true;
  }

  /// Closes the mesh idempotently without closing any external bridges.
  Future<void> close() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    final peerIds = _peers.keys.toList();
    for (final peerId in peerIds) {
      await detachPeer(peerId);
    }
    _isolatedPeers.clear();
    _partitionedRoutes.clear();
    _heldRoutes.clear();
    _heldQueues.clear();
  }

  /// Isolates [peerId] in both directions (all inbound & outbound frames drop).
  void isolatePeer(String peerId) {
    _requireOpen();
    final id = _requireAttachedPeer(peerId, 'peerId');
    _isolatedPeers.add(id);
  }

  /// Restores [peerId] from full-duplex isolation.
  void restorePeer(String peerId) {
    _requireOpen();
    final id = _requireAttachedPeer(peerId, 'peerId');
    _isolatedPeers.remove(id);
  }

  /// Partitions the directional route [fromPeerId] -> [toPeerId].
  void partitionRoute(String fromPeerId, String toPeerId) {
    _requireOpen();
    final from = _requireAttachedPeer(fromPeerId, 'fromPeerId');
    final to = _requireAttachedPeer(toPeerId, 'toPeerId');
    _partitionedRoutes.add(
      ComputeSessionFleetWireRoute(fromPeerId: from, toPeerId: to),
    );
  }

  /// Heals the directional route [fromPeerId] -> [toPeerId].
  void healRoute(String fromPeerId, String toPeerId) {
    _requireOpen();
    final from = _requireAttachedPeer(fromPeerId, 'fromPeerId');
    final to = _requireAttachedPeer(toPeerId, 'toPeerId');
    _partitionedRoutes.remove(
      ComputeSessionFleetWireRoute(fromPeerId: from, toPeerId: to),
    );
  }

  /// Enables or disables deterministic hold-queueing on [fromPeerId] -> [toPeerId].
  ///
  /// Disabling hold does NOT implicitly flush queued frames; callers explicitly
  /// invoke [flushHeldRoute] or [dropHeldRoute].
  void setRouteHoldQueue(String fromPeerId, String toPeerId, bool hold) {
    _requireOpen();
    final from = _requireAttachedPeer(fromPeerId, 'fromPeerId');
    final to = _requireAttachedPeer(toPeerId, 'toPeerId');
    final route = ComputeSessionFleetWireRoute(fromPeerId: from, toPeerId: to);
    if (hold) {
      _heldRoutes.add(route);
    } else {
      _heldRoutes.remove(route);
    }
  }

  /// Flushes held frames on [fromPeerId] -> [toPeerId] in FIFO or LIFO order.
  ///
  /// Returns the number of frames delivered to the target's inbound stream.
  int flushHeldRoute(
    String fromPeerId,
    String toPeerId, {
    bool reverseOrder = false,
  }) {
    _requireOpen();
    final from = _requireAttachedPeer(fromPeerId, 'fromPeerId');
    final to = _requireAttachedPeer(toPeerId, 'toPeerId');
    final route = ComputeSessionFleetWireRoute(fromPeerId: from, toPeerId: to);
    final queue = _heldQueues.remove(route);
    if (queue == null || queue.isEmpty) {
      return 0;
    }

    final frames = queue.toList();
    if (reverseOrder) {
      _reorderedFlushCount += frames.length;
    }
    final ordered = reverseOrder ? frames.reversed.toList() : frames;

    var delivered = 0;
    final targetSlot = _peers[to];
    for (final frame in ordered) {
      if (_isBlocked(from, to, route) ||
          targetSlot == null ||
          targetSlot.inboundController.isClosed ||
          targetSlot.bridge.isClosed) {
        _droppedByPartitionCount += 1;
        continue;
      }
      targetSlot.inboundController.add(frame);
      _deliveredFrameCount += 1;
      delivered += 1;
    }
    return delivered;
  }

  /// Explicitly drops all queued frames on [fromPeerId] -> [toPeerId].
  int dropHeldRoute(String fromPeerId, String toPeerId) {
    _requireOpen();
    final from = _requireAttachedPeer(fromPeerId, 'fromPeerId');
    final to = _requireAttachedPeer(toPeerId, 'toPeerId');
    final route = ComputeSessionFleetWireRoute(fromPeerId: from, toPeerId: to);
    final queue = _heldQueues.remove(route);
    return queue?.length ?? 0;
  }

  bool _isBlocked(
    String fromPeerId,
    String toPeerId,
    ComputeSessionFleetWireRoute route,
  ) {
    return _isolatedPeers.contains(fromPeerId) ||
        _isolatedPeers.contains(toPeerId) ||
        _partitionedRoutes.contains(route);
  }

  void _routeOutboundFrame(String fromPeerId, String wireFrame) {
    if (_isClosed || !_peers.containsKey(fromPeerId)) {
      return;
    }
    _routedFrameCount += 1;

    final targets = _peers.keys.where((id) => id != fromPeerId).toList()
      ..sort();
    for (final toPeerId in targets) {
      final route = ComputeSessionFleetWireRoute(
        fromPeerId: fromPeerId,
        toPeerId: toPeerId,
      );
      if (_isBlocked(fromPeerId, toPeerId, route)) {
        _droppedByPartitionCount += 1;
        continue;
      }
      if (_heldRoutes.contains(route)) {
        final queue = _heldQueues.putIfAbsent(route, ListQueue<String>.new);
        if (queue.length >= _maxHeldPerRoute) {
          _droppedByHoldOverflowCount += 1;
        } else {
          queue.addLast(wireFrame);
        }
        continue;
      }
      final targetSlot = _peers[toPeerId];
      if (targetSlot == null ||
          targetSlot.inboundController.isClosed ||
          targetSlot.bridge.isClosed) {
        continue;
      }
      targetSlot.inboundController.add(wireFrame);
      _deliveredFrameCount += 1;
    }
  }

  Map<String, Object?> _canonicalPayloadWithoutDigest() {
    final heldCounts = <String, int>{};
    final sortedHeldQueueRoutes = _heldQueues.keys.toList()..sort();
    for (final route in sortedHeldQueueRoutes) {
      final count = _heldQueues[route]!.length;
      if (count > 0) {
        heldCounts['${route.fromPeerId}->${route.toPeerId}'] = count;
      }
    }
    return <String, Object?>{
      'schemaVersion': schemaVersion,
      'sessionId': _sessionId,
      'maxHeldPerRoute': _maxHeldPerRoute,
      'isClosed': _isClosed,
      'attachedPeerIds': attachedPeerIds,
      'isolatedPeerIds': isolatedPeerIds,
      'partitionedRoutes':
          partitionedRoutes.map((r) => r.toJson()).toList(growable: false),
      'heldRoutes': heldRoutes.map((r) => r.toJson()).toList(growable: false),
      'heldQueueCounts': heldCounts,
      'routedFrameCount': _routedFrameCount,
      'deliveredFrameCount': _deliveredFrameCount,
      'droppedByPartitionCount': _droppedByPartitionCount,
      'droppedByHoldOverflowCount': _droppedByHoldOverflowCount,
      'heldFrameCount': heldFrameCount,
      'reorderedFlushCount': _reorderedFlushCount,
      'directRtcAvailable': directRtcAvailable,
      'sixPlatformVerified': sixPlatformVerified,
      'previewExportConsistent': previewExportConsistent,
    };
  }

  /// Exports a deterministic JSON snapshot of mesh topology, fault state,
  /// delivery counters, [meshDigest], and permanent honesty locks.
  Map<String, Object?> toSnapshotJson() {
    final payload = _canonicalPayloadWithoutDigest();
    payload['meshDigest'] = meshDigest;
    return payload;
  }

  static Object? _canonicalizeValue(Object? value) {
    if (value is Map) {
      final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
      final result = <String, Object?>{};
      for (final key in sortedKeys) {
        result[key] = _canonicalizeValue(value[key]);
      }
      return result;
    }
    if (value is List) {
      return value.map(_canonicalizeValue).toList(growable: false);
    }
    return value;
  }
}
