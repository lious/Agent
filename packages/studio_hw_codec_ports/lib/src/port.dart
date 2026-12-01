/// Unified hardware codec port types. This library does not import dart:io
/// and does not claim I-016–I-019 real-device verification.
library;

import 'ledger.dart';
import 'policy.dart';

enum HwPortPlatform { apple, android, windows, linux }

enum HwSessionState {
  idle,
  open,
  running,
  canceled,
  checkpointed,
  failed,
  closed,
  deviceLost,
}

final class HwEncodeResult {
  const HwEncodeResult({
    required this.published,
    required this.bytes,
    this.executionPath = HwExecutionPath.hardware,
    this.fallbackReason,
    this.statusCode,
    this.completed = true,
  });

  final bool published;
  final int bytes;
  final HwExecutionPath executionPath;
  final String? fallbackReason;
  final String? statusCode;
  final bool completed;

  bool get isHardware => executionPath == HwExecutionPath.hardware;
}

/// Thin native-bridge contract shared by the four official platform ports.
abstract class HwCodecPort {
  HwPortPlatform get platform;
  HwResourceLedger get ledger;
  HwSessionState stateOf(String sessionId);
  String openSession({String? sessionId});
  void cancel(String sessionId);
  void close(String sessionId);
}

final class HwSession {
  HwSession(this.id);
  final String id;
  var state = HwSessionState.open;
  var publishedOutputs = 0;
  var reopenCount = 0;
  var generation = 0;
  HwCodecSelection? selection;
}
