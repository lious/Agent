/// Pure-Dart, zero-platform-dependency stream consumer that decodes live
/// compute schedule JSON events via [computeScheduleSnapshotFromLiveJson] with
/// fail-closed error isolation.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and any forged
/// `directRtcAvailable == true` payload is rejected with
/// `StudioException('DIRECT_RTC_POLICY_DISABLED')` without polluting
/// [currentSnapshot].
library;

import 'dart:async';

import 'package:studio_contracts/studio_contracts.dart';

import 'compute_live_bridge_adapter.dart';
import 'compute_schedule_view_model.dart';

/// Subscribes to any `Stream<Map<String, Object?>>` of live compute snapshots,
/// validates each frame fail-closed, and broadcasts valid snapshots and
/// isolated [StudioException] errors on separate streams.
final class ComputeLiveStreamConsumer {
  ComputeLiveStreamConsumer({
    Stream<Map<String, Object?>>? source,
    ComputeSessionScheduleSnapshot? initialSnapshot,
  }) : _currentSnapshot = initialSnapshot,
       _snapshotController =
           StreamController<ComputeSessionScheduleSnapshot>.broadcast(),
       _errorController = StreamController<StudioException>.broadcast() {
    if (source != null) {
      _subscription = source.listen(
        ingestRawJson,
        onError: _handleUpstreamError,
      );
    }
  }

  final StreamController<ComputeSessionScheduleSnapshot> _snapshotController;
  final StreamController<StudioException> _errorController;
  StreamSubscription<Map<String, Object?>>? _subscription;

  ComputeSessionScheduleSnapshot? _currentSnapshot;
  StudioException? _lastError;
  int _acceptedEventCount = 0;
  int _rejectedEventCount = 0;
  bool _closed = false;

  /// Most recent valid immutable snapshot; `null` until a valid frame arrives
  /// (unless [initialSnapshot] was provided).
  ComputeSessionScheduleSnapshot? get currentSnapshot => _currentSnapshot;

  /// Most recent fail-closed rejection error; cleared to `null` when a later
  /// valid event is accepted.
  StudioException? get lastError => _lastError;

  /// Total count of valid snapshots accepted.
  int get acceptedEventCount => _acceptedEventCount;

  /// Total count of frames or upstream errors rejected fail-closed.
  int get rejectedEventCount => _rejectedEventCount;

  /// Whether [close] has been called.
  bool get isClosed => _closed;

  /// Broadcast stream of validated [ComputeSessionScheduleSnapshot] instances.
  Stream<ComputeSessionScheduleSnapshot> get snapshots =>
      _snapshotController.stream;

  /// Broadcast stream of isolated [StudioException] rejections.
  Stream<StudioException> get errors => _errorController.stream;

  /// Synchronously validates and ingests a single live JSON payload.
  ///
  /// Returns `false` if already closed or if validation fails (preserving the
  /// previous [currentSnapshot]). Returns `true` when accepted.
  bool ingestRawJson(Map<String, Object?> liveJson) {
    if (_closed) return false;
    try {
      final parsed = computeScheduleSnapshotFromLiveJson(liveJson);
      _currentSnapshot = parsed;
      _acceptedEventCount += 1;
      _lastError = null;
      if (!_snapshotController.isClosed) {
        _snapshotController.add(parsed);
      }
      return true;
    } on StudioException catch (error) {
      _recordRejection(error);
      return false;
    }
  }

  void _handleUpstreamError(Object error, StackTrace stackTrace) {
    if (_closed) return;
    final studioError = error is StudioException
        ? error
        : StudioException('COMPUTE_LIVE_STREAM_ERROR', error.toString());
    _recordRejection(studioError);
  }

  void _recordRejection(StudioException error) {
    _rejectedEventCount += 1;
    _lastError = error;
    if (!_closed && !_errorController.isClosed) {
      _errorController.add(error);
    }
  }

  /// Idempotently cancels the upstream subscription and closes broadcast
  /// streams so no further events are emitted.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _subscription?.cancel();
    _subscription = null;
    await _snapshotController.close();
    await _errorController.close();
  }
}
