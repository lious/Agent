/// Handle allocate/release ledger used by every thin native bridge.
/// This library does not import dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

enum HwHandleKind {
  cvPixelBuffer,
  cfTypeRef,
  metalTexture,
  surface,
  jniRef,
  aaudioSink,
  comUnknown,
  d3d11Texture,
  dmaBufFd,
  pipeWirePort,
  vaapiSurface,
}

final class HwHandle {
  HwHandle({
    required this.id,
    required this.kind,
    required this.sessionId,
    this.threadToken,
    this.generation = 0,
  });

  final String id;
  final HwHandleKind kind;
  final String sessionId;
  final int? threadToken;
  final int generation;
  var released = false;
}

/// Tracks native-style handles. Enforces single-release, reports live
/// counts, and never invents a successful double-free.
final class HwResourceLedger {
  final _handles = <String, HwHandle>{};
  var _sequence = 0;
  var _releasedCount = 0;
  var _doubleReleaseAttempts = 0;

  int get liveCount =>
      _handles.values.where((handle) => !handle.released).length;
  int get releasedCount => _releasedCount;
  int get doubleReleaseAttempts => _doubleReleaseAttempts;
  int get allocationCount => _sequence;

  int liveCountWhere({HwHandleKind? kind, String? sessionId}) {
    return _handles.values.where((handle) {
      if (handle.released) return false;
      if (kind != null && handle.kind != kind) return false;
      if (sessionId != null && handle.sessionId != sessionId) return false;
      return true;
    }).length;
  }

  HwHandle allocate(
    HwHandleKind kind, {
    required String sessionId,
    int? threadToken,
    int generation = 0,
  }) {
    _sequence += 1;
    final handle = HwHandle(
      id: '${kind.name}:$_sequence',
      kind: kind,
      sessionId: sessionId,
      threadToken: threadToken,
      generation: generation,
    );
    _handles[handle.id] = handle;
    return handle;
  }

  HwHandle require(String id, {int? threadToken}) {
    final handle = _handles[id];
    if (handle == null) {
      throw StudioException(hwHandleUnknown, id);
    }
    if (handle.released) {
      _doubleReleaseAttempts += 1;
      throw StudioException(hwHandleDoubleRelease, id);
    }
    if (threadToken != null &&
        handle.threadToken != null &&
        handle.threadToken != threadToken) {
      throw StudioException(hwComThreadAffinity, id);
    }
    return handle;
  }

  void release(String id, {int? threadToken}) {
    final handle = require(id, threadToken: threadToken);
    handle.released = true;
    _releasedCount += 1;
  }

  void releaseSession(String sessionId, {int? threadToken}) {
    final live = [
      for (final handle in _handles.values)
        if (!handle.released && handle.sessionId == sessionId) handle,
    ];
    for (final handle in live) {
      release(handle.id, threadToken: threadToken);
    }
  }

  void assertNoLiveHandles({String? sessionId}) {
    final live = liveCountWhere(sessionId: sessionId);
    if (live != 0) {
      throw StudioException('HW_HANDLE_LEAK', '$live');
    }
  }
}
