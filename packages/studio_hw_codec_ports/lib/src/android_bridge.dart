/// I-017 Android MediaCodec / Surface / JNI / AAudio thin bridge
/// contract. This is not a real MediaCodec runtime and does not mark
/// I-017 complete. This library does not import dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'ledger.dart';
import 'policy.dart';
import 'port.dart';

final class AndroidMediaCodecBridge implements HwCodecPort {
  AndroidMediaCodecBridge({HwResourceLedger? ledger})
    : ledger = ledger ?? HwResourceLedger();

  @override
  final HwResourceLedger ledger;
  @override
  final platform = HwPortPlatform.android;

  final _sessions = <String, HwSession>{};
  var _ids = 0;
  var deviceLost = false;
  var emptyOutputsPublished = 0;
  var recoveries = 0;

  static const reopenTarget = 10;

  @override
  HwSessionState stateOf(String sessionId) =>
      _sessions[sessionId]?.state ?? HwSessionState.idle;

  int reopenCountOf(String sessionId) => _sessions[sessionId]?.reopenCount ?? 0;

  int publishedOutputsOf(String sessionId) =>
      _sessions[sessionId]?.publishedOutputs ?? 0;

  @override
  String openSession({String? sessionId}) {
    if (deviceLost) {
      throw const StudioException(deviceLostRecoverable, 'open');
    }
    final id = sessionId ?? 'android-${++_ids}';
    final existing = _sessions[id];
    final session = existing ?? HwSession(id);
    session.state = HwSessionState.open;
    session.generation += 1;
    if (existing != null) session.reopenCount += 1;
    _sessions[id] = session;
    ledger.allocate(HwHandleKind.surface, sessionId: id);
    ledger.allocate(HwHandleKind.jniRef, sessionId: id);
    ledger.allocate(HwHandleKind.aaudioSink, sessionId: id);
    return id;
  }

  HwEncodeResult encodeFrame(
    String sessionId, {
    int bytes = 128,
    bool fail = false,
  }) {
    final session = _require(sessionId);
    if (deviceLost) {
      session.state = HwSessionState.deviceLost;
      throw const StudioException(deviceLostRecoverable, 'encode');
    }
    if (fail) {
      session.state = HwSessionState.failed;
      // Fail closed: no empty output is published.
      return const HwEncodeResult(
        published: false,
        bytes: 0,
        completed: false,
        statusCode: emptyExportPublishForbidden,
      );
    }
    session.state = HwSessionState.running;
    session.publishedOutputs += 1;
    return HwEncodeResult(
      published: true,
      bytes: bytes,
      executionPath: HwExecutionPath.hardware,
    );
  }

  void notifyDeviceLost() {
    deviceLost = true;
    for (final session in _sessions.values) {
      if (session.state == HwSessionState.closed ||
          session.state == HwSessionState.canceled) {
        continue;
      }
      session.state = HwSessionState.deviceLost;
      ledger.releaseSession(session.id);
    }
  }

  /// Recovers from a device-lost event. Existing sessions must be
  /// re-opened; leaked JNI/Surface handles must already be released.
  void recover() {
    if (!deviceLost) return;
    deviceLost = false;
    recoveries += 1;
    for (final session in _sessions.values) {
      if (session.state == HwSessionState.deviceLost) {
        session.state = HwSessionState.idle;
      }
    }
  }

  /// Re-opens the same session [reopenTarget] times (1080p30 lifecycle).
  void reopenCycle(String sessionId, {int times = reopenTarget}) {
    openSession(sessionId: sessionId);
    encodeFrame(sessionId);
    for (var i = 0; i < times; i++) {
      close(sessionId);
      openSession(sessionId: sessionId);
      encodeFrame(sessionId);
    }
  }

  @override
  void cancel(String sessionId) {
    final session = _require(sessionId);
    ledger.releaseSession(sessionId);
    session.state = HwSessionState.canceled;
  }

  @override
  void close(String sessionId) {
    final session = _require(sessionId);
    ledger.releaseSession(sessionId);
    session.state = HwSessionState.closed;
  }

  HwSession _require(String sessionId) {
    final session = _sessions[sessionId];
    if (session == null) {
      throw StudioException('INVALID_ID', sessionId);
    }
    return session;
  }
}
