import 'dart:async';

import 'compute_session_diagnostics_wire_codec.dart';

/// Immutable snapshot of verified remote peer diagnostics cached by
/// [ComputeSessionDiagnosticsRemoteReceiver].
final class ComputeSessionDiagnosticsRemoteState {
  ComputeSessionDiagnosticsRemoteState({
    required this.sessionId,
    required Map<String, ComputeSessionDiagnosticsWireEnvelope> latestBySender,
    required Map<String, int> highWaterSequenceBySender,
    required this.acceptedEnvelopeCount,
    required this.rejectedEnvelopeCount,
    required this.lastRejectionErrorCode,
    required this.lastRejectionReason,
    required this.isClosed,
  }) : latestBySender =
           Map<String, ComputeSessionDiagnosticsWireEnvelope>.unmodifiable(
             Map<String, ComputeSessionDiagnosticsWireEnvelope>.from(
               latestBySender,
             ),
           ),
       highWaterSequenceBySender = Map<String, int>.unmodifiable(
         Map<String, int>.from(highWaterSequenceBySender),
       );

  final String sessionId;
  final Map<String, ComputeSessionDiagnosticsWireEnvelope> latestBySender;
  final Map<String, int> highWaterSequenceBySender;
  final int acceptedEnvelopeCount;
  final int rejectedEnvelopeCount;
  final String? lastRejectionErrorCode;
  final String? lastRejectionReason;
  final bool isClosed;
}

/// Pure-Dart Web-safe stateful remote diagnostics receiver with per-sender
/// monotonic replay protection and fail-closed tamper verification.
final class ComputeSessionDiagnosticsRemoteReceiver {
  static const String receiverClosedErrorCode = 'RECEIVER_CLOSED';

  ComputeSessionDiagnosticsRemoteReceiver({required String sessionId})
    : sessionId = _requireNonEmptySessionId(sessionId) {
    _state = _buildState();
  }

  final String sessionId;
  final Map<String, ComputeSessionDiagnosticsWireEnvelope> _latestBySender =
      <String, ComputeSessionDiagnosticsWireEnvelope>{};
  final Map<String, int> _highWaterSequenceBySender = <String, int>{};
  final StreamController<ComputeSessionDiagnosticsRemoteState> _controller =
      StreamController<ComputeSessionDiagnosticsRemoteState>.broadcast();

  int _acceptedEnvelopeCount = 0;
  int _rejectedEnvelopeCount = 0;
  String? _lastRejectionErrorCode;
  String? _lastRejectionReason;
  bool _isClosed = false;
  late ComputeSessionDiagnosticsRemoteState _state;

  ComputeSessionDiagnosticsRemoteState get state => _state;

  Stream<ComputeSessionDiagnosticsRemoteState> get states => _controller.stream;

  ComputeSessionDiagnosticsWireDecodeResult ingestWireMap(
    Map<String, Object?> raw,
  ) {
    if (_isClosed) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode: receiverClosedErrorCode,
        reason: 'Remote diagnostics receiver is closed.',
      );
    }

    final rawSender = raw['senderPeerId'];
    final normalizedSender =
        rawSender is String && rawSender.trim().isNotEmpty
            ? rawSender.trim()
            : null;
    final lastSeq =
        normalizedSender != null
            ? _highWaterSequenceBySender[normalizedSender]
            : null;

    final result = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
      raw,
      expectedSessionId: sessionId,
      lastAcceptedSequenceNumber: lastSeq,
    );

    if (result.isValid) {
      final envelope = result.envelope!;
      _latestBySender[envelope.senderPeerId] = envelope;
      _highWaterSequenceBySender[envelope.senderPeerId] =
          envelope.sequenceNumber;
      _acceptedEnvelopeCount += 1;
    } else {
      _rejectedEnvelopeCount += 1;
      _lastRejectionErrorCode = result.errorCode;
      _lastRejectionReason = result.reason;
    }

    _publishState();
    return result;
  }

  bool evictSender(
    String senderPeerId, {
    bool preserveReplayWatermark = true,
  }) {
    if (_isClosed) {
      return false;
    }
    final key = senderPeerId.trim();
    if (key.isEmpty) {
      return false;
    }
    final removedLatest = _latestBySender.remove(key) != null;
    final removedWatermark =
        !preserveReplayWatermark &&
        _highWaterSequenceBySender.remove(key) != null;
    if (!removedLatest && !removedWatermark) {
      return false;
    }
    _publishState();
    return true;
  }

  Future<void> close() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    _state = _buildState();
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }

  void _publishState() {
    _state = _buildState();
    if (!_isClosed && !_controller.isClosed && _controller.hasListener) {
      _controller.add(_state);
    }
  }

  ComputeSessionDiagnosticsRemoteState _buildState() =>
      ComputeSessionDiagnosticsRemoteState(
        sessionId: sessionId,
        latestBySender: _latestBySender,
        highWaterSequenceBySender: _highWaterSequenceBySender,
        acceptedEnvelopeCount: _acceptedEnvelopeCount,
        rejectedEnvelopeCount: _rejectedEnvelopeCount,
        lastRejectionErrorCode: _lastRejectionErrorCode,
        lastRejectionReason: _lastRejectionReason,
        isClosed: _isClosed,
      );

  static String _requireNonEmptySessionId(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        value,
        'sessionId',
        'sessionId must be non-empty.',
      );
    }
    return trimmed;
  }
}
