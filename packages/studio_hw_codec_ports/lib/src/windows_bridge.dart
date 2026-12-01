/// I-018 Windows D3D11 / Media Foundation / WASAPI thin bridge contract.
/// This is not a real D3D11/MFT runtime and does not mark I-018
/// complete. This library does not import dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'ledger.dart';
import 'policy.dart';
import 'port.dart';

enum WindowsTexturePath { nv12, cpuCopy }

final class WindowsD3d11MfBridge implements HwCodecPort {
  WindowsD3d11MfBridge({
    this.texturePath = WindowsTexturePath.nv12,
    this.threadToken = 1,
    HwResourceLedger? ledger,
  }) : ledger = ledger ?? HwResourceLedger();

  final WindowsTexturePath texturePath;
  final int threadToken;
  @override
  final HwResourceLedger ledger;
  @override
  final platform = HwPortPlatform.windows;

  final _sessions = <String, HwSession>{};
  var _ids = 0;
  var deviceGeneration = 0;
  var deviceReset = false;

  bool get reportsCpuCopy => texturePath == WindowsTexturePath.cpuCopy;
  bool get reportsNv12 => texturePath == WindowsTexturePath.nv12;

  @override
  HwSessionState stateOf(String sessionId) =>
      _sessions[sessionId]?.state ?? HwSessionState.idle;

  @override
  String openSession({String? sessionId}) {
    final id = sessionId ?? 'windows-${++_ids}';
    final session = _sessions[id] ?? HwSession(id);
    session.state = HwSessionState.open;
    session.generation = deviceGeneration;
    _sessions[id] = session;
    ledger.allocate(
      HwHandleKind.d3d11Texture,
      sessionId: id,
      threadToken: threadToken,
      generation: deviceGeneration,
    );
    ledger.allocate(
      HwHandleKind.comUnknown,
      sessionId: id,
      threadToken: threadToken,
      generation: deviceGeneration,
    );
    return id;
  }

  HwHandle acquireTexture(String sessionId) {
    _require(sessionId);
    return ledger.allocate(
      HwHandleKind.d3d11Texture,
      sessionId: sessionId,
      threadToken: threadToken,
      generation: deviceGeneration,
    );
  }

  void releaseOnThread(String handleId, {required int threadToken}) {
    final handle = ledger.require(handleId, threadToken: threadToken);
    if (deviceReset && handle.generation != deviceGeneration) {
      throw StudioException(d3d11DeviceResetStaleTexture, handleId);
    }
    ledger.release(handleId, threadToken: threadToken);
  }

  HwEncodeResult encodeFrame(String sessionId, {String? textureId}) {
    final session = _require(sessionId);
    if (textureId != null) {
      final handle = ledger.require(textureId, threadToken: threadToken);
      if (deviceReset && handle.generation != deviceGeneration) {
        throw StudioException(d3d11DeviceResetStaleTexture, textureId);
      }
    }
    session.state = HwSessionState.running;
    session.publishedOutputs += 1;
    return HwEncodeResult(
      published: true,
      bytes: 128,
      executionPath: reportsCpuCopy
          ? HwExecutionPath.cpuFallback
          : HwExecutionPath.hardware,
      fallbackReason: reportsCpuCopy
          ? 'Explicit CPU copy path (NV12 hardware texture unavailable).'
          : null,
    );
  }

  /// D3D11 device reset invalidates previously allocated textures.
  void resetDevice() {
    deviceReset = true;
    deviceGeneration += 1;
    for (final session in _sessions.values) {
      if (session.state == HwSessionState.closed ||
          session.state == HwSessionState.canceled) {
        continue;
      }
      session.generation = deviceGeneration;
    }
  }

  @override
  void cancel(String sessionId) {
    final session = _require(sessionId);
    ledger.releaseSession(sessionId, threadToken: threadToken);
    session.state = HwSessionState.canceled;
  }

  @override
  void close(String sessionId) {
    final session = _require(sessionId);
    ledger.releaseSession(sessionId, threadToken: threadToken);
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
