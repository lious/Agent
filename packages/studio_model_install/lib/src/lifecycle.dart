import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'installer.dart';
import 'memory.dart';

/// Official pointer states. Install on disk is independent; a pack
/// that is installed but has no held pointer is [unload].
enum ModelPointerState { load, ready, drain, unload }

final class _Pointer {
  _Pointer(this.account);

  final ModelMemoryAccount account;
  ModelPointerState state = ModelPointerState.load;
  int busy = 0;
}

/// Shared generic pointer lifecycle and memory-budget admission.
/// This is not a real inference runtime and does not map weights into
/// process memory.
final class ModelPackLifecycle implements ModelReadyGate {
  ModelPackLifecycle({
    required this.installer,
    required this.memoryBudgetBytes,
  }) {
    if (memoryBudgetBytes < 0) {
      throw const StudioException('INVALID_ID', 'memoryBudgetBytes');
    }
  }

  final ModelPackInstaller installer;
  final int memoryBudgetBytes;
  final Map<String, _Pointer> _pointers = {};

  int get reservedPeakRam => _pointers.values.fold(
    0,
    (total, pointer) => total + pointer.account.peakRamBytes,
  );

  ModelPointerState state(String packId) =>
      _pointers[packId]?.state ?? ModelPointerState.unload;

  bool isBusy(String packId) => (_pointers[packId]?.busy ?? 0) > 0;

  int busyCount(String packId) => _pointers[packId]?.busy ?? 0;

  ModelMemoryAccount? account(String packId) => _pointers[packId]?.account;

  @override
  List<String> notReadyPackIds(Iterable<String> required) => [
    for (final id in required)
      if (state(id) != ModelPointerState.ready) id,
  ];

  @override
  void requireReadyAll(Iterable<String> required) {
    final missing = notReadyPackIds(required);
    if (missing.isNotEmpty) {
      throw StudioException(modelPackNotReady, missing.join(','));
    }
  }

  void load(String packId, ModelMemoryAccount account) {
    installer.requireInstalled(packId);
    final current = state(packId);
    if (current != ModelPointerState.unload) {
      throw StudioException(modelPackIllegalState, packId);
    }
    if (reservedPeakRam + account.peakRamBytes > memoryBudgetBytes) {
      throw StudioException(modelPackMemoryInsufficient, packId);
    }
    _pointers[packId] = _Pointer(account);
  }

  void markReady(String packId) {
    final pointer = _requirePointer(packId);
    if (pointer.state != ModelPointerState.load) {
      throw StudioException(modelPackIllegalState, packId);
    }
    pointer.state = ModelPointerState.ready;
  }

  void beginUse(String packId) {
    final pointer = _requirePointer(packId);
    if (pointer.state != ModelPointerState.ready) {
      throw StudioException(modelPackNotReady, packId);
    }
    pointer.busy += 1;
  }

  void endUse(String packId) {
    final pointer = _requirePointer(packId);
    if (pointer.busy <= 0) {
      throw StudioException(modelPackIllegalState, packId);
    }
    pointer.busy -= 1;
  }

  void drain(String packId) {
    final pointer = _requirePointer(packId);
    if (pointer.state == ModelPointerState.drain) {
      return;
    }
    if (pointer.state != ModelPointerState.ready) {
      throw StudioException(modelPackIllegalState, packId);
    }
    pointer.state = ModelPointerState.drain;
  }

  void unload(String packId) {
    final pointer = _pointers[packId];
    if (pointer == null) {
      return;
    }
    if (pointer.busy > 0) {
      throw StudioException(modelPackBusy, packId);
    }
    if (pointer.state == ModelPointerState.ready) {
      throw StudioException(modelPackIllegalState, packId);
    }
    _pointers.remove(packId);
  }

  _Pointer _requirePointer(String packId) {
    final pointer = _pointers[packId];
    if (pointer == null) {
      throw StudioException(modelPackNotReady, packId);
    }
    return pointer;
  }
}
