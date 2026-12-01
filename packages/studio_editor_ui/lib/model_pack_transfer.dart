/// Web-safe official pack transfer, disk-space preflight, and uninstall
/// progress. This library does not import dart:io, does not invent
/// V-017 digests, and does not block manual editing.
/// Official V-017 remainingAcceptance stays exactly:
/// 4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。
/// Official V-025 remainingAcceptance stays exactly:
/// 已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

import 'ai_workbench_actions.dart';
import 'model_pack_manager.dart';

/// Official store rule uses remaining bytes only. A host may raise
/// [headroomBytes] without changing the canonical insufficiency code
/// MODEL_PACK_DISK_INSUFFICIENT. V-017 ungated installs refuse with
/// GATED_TOKEN_REQUIRED. Web binds a delegate that reports
/// LOCAL_RUNTIME_UNAVAILABLE.
const officialPackTransferHeadroomBytes = 0;

enum ModelPackTransferPhase {
  idle,
  checkingDisk,
  downloading,
  paused,
  verifying,
  uninstalling,
  failed,
}

final class ModelPackTransferProgress {
  const ModelPackTransferProgress({
    required this.packId,
    required this.phase,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.resumedFromBytes = 0,
    this.availableDiskBytes,
    this.requiredDiskBytes,
    this.reclaimedBytes,
    this.errorCode,
    this.message = '',
  });

  final String packId;
  final ModelPackTransferPhase phase;
  final int downloadedBytes, totalBytes, resumedFromBytes;
  final int? availableDiskBytes, requiredDiskBytes, reclaimedBytes;
  final String? errorCode;
  final String message;

  double get fraction {
    if (totalBytes <= 0) return 0;
    final value = downloadedBytes / totalBytes;
    if (value < 0) return 0;
    if (value > 1) return 1;
    return value;
  }

  ModelPackTransferProgress copyWith({
    ModelPackTransferPhase? phase,
    int? downloadedBytes,
    int? totalBytes,
    int? resumedFromBytes,
    int? availableDiskBytes,
    int? requiredDiskBytes,
    int? reclaimedBytes,
    String? errorCode,
    String? message,
    bool clearError = false,
  }) {
    return ModelPackTransferProgress(
      packId: packId,
      phase: phase ?? this.phase,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      resumedFromBytes: resumedFromBytes ?? this.resumedFromBytes,
      availableDiskBytes: availableDiskBytes ?? this.availableDiskBytes,
      requiredDiskBytes: requiredDiskBytes ?? this.requiredDiskBytes,
      reclaimedBytes: reclaimedBytes ?? this.reclaimedBytes,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      message: message ?? this.message,
    );
  }
}

/// Host-side install / resume / uninstall. Desktop binds a real store;
/// Web binds [WebModelPackTransferUnavailableDelegate].
abstract class ModelPackTransferDelegate {
  Future<int> probeAvailableDiskBytes();
  int stagedBytes(String packId);
  int totalBytes(String packId);
  Future<void> installOrResume({
    required String packId,
    required void Function(ModelPackTransferProgress progress) onProgress,
    required Future<void> cancelled,
    required Future<void> paused,
  });
  Future<void> cancelTransfer(String packId);
  Future<int> uninstallPack(String packId);
}

/// Honest Web fallback. Never claims local disk access or a completed
/// official install.
final class WebModelPackTransferUnavailableDelegate
    implements ModelPackTransferDelegate {
  const WebModelPackTransferUnavailableDelegate();

  Never _unavailable() {
    throw const StudioException(localRuntimeUnavailable, 'web-pack-transfer');
  }

  @override
  Future<int> probeAvailableDiskBytes() async => _unavailable();

  @override
  int stagedBytes(String packId) => 0;

  @override
  int totalBytes(String packId) => 0;

  @override
  Future<void> installOrResume({
    required String packId,
    required void Function(ModelPackTransferProgress progress) onProgress,
    required Future<void> cancelled,
    required Future<void> paused,
  }) async =>
      _unavailable();

  @override
  Future<void> cancelTransfer(String packId) async => _unavailable();

  @override
  Future<int> uninstallPack(String packId) async => _unavailable();
}

/// Business-layer transfer controller. Disk preflight runs before any
/// install/resume. Manual editing stays available.
final class EditorModelPackTransferController extends ChangeNotifier {
  EditorModelPackTransferController({
    required this.catalog,
    required this.delegate,
    this.headroomBytes = officialPackTransferHeadroomBytes,
  }) {
    if (headroomBytes < 0) {
      throw const StudioException('INVALID_ID', 'headroomBytes');
    }
  }

