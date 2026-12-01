/// I-016 Apple VideoToolbox / AVFoundation / CoreAudio thin bridge
/// contract. This is not a real VideoToolbox runtime and does not mark
/// I-016 complete. This library does not import dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'ledger.dart';
import 'policy.dart';
import 'port.dart';

enum AppleRuntime { ios, ipados, macos }

enum AppleCodecBackend { nativeAvfoundation, ffmpegLgplVideotoolbox }

/// iOS/iPadOS uses a thin native AVFoundation / VideoToolbox /
/// CoreAudio path and must not statically link FFmpeg LGPL. macOS may
/// use native VideoToolbox or an FFmpeg LGPL `*_videotoolbox` encoder.
final class AppleVideoToolboxBridge implements HwCodecPort {
  AppleVideoToolboxBridge({
    required this.runtime,
    this.backend,
    HwResourceLedger? ledger,
  }) : ledger = ledger ?? HwResourceLedger() {
    if (backend == AppleCodecBackend.ffmpegLgplVideotoolbox &&
        (runtime == AppleRuntime.ios || runtime == AppleRuntime.ipados)) {
      throw const StudioException(
        hwCodecGplForbidden,
        'ios-static-lgpl-forbidden',
      );
    }
  }

  final AppleRuntime runtime;
  final AppleCodecBackend? backend;
  @override
  final HwResourceLedger ledger;
  @override
  final platform = HwPortPlatform.apple;

  final _sessions = <String, HwSession>{};
  var _ids = 0;
  var fakeCompletedOnBackground = false;

  AppleCodecBackend get resolvedBackend {
    if (backend != null) return backend!;
    return runtime == AppleRuntime.macos
        ? AppleCodecBackend.ffmpegLgplVideotoolbox
        : AppleCodecBackend.nativeAvfoundation;
  }

  bool get allowsIosStaticFfmpegLgpl => false;

  @override
  HwSessionState stateOf(String sessionId) =>
      _sessions[sessionId]?.state ?? HwSessionState.idle;

  @override
  String openSession({String? sessionId}) {
    final id = sessionId ?? 'apple-${++_ids}';
    final session = _sessions[id] ?? HwSession(id);
    session.state = HwSessionState.open;
    session.generation += 1;
    _sessions[id] = session;
    ledger.allocate(HwHandleKind.cvPixelBuffer, sessionId: id);
    ledger.allocate(HwHandleKind.cfTypeRef, sessionId: id);
    return id;
  }

  /// Allocate an additional CV/CF handle in the current session pool.
  HwHandle retainPool(String sessionId, HwHandleKind kind) {
    _require(sessionId);
    return ledger.allocate(kind, sessionId: sessionId);
  }

  void releaseHandle(String handleId) => ledger.release(handleId);

  HwEncodeResult encodeFrame(String sessionId, {int bytes = 128}) {
    final session = _require(sessionId);
    if (session.state == HwSessionState.checkpointed) {
      throw const StudioException(backgroundCheckpointSaved, 'encode');
    }
    session.state = HwSessionState.running;
    session.publishedOutputs += 1;
    return HwEncodeResult(
      published: true,
      bytes: bytes,
      executionPath: HwExecutionPath.hardware,
    );
  }

  @override
  void cancel(String sessionId) {
    final session = _require(sessionId);
    ledger.releaseSession(sessionId);
    session.state = HwSessionState.canceled;
    session.publishedOutputs = 0;
  }

  /// Background expiration records a checkpoint and never reports a
  /// fake-completed export.
  HwEncodeResult expireBackground(String sessionId) {
    final session = _require(sessionId);
    ledger.releaseSession(sessionId);
    session.state = HwSessionState.checkpointed;
    fakeCompletedOnBackground = false;
    return const HwEncodeResult(
      published: false,
      bytes: 0,
      completed: false,
      statusCode: backgroundCheckpointSaved,
    );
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
