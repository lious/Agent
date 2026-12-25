/// Slice X9: 100% Web-safe desktop host bridge connecting `apps/studio_demo`
/// to [CrossDeviceDispatchLiveSessionController] and [StudioDesktopShellApp].
///
/// Honesty invariants:
/// - Defaults `isWebHost` to `kIsWeb` and fails closed on Web hosts with
///   `WEB_HOST_LOCAL_MESH_UNAVAILABLE` without fabricating peers or direct RTC.
/// - Idempotent `dispose()`; post-dispose writes/subscribes/resets fail closed.
/// - Permanently locks `directRtcAvailable == false`,
///   `sixPlatformVerified == false`, `previewExportConsistent == false`,
///   and `verifiedOnLinuxOnly == true`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';

/// Host-level live cross-device compute dispatch bridge for `apps/studio_demo`.
final class CrossDeviceDispatchLiveBridge {
  CrossDeviceDispatchLiveBridge({
    required String sessionId,
    this.isWebHost = kIsWeb,
    ComputeSessionRole initialRole = ComputeSessionRole.standalone,
    int heartbeatTimeoutMs = 5000,
    int chunkLeaseTtlMs = 15000,
  }) :
       _controller = CrossDeviceDispatchLiveSessionController(
         sessionId: sessionId,
         initialRole: initialRole,
         heartbeatTimeoutMs: heartbeatTimeoutMs,
         chunkLeaseTtlMs: chunkLeaseTtlMs,
       );

  /// Whether this bridge is running on a Web host (local mesh unavailable).
  final bool isWebHost;
  final CrossDeviceDispatchLiveSessionController _controller;
  StreamSubscription<ComputeSessionTelemetryInputs?>? _streamSubscription;

  int _bridgeRejectedCount = 0;
  String? _bridgeLastErrorCode;
  bool _disposed = false;

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;

  /// Underlying live session controller.
  CrossDeviceDispatchLiveSessionController get controller => _controller;

  /// Live diagnostics bundle listenable wired into [StudioDesktopShellApp].
  ValueListenable<CrossDeviceDispatchLiveBundle?> get bundleListenable =>
      _controller.bundleListenable;

  /// Number of accepted live telemetry updates.
  int get acceptedUpdateCount => _controller.acceptedUpdateCount;

  /// Total number of rejected telemetry updates (bridge + controller).
  int get rejectedUpdateCount =>
      _bridgeRejectedCount + _controller.rejectedUpdateCount;

  /// Last fail-closed error code, if any.
  String? get lastErrorCode => _bridgeLastErrorCode ?? _controller.lastErrorCode;

  // Hard-locked honesty invariants (never overridable).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;
  bool get verifiedOnLinuxOnly => true;

  /// Publishes real host [telemetry] into [bundleListenable].
  bool publishTelemetry({
    required List<ComputePeerCapabilityProfile> peers,
    required ComputeSessionTelemetryInputs? telemetry,
    ComputeSessionRole? localRole,
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
  }) {
    if (_disposed) {
      _bridgeLastErrorCode = 'BRIDGE_DISPOSED';
      _bridgeRejectedCount += 1;
      return false;
    }
    if (isWebHost) {
      _bridgeLastErrorCode = 'WEB_HOST_LOCAL_MESH_UNAVAILABLE';
      _bridgeRejectedCount += 1;
      return false;
    }
    if (telemetry == null || peers.isEmpty) {
      _bridgeLastErrorCode = 'EMPTY_TELEMETRY_OR_PEERS';
      _bridgeRejectedCount += 1;
      return false;
    }
    _bridgeLastErrorCode = null;
    return _controller.publishTelemetry(
      peers: peers,
      telemetry: telemetry,
      localRole: localRole,
      diagnosticsSnapshot: diagnosticsSnapshot,
    );
  }

  /// Subscribes to a host [ComputeSessionTelemetryInputs] stream with
  /// fail-closed Web-host and `onError` containment.
  bool attachTelemetryStream(
    Stream<ComputeSessionTelemetryInputs?> stream, {
    required List<ComputePeerCapabilityProfile> Function() peersProvider,
    ComputeSessionRole Function()? roleProvider,
  }) {
    if (_disposed) {
      _bridgeLastErrorCode = 'BRIDGE_DISPOSED';
      _bridgeRejectedCount += 1;
      return false;
    }
    if (isWebHost) {
      _bridgeLastErrorCode = 'WEB_HOST_LOCAL_MESH_UNAVAILABLE';
      _bridgeRejectedCount += 1;
      return false;
    }
    _bridgeLastErrorCode = null;
    _streamSubscription?.cancel();
    _streamSubscription = stream.listen(
      (ComputeSessionTelemetryInputs? telemetry) {
        if (_disposed) return;
        publishTelemetry(
          peers: peersProvider(),
          telemetry: telemetry,
          localRole: roleProvider?.call(),
        );
      },
      onError: (Object _, StackTrace _) {
        if (_disposed) return;
        _bridgeRejectedCount += 1;
        _bridgeLastErrorCode = 'STREAM_ERROR';
      },
    );
    return true;
  }

  /// Resets live telemetry back to honest standalone empty state.
  void resetLiveTelemetry() {
    if (_disposed) return;
    _bridgeLastErrorCode = null;
    _controller.resetToStandalone();
  }

  /// Idempotent cleanup: cancels any stream subscription and disposes the
  /// underlying live session controller once.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _streamSubscription?.cancel();
    _streamSubscription = null;
    _controller.dispose();
  }
}