  final EditorModelCatalogController catalog;
  final ModelPackTransferDelegate delegate;
  final int headroomBytes;

  final _progress = <String, ModelPackTransferProgress>{};
  var transferInvocationCount = 0;
  int? lastReclaimedBytes;
  int? lastAvailableDiskBytes;
  String? lastErrorCode;
  String? _activePackId;
  Completer<void>? _cancel;
  Completer<void>? _pause;

  bool get manualEditingAvailable => true;
  bool get isBusy => _activePackId != null;
  Iterable<ModelPackTransferProgress> get transfers => _progress.values;

  ModelPackTransferProgress progressFor(String packId) {
    return _progress[packId] ??
        ModelPackTransferProgress(
          packId: packId,
          phase: ModelPackTransferPhase.idle,
        );
  }

  Future<void> installOrResume(String packId) async {
    lastErrorCode = null;
    if (packId == v017CatalogId || catalog.entryFor(packId).gated) {
      _fail(
        packId,
        gatedTokenRequired,
        'V-017 stays gated and unpinned. Official digests are not invented.',
        transferred: 0,
      );
      return;
    }
    if (!officialEditorPinnedPackIds.contains(packId)) {
      _fail(packId, 'INVALID_ID', 'Unknown official pack id.', transferred: 0);
      return;
    }
    if (_activePackId != null) {
      _fail(
        packId,
        modelPackBusy,
        'Another pack transfer is already running.',
        transferred: 0,
      );
      return;
    }
    final total = _totalBytes(packId);
    final staged = _clamp(delegate.stagedBytes(packId), total);
    _activePackId = packId;
    _cancel = Completer<void>();
    _pause = Completer<void>();
    _set(
      ModelPackTransferProgress(
        packId: packId,
        phase: ModelPackTransferPhase.checkingDisk,
        downloadedBytes: staged,
        totalBytes: total,
        resumedFromBytes: staged,
      ),
    );
    try {
      final available = await delegate.probeAvailableDiskBytes();
      lastAvailableDiskBytes = available;
      final remaining = total <= staged ? 0 : total - staged;
      final required = remaining + headroomBytes;
      _set(
        progressFor(packId).copyWith(
          availableDiskBytes: available,
          requiredDiskBytes: required,
          downloadedBytes: staged,
          resumedFromBytes: staged,
        ),
      );
      if (available < required) {
        _fail(
          packId,
          modelPackDiskInsufficient,
          'Need $required bytes, available $available.',
          transferred: 0,
          available: available,
          required: required,
          resumedFrom: staged,
          total: total,
        );
        return;
      }
      _set(
        progressFor(packId).copyWith(
          phase: ModelPackTransferPhase.downloading,
          clearError: true,
        ),
      );
      transferInvocationCount++;
      await delegate.installOrResume(
        packId: packId,
        cancelled: _cancel!.future,
        paused: _pause!.future,
        onProgress: (update) {
          if (_activePackId != packId) return;
          final current = progressFor(packId);
          _set(
            current.copyWith(
              phase: ModelPackTransferPhase.downloading,
              downloadedBytes: update.downloadedBytes,
              totalBytes: update.totalBytes > 0 ? update.totalBytes : total,
              resumedFromBytes: update.resumedFromBytes,
            ),
          );
        },
      );
      if (_cancel!.isCompleted || _pause!.isCompleted) {
        _set(
          progressFor(packId).copyWith(
            phase: ModelPackTransferPhase.paused,
            message: _cancel!.isCompleted
                ? 'Canceled. Staging remains resumable.'
                : 'Paused. Staging remains resumable.',
          ),
        );
        return;
      }
      _set(progressFor(packId).copyWith(phase: ModelPackTransferPhase.verifying));
      catalog.setPackStatus(packId, ModelPackUiStatus.ready);
      _set(
        progressFor(packId).copyWith(
          phase: ModelPackTransferPhase.idle,
          downloadedBytes: _totalBytes(packId),
          message: 'Installed.',
          clearError: true,
        ),
      );
    } catch (error) {
      final interrupted = error is StudioException &&
          error.code == modelPackTransferInterrupted &&
          ((_cancel?.isCompleted ?? false) || (_pause?.isCompleted ?? false));
      if (interrupted) {
        _set(
          progressFor(packId).copyWith(
            phase: ModelPackTransferPhase.paused,
            message: (_cancel?.isCompleted ?? false)
                ? 'Canceled. Staging remains resumable.'
                : 'Paused. Staging remains resumable.',
          ),
        );
        return;
      }
      final code = error is StudioException ? error.code : modelPackTransferInterrupted;
      final previous = catalog.entryFor(packId).status;
      if (previous == ModelPackUiStatus.ready) {
        // Keep the already-installed pack.
      } else if (previous != ModelPackUiStatus.installed) {
        catalog.setPackStatus(packId, ModelPackUiStatus.notInstalled);
      }
      _fail(
        packId,
        code,
        'Transfer failed. Previous install state was kept.',
        transferred: progressFor(packId).downloadedBytes,
        resumedFrom: progressFor(packId).resumedFromBytes,
        total: _totalBytes(packId),
        available: lastAvailableDiskBytes,
        required: progressFor(packId).requiredDiskBytes,
      );
    } finally {
      if (_activePackId == packId) {
        _activePackId = null;
        _cancel = null;
        _pause = null;
      }
    }
  }

