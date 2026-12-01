/// I-019 Linux VAAPI / GL / PipeWire thin bridge contract. This is not
/// a real VAAPI runtime and does not mark I-019 complete. This library
/// does not import dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'ledger.dart';
import 'policy.dart';
import 'port.dart';

final class LinuxVaapiPipeWireBridge implements HwCodecPort {
  LinuxVaapiPipeWireBridge({
    this.modifierMatches = true,
    this.renderNodePresent = false,
    HwResourceLedger? ledger,
    this.policy = const FfmpegLgplPolicy(),
    this.inventory,
  }) : ledger = ledger ?? HwResourceLedger();

  final bool modifierMatches;
  final bool renderNodePresent;
  final FfmpegLgplPolicy policy;
  final FfmpegBuildInventory? inventory;
  @override
  final HwResourceLedger ledger;
  @override
  final platform = HwPortPlatform.linux;

  final _sessions = <String, HwSession>{};
  var _ids = 0;

  bool get reportsModifierMismatch => !modifierMatches;

  HwCodecSelection? get lastSelection =>
      _sessions.values.isEmpty ? null : _sessions.values.last.selection;

  @override
  HwSessionState stateOf(String sessionId) =>
      _sessions[sessionId]?.state ?? HwSessionState.idle;

  @override
  String openSession({String? sessionId}) {
    final id = sessionId ?? 'linux-${++_ids}';
    final session = _sessions[id] ?? HwSession(id);
    session.state = HwSessionState.open;
    if (inventory != null) {
      session.selection = policy.select(
        inventory: inventory!,
        requestedEncoder: 'h264_vaapi',
        vaapiRenderNodePresent: renderNodePresent && modifierMatches,
      );
    } else if (!renderNodePresent || !modifierMatches) {
      session.selection = HwCodecSelection(
        encoder: 'libopenh264',
        executionPath: HwExecutionPath.cpuFallback,
        fallbackReason: !modifierMatches
            ? 'DMA-BUF modifier mismatch; explicit CPU copy.'
            : 'VAAPI render node absent (/dev/dri/renderD*).',
      );
    } else {
      session.selection = const HwCodecSelection(
        encoder: 'h264_vaapi',
        executionPath: HwExecutionPath.hardware,
      );
    }
    _sessions[id] = session;
    ledger.allocate(HwHandleKind.dmaBufFd, sessionId: id);
    ledger.allocate(HwHandleKind.vaapiSurface, sessionId: id);
    ledger.allocate(HwHandleKind.pipeWirePort, sessionId: id);
    return id;
  }

  HwHandle importDmaBuf(String sessionId, {required int modifier}) {
    _require(sessionId);
    if (!modifierMatches) {
      throw const StudioException(modifierMismatchCpuCopy, 'dmabuf');
    }
    return ledger.allocate(HwHandleKind.dmaBufFd, sessionId: sessionId);
  }

  HwEncodeResult encodeFrame(String sessionId) {
    final session = _require(sessionId);
    final selection = session.selection;
    final cpu =
        selection?.executionPath == HwExecutionPath.cpuFallback ||
        reportsModifierMismatch ||
        !renderNodePresent;
    session.state = HwSessionState.running;
    session.publishedOutputs += 1;
    return HwEncodeResult(
      published: true,
      bytes: 128,
      executionPath: cpu
          ? HwExecutionPath.cpuFallback
          : HwExecutionPath.hardware,
      fallbackReason: cpu
          ? (selection?.fallbackReason ??
                (reportsModifierMismatch
                    ? 'DMA-BUF modifier mismatch; explicit CPU copy.'
                    : 'VAAPI render node absent (/dev/dri/renderD*).'))
          : null,
      statusCode: reportsModifierMismatch ? modifierMismatchCpuCopy : null,
    );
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