  Future<void> pause() async {
    final packId = _activePackId;
    if (packId == null) return;
    if (!(_pause?.isCompleted ?? true)) {
      _pause!.complete();
    }
    await delegate.cancelTransfer(packId);
  }

  Future<void> cancel() async {
    final packId = _activePackId;
    if (packId == null) return;
    if (!(_cancel?.isCompleted ?? true)) {
      _cancel!.complete();
    }
    await delegate.cancelTransfer(packId);
  }

  Future<void> uninstall(String packId) async {
    lastErrorCode = null;
    if (packId == v017CatalogId || catalog.entryFor(packId).gated) {
      _fail(
        packId,
        gatedTokenRequired,
        'V-017 has no official installed pack to uninstall.',
        transferred: 0,
      );
      return;
    }
    if (_activePackId != null) {
      _fail(packId, modelPackBusy, 'A transfer is running.', transferred: 0);
      return;
    }
    final previous = catalog.entryFor(packId).status;
    if (previous != ModelPackUiStatus.installed &&
        previous != ModelPackUiStatus.ready) {
      _fail(
        packId,
        modelNotInstalled,
        'Pack is not installed.',
        transferred: 0,
      );
      return;
    }
    _activePackId = packId;
    _set(
      progressFor(packId).copyWith(
        phase: ModelPackTransferPhase.uninstalling,
        clearError: true,
      ),
    );
    try {
      final reclaimed = await delegate.uninstallPack(packId);
      lastReclaimedBytes = reclaimed;
      catalog.setPackStatus(packId, ModelPackUiStatus.notInstalled);
      try {
        lastAvailableDiskBytes = await delegate.probeAvailableDiskBytes();
      } catch (_) {}
      _set(
        ModelPackTransferProgress(
          packId: packId,
          phase: ModelPackTransferPhase.idle,
          reclaimedBytes: reclaimed,
          availableDiskBytes: lastAvailableDiskBytes,
          message: 'Uninstalled. Reclaimed $reclaimed bytes.',
        ),
      );
    } catch (error) {
      final code = error is StudioException ? error.code : 'AI_ACTION_FAILED';
      catalog.setPackStatus(packId, previous);
      _fail(
        packId,
        code,
        'Uninstall failed. Previous install state was kept.',
        transferred: 0,
      );
    } finally {
      if (_activePackId == packId) _activePackId = null;
    }
  }

  int _totalBytes(String packId) {
    final listed = catalog.entryFor(packId).sizeBytes;
    if (listed != null && listed > 0) return listed;
    final fromDelegate = delegate.totalBytes(packId);
    return fromDelegate > 0 ? fromDelegate : 0;
  }

  int _clamp(int value, int total) {
    if (value < 0) return 0;
    if (total > 0 && value > total) return total;
    return value;
  }

  void _set(ModelPackTransferProgress progress) {
    _progress[progress.packId] = progress;
    notifyListeners();
  }

  void _fail(
    String packId,
    String code,
    String message, {
    required int transferred,
    int? available,
    int? required,
    int? resumedFrom,
    int? total,
  }) {
    lastErrorCode = code;
    final current = progressFor(packId);
    _set(
      ModelPackTransferProgress(
        packId: packId,
        phase: ModelPackTransferPhase.failed,
        downloadedBytes: transferred,
        totalBytes: total ?? current.totalBytes,
        resumedFromBytes: resumedFrom ?? current.resumedFromBytes,
        availableDiskBytes: available ?? current.availableDiskBytes,
        requiredDiskBytes: required ?? current.requiredDiskBytes,
        reclaimedBytes: current.reclaimedBytes,
        errorCode: code,
        message: message,
      ),
    );
    notifyListeners();
  }
}
