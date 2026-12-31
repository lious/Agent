/// Clip effect dependency cascade controller for the background task center.
/// Listens to committed project changes and Undo/Redo history restores,
/// diffs [EffectDependencyGraph] snapshots, marks downstream tasks stale,
/// orchestrates topological-order AI reruns using upstream artifacts, guards
/// against stale in-flight writebacks via monotonic versions, and reuses
/// cached artifacts on Undo/Redo without generating extra undo entries.
///
/// Web-safe: zero dart:io, zero dart:ffi, zero dart:isolate, zero dart:html,
/// zero DateTime.now, zero Timer.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'professional_workbench_controller.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'cascade_keyframe_raster_3panels_i18n.dart';
import 'workbench_session.dart';

/// Status of a node in the clip effect dependency chain UI.
enum EffectCascadeNodeStatus {
  upToDate,
  stale,
  queued,
  running,
  failed,
  upstreamUnavailable,
  processorUnavailable;

  CascadeStatusKey get statusKey => switch (this) {
    EffectCascadeNodeStatus.upToDate => CascadeStatusKey.upToDate,
    EffectCascadeNodeStatus.stale => CascadeStatusKey.stale,
    EffectCascadeNodeStatus.queued => CascadeStatusKey.queued,
    EffectCascadeNodeStatus.running => CascadeStatusKey.running,
    EffectCascadeNodeStatus.failed => CascadeStatusKey.failed,
    EffectCascadeNodeStatus.upstreamUnavailable =>
      CascadeStatusKey.upstreamUnavailable,
    EffectCascadeNodeStatus.processorUnavailable =>
      CascadeStatusKey.processorUnavailable,
  };

  String labelForLocale(StudioUiLocale locale) =>
      CascadeKeyframeRaster3PanelsStrings.forLocale(
        locale,
      ).cascadeStatusLabel(statusKey);

  String get labelZh => labelForLocale(StudioUiLocale.zhHans);
}

/// Read-only view of one node in a clip's effect dependency chain.
final class EffectCascadeNodeView {
  const EffectCascadeNodeView({
    required this.nodeId,
    required this.clipId,
    required this.stage,
    required this.labelZh,
    required this.topologicalIndex,
    required this.status,
    required this.inputFingerprint,
    required this.inputVersion,
    required this.dependsOn,
    this.staleReason,
    this.upstreamLabelZh,
    this.artifactPath,
    this.lastJobId,
    this.errorCode,
  });

  final String nodeId;
  final String clipId;
  final EffectDependencyStage stage;
  final String labelZh;
  final int topologicalIndex;
  final EffectCascadeNodeStatus status;
  final String inputFingerprint;
  final int inputVersion;
  final List<String> dependsOn;
  final String? staleReason;
  final String? upstreamLabelZh;
  final String? artifactPath;
  final String? lastJobId;
  final String? errorCode;
}

final class _CachedNodeResult {
  const _CachedNodeResult({
    required this.inputFingerprint,
    this.artifactPath,
    this.jobId,
    this.upstreamArtifacts = const {},
  });

  final String inputFingerprint;
  final String? artifactPath;
  final String? jobId;
  final Map<String, String?> upstreamArtifacts;
}

final class _NodeRuntimeState {
  EffectCascadeNodeStatus status = EffectCascadeNodeStatus.upToDate;
  int version = 0;
  String inputFingerprint = '';
  String? staleReason;
  String? upstreamLabelZh;
  String? artifactPath;
  String? lastJobId;
  String? errorCode;
  int runSerial = 0;
  final Map<String, _CachedNodeResult> completedByFingerprint = {};
}

/// Coordinates per-clip effect dependency invalidation and topological reruns.
class EffectDependencyCascadeController extends ChangeNotifier {
  EffectDependencyCascadeController({
    required this.session,
    required this.controller,
    EffectChainProcessor? processor,
    bool autoRerunEnabled = true,
  }) {
    _autoRerunEnabled = autoRerunEnabled;
    _processor = processor;
    _boundDraftId = session.boundDraftId;
    _boundGeneration = session.projectGeneration;
    _lastCommittedGraph = _buildCurrentGraph();
    _syncRuntimeFromGraph(_lastCommittedGraph!);
    session.addListener(_onSessionChanged);
    session.addBackgroundSchedulerReconciler(_onProjectResetSignal);
  }

  final DesktopWorkbenchSession session;
  final ProfessionalWorkbenchController controller;

  EffectChainProcessor? _processor;
  EffectChainProcessor? get processor => _processor;

  bool _autoRerunEnabled = true;
  bool get autoRerunEnabled => _autoRerunEnabled;
  set autoRerunEnabled(bool value) {
    if (_autoRerunEnabled == value) return;
    _autoRerunEnabled = value;
    if (!value) {
      _pending.removeWhere((_, manual) => !manual);
      for (final rt in _runtimeByNodeId.values) {
        if (rt.status == EffectCascadeNodeStatus.queued) {
          rt.status = EffectCascadeNodeStatus.stale;
        }
      }
      _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeAutoRerunDisabled;
    } else {
      _enqueueBacklog(includeFailed: true);
    }
    _notify();
  }

  /// Restores the persisted auto-rerun preference without triggering immediate
  /// backlog enqueue side effects.
  void restoreAutoRerunEnabled(bool value) {
    _autoRerunEnabled = value;
  }

  /// Clears user cancellation on [clipId] (explicit user resume) and reruns
  /// pending/stale downstream cascade stages in topological order.
  Future<void> resumeCanceledOrPendingForClip(String clipId) {
    if (_dead) return Future<void>.value();
    _syncProjectIdentity();
    _cancelledClips.remove(clipId);
    _lockedClips.remove(clipId);
    for (final view in nodesForClip(clipId)) {
      if (!_isRerunnableAiStage(view.stage)) continue;
      final rt = _runtimeByNodeId[view.nodeId];
      if (rt == null) continue;
      if (rt.status == EffectCascadeNodeStatus.failed ||
          rt.status == EffectCascadeNodeStatus.upstreamUnavailable ||
          rt.status == EffectCascadeNodeStatus.processorUnavailable) {
        rt.status = EffectCascadeNodeStatus.stale;
      }
    }
    return rerunDownstreamForClip(clipId);
  }

  static const Set<EffectDependencyStage> _persistableStages = {
    EffectDependencyStage.visualEffect,
    EffectDependencyStage.aiCutout,
    EffectDependencyStage.aiMaskTracking,
    EffectDependencyStage.aiDenoise,
    EffectDependencyStage.localAsr,
  };

  /// Exports a pure-Dart JSON-compatible snapshot of upstream effect cascade
  /// state and artifacts. Excludes smartPreRender and exportRender nodes.
  Map<String, Object?> exportPersistentSnapshot() {
    final graph = _lastCommittedGraph ?? _buildCurrentGraph();
    final registered = <String, List<String>>{};
    for (final entry in _registeredStagesByClip.entries) {
      if (entry.value.isEmpty) continue;
      final names = entry.value.map((s) => s.name).toList()..sort();
      registered[entry.key] = names;
    }

    final effectArtifacts = <Map<String, Object?>>[];
    final currentClipIds = session.clips.map((c) => c.id).toSet();
    for (final clipId in currentClipIds) {
      final fp = _visualEffectsFingerprint(clipId, graph);
      if (fp == null) continue;
      final path = _effectChainArtifactByClipAndFp['$clipId:$fp'];
      if (path == null) continue;
      effectArtifacts.add({
        'clipId': clipId,
        'fingerprint': fp,
        'path': path,
      });
    }

    final nodes = <Map<String, Object?>>[];
    for (final nodeId in graph.topologicalOrder) {
      final node = graph.nodesById[nodeId];
      if (node == null || !_persistableStages.contains(node.stage)) continue;
      final rt = _runtimeByNodeId[nodeId];
      if (rt == null) continue;
      nodes.add({
        'nodeId': node.nodeId,
        'clipId': node.clipId,
        'stage': node.stage.name,
        'status': rt.status.name,
        'inputFingerprint': rt.inputFingerprint.isNotEmpty
            ? rt.inputFingerprint
            : node.inputFingerprint,
        'dependsOn': List<String>.from(node.dependsOn),
        'artifactPath': rt.artifactPath,
        'errorCode': rt.errorCode,
        'previousLastJobId': rt.lastJobId,
      });
    }

    return <String, Object?>{
      'registeredStages': registered,
      'cancelledClips': _cancelledClips.toList()..sort(),
      'effectChainArtifacts': effectArtifacts,
      'nodes': nodes,
    };
  }

  /// Restores upstream effect cascade state from [snapshot] using precomputed
  /// [fileChecks] (path -> 'valid' | 'missing' | 'mismatch'). Suppresses
  /// automatic rerun during restoration.
  void restorePersistentSnapshot(
    Map<String, Object?> snapshot,
    Map<String, String> fileChecks,
  ) {
    if (_dead) return;
    _syncProjectIdentity();
    _pending.clear();
    _registeredStagesByClip.clear();
    _runtimeByNodeId.clear();
    _effectChainArtifactByClipAndFp.clear();
    _cancelledClips.clear();

    final clipIds = session.clips.map((c) => c.id).toSet();

    final regRaw = snapshot['registeredStages'];
    if (regRaw is Map) {
      for (final entry in regRaw.entries) {
        final clipId = entry.key.toString();
        if (!clipIds.contains(clipId)) continue;
        final listRaw = entry.value;
        if (listRaw is! List) continue;
        final set = <EffectDependencyStage>{};
        for (final item in listRaw) {
          final stageName = item?.toString();
          for (final st in EffectDependencyStage.values) {
            if (st.name == stageName) {
              set.add(st);
              break;
            }
          }
        }
        if (set.isNotEmpty) {
          _registeredStagesByClip[clipId] = set;
        }
      }
    }

    final cancelledRaw = snapshot['cancelledClips'];
    if (cancelledRaw is List) {
      for (final item in cancelledRaw) {
        final cid = item?.toString();
        if (cid != null && clipIds.contains(cid)) {
          _cancelledClips.add(cid);
        }
      }
    }

    try {
      _lastCommittedGraph = _buildCurrentGraph();
      _syncRuntimeFromGraph(_lastCommittedGraph!);
    } on EffectDependencyCycleException catch (e) {
      _lastCommittedGraph = null;
      _cycleBlocked = true;
      _lastErrorCode = e.code;
      _notify();
      return;
    }

    final fxRaw = snapshot['effectChainArtifacts'];
    if (fxRaw is List) {
      for (final item in fxRaw) {
        if (item is! Map) continue;
        final clipId = item['clipId']?.toString();
        final fp = item['fingerprint']?.toString();
        final path = item['path']?.toString();
        if (clipId == null || fp == null || path == null || path.isEmpty) {
          continue;
        }
        if (!clipIds.contains(clipId)) continue;
        if (_visualEffectsFingerprint(clipId, _lastCommittedGraph!) != fp) {
          continue;
        }
        if (fileChecks[path] == 'valid') {
          _effectChainArtifactByClipAndFp['$clipId:$fp'] = path;
        }
      }
    }

    final savedByNodeId = <String, Map<Object?, Object?>>{};
    final nodesRaw = snapshot['nodes'];
    if (nodesRaw is List) {
      for (final item in nodesRaw) {
        if (item is Map && item['nodeId'] is String) {
          savedByNodeId[item['nodeId'] as String] = item;
        }
      }
    }

    final graph = _lastCommittedGraph!;
    final validNodes = <String>{};
    for (final nodeId in graph.topologicalOrder) {
      final node = graph.nodesById[nodeId]!;
      final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
      rt.inputFingerprint = node.inputFingerprint;
      rt.lastJobId = null;

      if (!_persistableStages.contains(node.stage)) {
        validNodes.add(nodeId);
        continue;
      }

      final saved = savedByNodeId[nodeId];
      if (saved == null) {
        validNodes.add(nodeId);
        continue;
      }

      final savedStatus = saved['status']?.toString() ?? '';
      final savedFp = saved['inputFingerprint']?.toString() ?? '';
      final savedPath = saved['artifactPath']?.toString();
      final savedError = saved['errorCode']?.toString();
      final allUpValid = node.dependsOn.every(
        (upId) => !graph.nodesById.containsKey(upId) || validNodes.contains(upId),
      );

      if (savedStatus == 'queued' || savedStatus == 'running') {
        rt.status = EffectCascadeNodeStatus.stale;
        rt.artifactPath = null;
        rt.staleReason = 'interrupted';
        continue;
      }
      if (savedStatus == 'failed') {
        rt.status = EffectCascadeNodeStatus.failed;
        rt.artifactPath = null;
        rt.errorCode = savedError;
        continue;
      }
      if (savedStatus == 'upToDate') {
        if (!allUpValid) {
          rt.status = EffectCascadeNodeStatus.upstreamUnavailable;
          rt.artifactPath = null;
          continue;
        }
        if (savedFp != node.inputFingerprint) {
          rt.status = EffectCascadeNodeStatus.stale;
          rt.artifactPath = null;
          continue;
        }
        if (node.stage == EffectDependencyStage.localAsr &&
            (savedPath == null || savedPath.isEmpty)) {
          rt.status = EffectCascadeNodeStatus.upToDate;
          rt.artifactPath = null;
          validNodes.add(nodeId);
          continue;
        }
        if (node.stage == EffectDependencyStage.visualEffect &&
            (savedPath == null || savedPath.isEmpty)) {
          rt.status = EffectCascadeNodeStatus.upToDate;
          rt.artifactPath = null;
          validNodes.add(nodeId);
          continue;
        }
        if (savedPath != null &&
            savedPath.isNotEmpty &&
            fileChecks[savedPath] == 'valid') {
          rt.status = EffectCascadeNodeStatus.upToDate;
          rt.artifactPath = savedPath;
          rt.completedByFingerprint[node.inputFingerprint] = _CachedNodeResult(
            inputFingerprint: node.inputFingerprint,
            artifactPath: savedPath,
          );
          validNodes.add(nodeId);
        } else {
          rt.status = EffectCascadeNodeStatus.stale;
          rt.artifactPath = null;
          rt.errorCode = savedPath != null && fileChecks[savedPath] == 'mismatch'
              ? 'LOCAL_AI_ARTIFACT_MISMATCH'
              : 'LOCAL_AI_ARTIFACT_MISSING';
        }
        continue;
      }
      if (savedStatus == 'upstreamUnavailable') {
        rt.status = EffectCascadeNodeStatus.upstreamUnavailable;
        rt.artifactPath = null;
      } else if (savedStatus == 'processorUnavailable') {
        rt.status = EffectCascadeNodeStatus.processorUnavailable;
        rt.artifactPath = null;
      } else {
        rt.status = EffectCascadeNodeStatus.stale;
        rt.artifactPath = null;
      }
    }

    _notify();
  }

  void setProcessor(EffectChainProcessor? processor) {
    _processor = processor;
    notifyListeners();
  }

  final Map<String, Set<EffectDependencyStage>> _registeredStagesByClip = {};
  final Map<String, _NodeRuntimeState> _runtimeByNodeId = {};
  final Map<String, String> _effectChainArtifactByClipAndFp = {};
  final Set<String> _rerunningClips = {};

  /// Pending clip requests in insertion order; value is true when any merged
  /// request was manual.
  final Map<String, bool> _pending = <String, bool>{};
  final Map<String, List<Completer<void>>> _waiters = {};
  bool _drainScheduled = false;
  bool _draining = false;
  String? _activeClipId;
  int _projectEpoch = 0;
  String? _boundDraftId;
  int _boundGeneration = 0;
  final Set<String> _cancelledClips = {};
  final Set<String> _lockedClips = {};
  final Map<String, int> _cancelEpochByClip = {};
  final Set<String> _deferredDiscardedNodeIds = {};
  bool _wasPanelActive = false;
  bool _deferredPanelChange = false;
  bool _disposed = false;
  bool _reconcilingFromSession = false;
  bool _cycleBlocked = false;

  bool get _dead => _disposed || session.isDisposed;

  EffectDependencyGraph? _lastCommittedGraph;
  EffectDependencyGraph? get currentGraph => _lastCommittedGraph;

  String? _lastStatusMessage;
  String? get lastStatusMessage => _lastStatusMessage;

  String? _lastErrorCode;
  String? get lastErrorCode => _lastErrorCode;

  bool isCascadeBusyForClip(String clipId) =>
      _activeClipId == clipId || _pending.containsKey(clipId);

  bool get isWaitingForEditCommit =>
      session.hasActivePanelSession &&
      (_deferredPanelChange ||
          _pending.isNotEmpty ||
          _activeClipId != null ||
          _deferredDiscardedNodeIds.isNotEmpty);

  void _notify() {
    if (_dead) return;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    session.removeListener(_onSessionChanged);
    session.removeBackgroundSchedulerReconciler(_onProjectResetSignal);
    for (final list in _waiters.values) {
      for (final c in list) {
        if (!c.isCompleted) c.complete();
      }
    }
    _waiters.clear();
    super.dispose();
  }

  void _onProjectResetSignal() {
    if (_dead) return;
    _syncProjectIdentity();
  }

  /// Returns true when the bound project changed and cascade state was reset.
  bool _syncProjectIdentity() {
    if (_dead) return false;
    final draft = session.boundDraftId;
    final gen = session.projectGeneration;
    if (draft == _boundDraftId && gen == _boundGeneration) return false;
    _boundDraftId = draft;
    _boundGeneration = gen;
    _projectEpoch++;
    _pending.clear();
    _registeredStagesByClip.clear();
    _runtimeByNodeId.clear();
    _effectChainArtifactByClipAndFp.clear();
    _cancelledClips.clear();
    _lockedClips.clear();
    _cancelEpochByClip.clear();
    _deferredDiscardedNodeIds.clear();
    _deferredPanelChange = false;
    _cycleBlocked = false;
    _lastStatusMessage = null;
    _lastErrorCode = null;
    for (final list in _waiters.values) {
      for (final c in list) {
        if (!c.isCompleted) c.complete();
      }
    }
    _waiters.clear();
    try {
      _lastCommittedGraph = _buildCurrentGraph();
      _syncRuntimeFromGraph(_lastCommittedGraph!);
    } on EffectDependencyCycleException catch (e) {
      _lastCommittedGraph = null;
      _cycleBlocked = true;
      _lastErrorCode = e.code;
    }
    _notify();
    return true;
  }

  void _onSessionChanged() {
    if (_dead) return;
    _syncProjectIdentity();
    final panel = session.hasActivePanelSession;
    if (panel && !_wasPanelActive) {
      _wasPanelActive = true;
      if (_pending.isNotEmpty || _activeClipId != null) {
        _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeAdjustingDeferred;
        _notify();
      }
    } else if (!panel && _wasPanelActive) {
      _wasPanelActive = false;
      _reconcileAfterPanelEnd();
    }
    _resumeUnlockedClips();
    // Timeline edits such as slip notify session listeners without emitting a
    // project-change domain event; reconcile against committed fingerprints.
    if (!session.hasActivePanelSession && !_reconcilingFromSession) {
      _reconcilingFromSession = true;
      try {
        _reconcileWithCurrentProject(isHistoryRestore: false);
      } finally {
        _reconcilingFromSession = false;
      }
    }
  }

  void _reconcileAfterPanelEnd() {
    if (_deferredDiscardedNodeIds.isNotEmpty) {
      for (final nodeId in _deferredDiscardedNodeIds) {
        final rt = _runtimeByNodeId[nodeId];
        if (rt != null && rt.status != EffectCascadeNodeStatus.upToDate) {
          rt.status = EffectCascadeNodeStatus.stale;
        }
      }
      _deferredDiscardedNodeIds.clear();
    }
    _deferredPanelChange = false;
    _reconcileWithCurrentProject(isHistoryRestore: false);
    if (_autoRerunEnabled) {
      _enqueueBacklog(includeFailed: false);
    }
    _scheduleDrain();
  }

  bool _isClipUnwritable(String clipId) {
    final clip = _findClip(clipId);
    if (clip == null) return true;
    final exists = session.tracks.any((t) => t.id == clip.trackId);
    if (!exists) return true;
    return session.isTrackLocked(clip.trackId);
  }

  bool _hasManualWaiter(String clipId) =>
      (_waiters[clipId]?.isNotEmpty ?? false);

  void _resumeUnlockedClips() {
    if (_lockedClips.isEmpty) return;
    var resumed = false;
    for (final id in _lockedClips.toList()) {
      if (_findClip(id) == null) {
        _lockedClips.remove(id);
        continue;
      }
      if (!_isClipUnwritable(id)) {
        _lockedClips.remove(id);
        resumed = true;
        if (!_cancelledClips.contains(id) &&
            (_autoRerunEnabled || _hasManualWaiter(id))) {
          _enqueueClip(id, manual: _hasManualWaiter(id));
        }
      }
    }
    if (resumed) _notify();
  }

  void _enqueueClip(String clipId, {bool manual = false}) {
    if (_dead) return;
    if (!manual && !_autoRerunEnabled) return;
    if (!manual && _cancelledClips.contains(clipId)) return;
    final prev = _pending[clipId] ?? false;
    _pending[clipId] = prev || manual;
    _scheduleDrain();
  }

  void _scheduleDrain() {
    if (_dead || _drainScheduled || _draining) return;
    if (session.hasActivePanelSession) return;
    if (_pending.isEmpty) return;
    _drainScheduled = true;
    scheduleMicrotask(() {
      _drainScheduled = false;
      unawaited(_drain());
    });
  }

  Future<void> _drain() async {
    if (_draining || _dead) return;
    _draining = true;
    try {
      while (_pending.isNotEmpty) {
        if (_dead || session.hasActivePanelSession) break;
        final clipId = _pending.keys.first;
        final manual = _pending.remove(clipId)!;
        final epoch = _projectEpoch;
        _activeClipId = clipId;
        _rerunningClips.add(clipId);
        try {
          await _runClip(clipId, manual: manual, epoch: epoch);
        } catch (_) {
          // Node failures are recorded inside _runClip; never leave the drain
          // flag stuck.
        } finally {
          _rerunningClips.remove(clipId);
          _activeClipId = null;
        }
        if (epoch == _projectEpoch) {
          _completeWaitersIfIdle(clipId);
        }
      }
    } finally {
      _draining = false;
      if (!_dead && !session.hasActivePanelSession && _pending.isNotEmpty) {
        _scheduleDrain();
      } else if (_pending.isEmpty) {
        for (final id in _waiters.keys.toList()) {
          _completeWaitersIfIdle(id);
        }
      }
    }
  }

  void _completeWaitersIfIdle(String clipId) {
    if (_activeClipId == clipId || _pending.containsKey(clipId)) return;
    final list = _waiters.remove(clipId);
    if (list == null) return;
    for (final c in list) {
      if (!c.isCompleted) c.complete();
    }
  }

  void _enqueueBacklog({required bool includeFailed}) {
    final graph = _lastCommittedGraph;
    if (graph == null) return;
    for (final nodeId in graph.topologicalOrder) {
      final node = graph.nodesById[nodeId]!;
      if (!_isRerunnableAiStage(node.stage)) continue;
      final rt = _runtimeByNodeId[nodeId];
      if (rt == null) continue;
      final backlog =
          rt.status == EffectCascadeNodeStatus.stale ||
          rt.status == EffectCascadeNodeStatus.upstreamUnavailable ||
          rt.status == EffectCascadeNodeStatus.processorUnavailable ||
          (includeFailed && rt.status == EffectCascadeNodeStatus.failed);
      if (!backlog) continue;
      if (_cancelledClips.contains(node.clipId)) continue;
      _enqueueClip(node.clipId);
    }
  }

  bool _clipHasPendingWork(String clipId) {
    for (final n in nodesForClip(clipId)) {
      if (!_isRerunnableAiStage(n.stage)) continue;
      if (n.status == EffectCascadeNodeStatus.stale ||
          n.status == EffectCascadeNodeStatus.upstreamUnavailable ||
          n.status == EffectCascadeNodeStatus.processorUnavailable) {
        return true;
      }
    }
    return false;
  }
  /// Ensure a clip has [stage] tracked in its dependency graph.
  void ensureStageRegistered(String clipId, EffectDependencyStage stage) {
    final set = _registeredStagesByClip.putIfAbsent(clipId, () => {});
    if (set.add(stage)) {
      try {
        final graph = _buildCurrentGraph();
        _lastCommittedGraph = graph;
        _syncRuntimeFromGraph(graph);
      } on EffectDependencyCycleException catch (e) {
        _lastErrorCode = e.code;
      }
      _notify();
    }
  }

  /// Returns ordered dependency chain views for [clipId].
  List<EffectCascadeNodeView> nodesForClip(String clipId) {
    final graph = _lastCommittedGraph ?? _buildCurrentGraph();
    final views = <EffectCascadeNodeView>[];
    for (final nodeId in graph.topologicalOrder) {
      final node = graph.nodesById[nodeId]!;
      if (node.clipId != clipId) continue;
      final rt = _runtimeByNodeId[nodeId];
      final upLabel = rt?.upstreamLabelZh ?? _firstUpstreamLabel(graph, node);
      views.add(
        EffectCascadeNodeView(
          nodeId: node.nodeId,
          clipId: node.clipId,
          stage: node.stage,
          labelZh: node.labelZh,
          topologicalIndex: graph.topologicalIndexOf(node.nodeId),
          status: rt?.status ?? EffectCascadeNodeStatus.upToDate,
          inputFingerprint: node.inputFingerprint,
          inputVersion: rt?.version ?? 0,
          dependsOn: node.dependsOn,
          staleReason: rt?.staleReason,
          upstreamLabelZh: upLabel,
          artifactPath: rt?.artifactPath,
          lastJobId: rt?.lastJobId,
          errorCode: rt?.errorCode,
        ),
      );
    }
    return List<EffectCascadeNodeView>.unmodifiable(views);
  }

  bool hasStaleNodesForClip(String clipId) {
    return nodesForClip(clipId).any(
      (n) =>
          n.status == EffectCascadeNodeStatus.stale ||
          n.status == EffectCascadeNodeStatus.upstreamUnavailable ||
          n.status == EffectCascadeNodeStatus.processorUnavailable,
    );
  }

  String? artifactFor(String clipId, EffectDependencyStage stage) {
    final nodeId = EffectDependencyGraph.stageNodeId(clipId, stage);
    return _runtimeByNodeId[nodeId]?.artifactPath;
  }

  /// Snapshot of (version, inputFingerprint) taken when starting an AI task.
  ({int version, String fingerprint}) captureRunToken(
    String clipId,
    EffectDependencyStage stage,
  ) {
    ensureStageRegistered(clipId, stage);
    final nodeId = EffectDependencyGraph.stageNodeId(clipId, stage);
    final graph = _lastCommittedGraph ?? _buildCurrentGraph();
    final node = graph.nodesById[nodeId];
    final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
    if (node != null && rt.inputFingerprint.isEmpty) {
      rt.inputFingerprint = node.inputFingerprint;
    }
    return (version: rt.version, fingerprint: rt.inputFingerprint);
  }

  /// Returns true if the task launched with [token] is still the latest input
  /// version and fingerprint for [stage] on [clipId].
  bool isRunTokenCurrent(
    String clipId,
    EffectDependencyStage stage,
    ({int version, String fingerprint}) token,
  ) {
    final nodeId = EffectDependencyGraph.stageNodeId(clipId, stage);
    final rt = _runtimeByNodeId[nodeId];
    if (rt == null) return true;
    return rt.version == token.version &&
        rt.inputFingerprint == token.fingerprint;
  }


  /// Strict token check for cascade runs with an explicit target clip: false
  /// when disposed, the project changed, the clip or node no longer exists,
  /// a dependency cycle is present, or the version/fingerprint moved on.
  bool isTargetedRunCurrent(
    String clipId,
    EffectDependencyStage stage,
    ({int version, String fingerprint}) token,
  ) {
    if (_dead || _cycleBlocked) return false;
    if (session.boundDraftId != _boundDraftId ||
        session.projectGeneration != _boundGeneration) {
      return false;
    }
    if (_findClip(clipId) == null) return false;
    final nodeId = EffectDependencyGraph.stageNodeId(clipId, stage);
    final rt = _runtimeByNodeId[nodeId];
    if (rt == null) return false;
    final graph = _lastCommittedGraph;
    if (graph != null && !graph.nodesById.containsKey(nodeId)) return false;
    return rt.version == token.version &&
        rt.inputFingerprint == token.fingerprint;
  }

  /// Writeback guard for cascade-initiated runs: rejects results while a panel
  /// edit session is active, when the target track is locked, after the user
  /// cancelled this clip's update, or when the project changed.
  bool isCascadeCommitAllowed(String clipId) {
    if (_dead || _cycleBlocked) return false;
    if (session.boundDraftId != _boundDraftId ||
        session.projectGeneration != _boundGeneration) {
      return false;
    }
    if (session.hasActivePanelSession) return false;
    if (_cancelledClips.contains(clipId)) return false;
    if (_isClipUnwritable(clipId)) return false;
    return true;
  }

  /// Returns the registered upstream input path for [kind] on [clipId], if any.
  String? resolveUpstreamInputPath(String clipId, BackgroundTaskKind kind) {
    final stage = _stageForKind(kind);
    if (stage == null) return null;
    final graph = _lastCommittedGraph ?? _buildCurrentGraph();
    final stages = _registeredStagesByClip[clipId] ?? const <EffectDependencyStage>{};

    if (stage == EffectDependencyStage.aiMaskTracking &&
        stages.contains(EffectDependencyStage.aiCutout)) {
      final cutoutId = EffectDependencyGraph.stageNodeId(
        clipId,
        EffectDependencyStage.aiCutout,
      );
      final cutoutArtifact = _runtimeByNodeId[cutoutId]?.artifactPath;
      if (cutoutArtifact != null && cutoutArtifact.isNotEmpty) {
        return cutoutArtifact;
      }
    }

    if (stage == EffectDependencyStage.localAsr &&
        stages.contains(EffectDependencyStage.aiDenoise)) {
      final denoiseId = EffectDependencyGraph.stageNodeId(
        clipId,
        EffectDependencyStage.aiDenoise,
      );
      final denoiseArtifact = _runtimeByNodeId[denoiseId]?.artifactPath;
      if (denoiseArtifact != null && denoiseArtifact.isNotEmpty) {
        return denoiseArtifact;
      }
    }

    if (stage == EffectDependencyStage.aiCutout ||
        stage == EffectDependencyStage.aiMaskTracking) {
      final fxFp = _visualEffectsFingerprint(clipId, graph);
      if (fxFp != null) {
        final key = '$clipId:$fxFp';
        final path = _effectChainArtifactByClipAndFp[key];
        if (path != null && path.isNotEmpty) {
          return path;
        }
      }
    }
    return null;
  }

  /// Returns upstream job IDs and metadata for a background job so
  /// [BackgroundTaskPipelinePanel] displays upstream node name and topo index.
  ({Set<String> dependsOn, Map<String, String> metadata})
  jobDependencyInfoFor(
    String clipId,
    BackgroundTaskKind kind, {
    bool completedOnly = false,
  }) {
    final stage = _stageForKind(kind);
    if (stage == null) {
      return (dependsOn: const {}, metadata: const {});
    }
    ensureStageRegistered(clipId, stage);
    final graph = _lastCommittedGraph ?? _buildCurrentGraph();
    final nodeId = EffectDependencyGraph.stageNodeId(clipId, stage);
    final node = graph.nodesById[nodeId];
    if (node == null) {
      return (dependsOn: const {}, metadata: const {});
    }
    final deps = <String>{};
    final scheduler = session.backgroundScheduler;
    for (final upId in node.dependsOn) {
      final upJobId = _runtimeByNodeId[upId]?.lastJobId;
      if (upJobId == null || upJobId.isEmpty) continue;
      if (completedOnly) {
        final job = scheduler.job(upJobId);
        if (job == null ||
            job.status != BackgroundMediaJobStatus.completed ||
            job.stale) {
          continue;
        }
      }
      deps.add(upJobId);
    }
    final topoIdx = graph.topologicalIndexOf(nodeId);
    final upLabel = _firstUpstreamLabel(graph, node) ?? CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeSourceMediaFallback;
    return (
      dependsOn: deps,
      metadata: {
        'cascadeNodeId': nodeId,
        'cascadeTopoIndex': '$topoIdx',
        'cascadeUpstreamLabel': upLabel,
      },
    );
  }

  /// Records a completed AI stage artifact and caches it by input fingerprint
  /// for Undo/Redo reuse.
  void registerAiCompletion({
    required String clipId,
    required BackgroundTaskKind kind,
    required ({int version, String fingerprint}) token,
    String? artifactPath,
    String? jobId,
  }) {
    final stage = _stageForKind(kind);
    if (stage == null) return;
    final nodeId = EffectDependencyGraph.stageNodeId(clipId, stage);
    final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
    if (!isRunTokenCurrent(clipId, stage, token)) {
      return;
    }
    rt.status = EffectCascadeNodeStatus.upToDate;
    rt.staleReason = null;
    rt.errorCode = null;
    if (artifactPath != null && artifactPath.isNotEmpty) {
      rt.artifactPath = artifactPath;
    }
    if (jobId != null && jobId.isNotEmpty) {
      rt.lastJobId = jobId;
    }
    rt.completedByFingerprint[token.fingerprint] = _CachedNodeResult(
      inputFingerprint: token.fingerprint,
      artifactPath: rt.artifactPath,
      jobId: rt.lastJobId,
      upstreamArtifacts: _directAiUpstreamArtifacts(
        clipId,
        stage,
        _lastCommittedGraph,
      ),
    );
    _notify();
  }

  Map<String, String?> _directAiUpstreamArtifacts(
    String clipId,
    EffectDependencyStage stage,
    EffectDependencyGraph? graph,
  ) {
    final result = <String, String?>{};
    if (graph == null) return result;
    final nodeId = EffectDependencyGraph.stageNodeId(clipId, stage);
    final node = graph.nodesById[nodeId];
    if (node == null) return result;
    for (final upId in node.dependsOn) {
      final up = graph.nodesById[upId];
      if (up == null || !_isRerunnableAiStage(up.stage)) continue;
      result[upId] = _runtimeByNodeId[upId]?.artifactPath;
    }
    return result;
  }

  /// Called by [ProfessionalWorkbenchController] on committed project changes.
  void onProjectChanged(ProjectChangeInput change) {
    if (_dead) return;
    if (_syncProjectIdentity()) return;
    if (session.hasActivePanelSession) {
      _deferredPanelChange = true;
      return;
    }
    _reconcileWithCurrentProject(isHistoryRestore: false);
  }

  /// Called by [ProfessionalWorkbenchController] on Undo/Redo history restore.
  void onHistoryRestored() {
    if (_dead) return;
    if (_syncProjectIdentity()) return;
    if (session.hasActivePanelSession) {
      _deferredPanelChange = true;
      return;
    }
    _reconcileWithCurrentProject(isHistoryRestore: true);
  }

  /// Notify the cascade that an AI parameter (e.g. voice denoise preset or
  /// matting background mode) changed and should be reflected in the graph.
  void notifyAiParameterChanged(String clipId) {
    if (_dead) return;
    _syncProjectIdentity();
    if (session.hasActivePanelSession) {
      _deferredPanelChange = true;
      return;
    }
    _reconcileWithCurrentProject(isHistoryRestore: false);
  }

  bool _nodeWasProcessed(_NodeRuntimeState rt) =>
      rt.completedByFingerprint.isNotEmpty ||
      rt.artifactPath != null ||
      rt.lastJobId != null ||
      rt.status != EffectCascadeNodeStatus.upToDate;

  bool _cacheValid(
    EffectDependencyNode node,
    _CachedNodeResult cached,
    EffectDependencyGraph graph,
  ) {
    if ((node.stage == EffectDependencyStage.aiCutout ||
            node.stage == EffectDependencyStage.aiDenoise) &&
        (cached.artifactPath == null || cached.artifactPath!.isEmpty)) {
      return false;
    }
    for (final upId in node.dependsOn) {
      final up = graph.nodesById[upId];
      if (up == null || !_isRerunnableAiStage(up.stage)) continue;
      final upRt = _runtimeByNodeId[upId];
      if (upRt == null || upRt.status != EffectCascadeNodeStatus.upToDate) {
        return false;
      }
      if (!cached.upstreamArtifacts.containsKey(upId)) continue;
      if (cached.upstreamArtifacts[upId] != upRt.artifactPath) return false;
    }
    return true;
  }

  void _restoreFromCache(_NodeRuntimeState rt, _CachedNodeResult cached) {
    rt.status = EffectCascadeNodeStatus.upToDate;
    rt.staleReason = null;
    rt.errorCode = null;
    rt.artifactPath = cached.artifactPath;
    rt.lastJobId = cached.jobId;
  }

  void _markJobStale(String? jobId, String reason) {
    if (jobId == null) return;
    final scheduler = session.backgroundScheduler;
    final job = scheduler.job(jobId);
    if (job != null &&
        !job.stale &&
        job.status != BackgroundMediaJobStatus.canceled) {
      scheduler.markStale(jobId, reason: reason);
    }
  }

  void _dropPendingForMissingClips() {
    final present = session.clips.map((c) => c.id).toSet();
    _pending.removeWhere((clipId, _) => !present.contains(clipId));
    _lockedClips.removeWhere((clipId) => !present.contains(clipId));
  }

  void _reconcileWithCurrentProject({required bool isHistoryRestore}) {
    if (_dead) return;
    EffectDependencyGraph nextGraph;
    try {
      nextGraph = _buildCurrentGraph();
    } on EffectDependencyCycleException catch (e) {
      _cycleBlocked = true;
      for (final rt in _runtimeByNodeId.values) {
        rt.version++;
      }
      _pending.clear();
      _lastErrorCode = e.code;
      _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeCycleDetected(e.code);
      _notify();
      return;
    }
    _cycleBlocked = false;

    final prevGraph = _lastCommittedGraph;
    _lastCommittedGraph = nextGraph;
    _lastErrorCode = null;

    if (prevGraph == null) {
      _syncRuntimeFromGraph(nextGraph);
      return;
    }

    if (isHistoryRestore) {
      _handleHistoryRestore(nextGraph);
      return;
    }

    final diff = diffEffectDependencyGraphs(prevGraph, nextGraph);
    if (diff.directlyChangedNodeIds.isEmpty &&
        diff.invalidatedDownstreamNodeIds.isEmpty) {
      _syncRuntimeFromGraph(nextGraph);
      _dropPendingForMissingClips();
      return;
    }

    final clipsToAutoRerun = <String>{};
    final scheduler = session.backgroundScheduler;
    var restoredFromCache = false;

    for (final nodeId in diff.directlyChangedNodeIds) {
      final node = nextGraph.nodesById[nodeId];
      if (node == null) continue;
      final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
      final changed = rt.inputFingerprint != node.inputFingerprint;
      if (changed) {
        rt.version++;
        rt.inputFingerprint = node.inputFingerprint;
      }
      if (!changed || !_isRerunnableAiStage(node.stage)) continue;
      if (!_nodeWasProcessed(rt)) continue;
      _cancelledClips.remove(node.clipId);
      final cached = rt.completedByFingerprint[node.inputFingerprint];
      if (cached != null && _cacheValid(node, cached, nextGraph)) {
        _restoreFromCache(rt, cached);
        restoredFromCache = true;
        continue;
      }
      rt.status = EffectCascadeNodeStatus.stale;
      rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeSelfParamChanged;
      rt.upstreamLabelZh = node.labelZh;
      _markJobStale(rt.lastJobId, 'AI_PARAMETER_CHANGED:$nodeId');
      clipsToAutoRerun.add(node.clipId);
    }

    for (final nodeId in diff.invalidatedDownstreamNodeIds) {
      final node = nextGraph.nodesById[nodeId];
      if (node == null) continue;
      final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
      rt.version++;
      rt.inputFingerprint = node.inputFingerprint;

      final triggerId = diff.triggerByDownstreamNodeId[nodeId];
      final triggerNode =
          (triggerId != null ? nextGraph.nodesById[triggerId] : null) ??
          (triggerId != null ? prevGraph.nodesById[triggerId] : null);
      final triggerLabel = triggerNode?.labelZh ?? CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpstreamEffectFallback;
      rt.upstreamLabelZh = triggerLabel;
      rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpstreamChanged(triggerLabel);

      if (node.stage == EffectDependencyStage.exportRender) {
        for (final exportJob in controller.queue.jobs) {
          session.staleExportJobIds.add(exportJob.id);
        }
        rt.status = EffectCascadeNodeStatus.stale;
        continue;
      }

      if (node.stage == EffectDependencyStage.smartPreRender) {
        for (final job in scheduler.snapshot().jobs) {
          if (job.kind == BackgroundTaskKind.smartPreRender &&
              !job.stale &&
              job.status != BackgroundMediaJobStatus.canceled) {
            scheduler.markStale(
              job.jobId,
              reason: 'UPSTREAM_EFFECT_CHANGED:${triggerId ?? nodeId}',
            );
          }
        }
        rt.status = EffectCascadeNodeStatus.stale;
        continue;
      }

      if (!_isRerunnableAiStage(node.stage)) {
        rt.status = EffectCascadeNodeStatus.stale;
        continue;
      }

      _cancelledClips.remove(node.clipId);
      final processed = _nodeWasProcessed(rt);
      final cached = rt.completedByFingerprint[node.inputFingerprint];
      if (cached != null && _cacheValid(node, cached, nextGraph)) {
        _restoreFromCache(rt, cached);
        restoredFromCache = true;
        continue;
      }

      rt.status = EffectCascadeNodeStatus.stale;
      _markJobStale(
        rt.lastJobId,
        'UPSTREAM_EFFECT_CHANGED:${triggerId ?? nodeId}',
      );
      if (processed) {
        clipsToAutoRerun.add(node.clipId);
      }
    }

    _syncRuntimeFromGraph(nextGraph);
    _dropPendingForMissingClips();
    if (restoredFromCache) {
      _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeHistoryRestored;
    } else if (diff.invalidatedDownstreamNodeIds.isNotEmpty) {
      _lastStatusMessage =
          CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeDownstreamPending(diff.invalidatedDownstreamNodeIds.length);
    }
    _notify();

    if (_autoRerunEnabled) {
      for (final cid in clipsToAutoRerun) {
        if (_clipHasPendingWork(cid)) _enqueueClip(cid);
      }
    }
  }

  void _handleHistoryRestore(EffectDependencyGraph restoredGraph) {
    final scheduler = session.backgroundScheduler;
    final toRestoreJobs = <String, String>{};
    final clipsToRerun = <String>{};
    var restoredAny = false;

    for (final nodeId in restoredGraph.topologicalOrder) {
      final node = restoredGraph.nodesById[nodeId]!;
      final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
      final fingerprintChanged =
          rt.inputFingerprint.isNotEmpty &&
          rt.inputFingerprint != node.inputFingerprint;
      final cached = rt.completedByFingerprint[node.inputFingerprint];

      if (!_isRerunnableAiStage(node.stage)) {
        if (cached != null) {
          rt.version++;
          rt.inputFingerprint = node.inputFingerprint;
          _restoreFromCache(rt, cached);
          if (cached.jobId != null) {
            final job = scheduler.job(cached.jobId!);
            if (job != null && job.stale) {
              toRestoreJobs[job.jobId] = job.fingerprint;
            }
          }
        } else if (fingerprintChanged) {
          rt.version++;
          rt.inputFingerprint = node.inputFingerprint;
          rt.status = EffectCascadeNodeStatus.stale;
        } else {
          rt.inputFingerprint = node.inputFingerprint;
        }
        continue;
      }

      if (cached != null && _cacheValid(node, cached, restoredGraph)) {
        final alreadyCurrent =
            !fingerprintChanged &&
            rt.status == EffectCascadeNodeStatus.upToDate &&
            rt.artifactPath == cached.artifactPath;
        rt.version++;
        rt.inputFingerprint = node.inputFingerprint;
        _restoreFromCache(rt, cached);
        if (!alreadyCurrent) restoredAny = true;
        if (cached.jobId != null) {
          final job = scheduler.job(cached.jobId!);
          if (job != null && job.stale) {
            toRestoreJobs[job.jobId] = job.fingerprint;
          }
        }
        continue;
      }

      final busy =
          rt.status == EffectCascadeNodeStatus.running ||
          rt.status == EffectCascadeNodeStatus.queued;
      var upstreamNotFresh = false;
      for (final upId in node.dependsOn) {
        final up = restoredGraph.nodesById[upId];
        if (up == null || !_isRerunnableAiStage(up.stage)) continue;
        final upRt = _runtimeByNodeId[upId];
        if (upRt == null || upRt.status != EffectCascadeNodeStatus.upToDate) {
          upstreamNotFresh = true;
        }
      }
      if (_nodeWasProcessed(rt) &&
          (fingerprintChanged || busy || upstreamNotFresh)) {
        rt.version++;
        rt.inputFingerprint = node.inputFingerprint;
        rt.status = EffectCascadeNodeStatus.stale;
        rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeHistoryRestoreDownstreamPending;
        _markJobStale(rt.lastJobId, 'UPSTREAM_EFFECT_CHANGED:history_restore');
        clipsToRerun.add(node.clipId);
      } else if (fingerprintChanged) {
        rt.version++;
        rt.inputFingerprint = node.inputFingerprint;
      } else {
        rt.inputFingerprint = node.inputFingerprint;
      }
    }

    _dropPendingForMissingClips();
    if (toRestoreJobs.isNotEmpty) {
      controller.invalidationBridge.restoreMatchingFingerprints(toRestoreJobs);
    }
    if (restoredAny) {
      _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeHistoryRestored;
    }
    _notify();

    if (_autoRerunEnabled) {
      for (final cid in clipsToRerun) {
        if (!_cancelledClips.contains(cid)) _enqueueClip(cid);
      }
    }
  }

  void cancelCascadeForClip(String clipId) {
    if (_dead) return;
    _pending.remove(clipId);
    _cancelEpochByClip[clipId] = (_cancelEpochByClip[clipId] ?? 0) + 1;
    _cancelledClips.add(clipId);
    for (final job in session.backgroundScheduler.snapshot().jobs) {
      if (job.targetClipId == clipId &&
          job.status.isActive &&
          job.metadata.containsKey('cascadeNodeId')) {
        controller.backgroundCoordinator.cancel(job.jobId);
      }
    }
    for (final view in nodesForClip(clipId)) {
      if (!_isRerunnableAiStage(view.stage)) continue;
      final rt = _runtimeByNodeId[view.nodeId];
      if (rt == null) continue;
      if (rt.status != EffectCascadeNodeStatus.upToDate) {
        rt.status = EffectCascadeNodeStatus.stale;
        rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdateCanceled;
      }
    }
    _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdateCanceled;
    _notify();
    _completeWaitersIfIdle(clipId);
  }

  void retryCascadeForClip(String clipId) {
    if (_dead) return;
    _cancelledClips.remove(clipId);
    _lockedClips.remove(clipId);
    for (final view in nodesForClip(clipId)) {
      if (!_isRerunnableAiStage(view.stage)) continue;
      final rt = _runtimeByNodeId[view.nodeId];
      if (rt == null) continue;
      if (rt.status == EffectCascadeNodeStatus.failed ||
          rt.status == EffectCascadeNodeStatus.upstreamUnavailable ||
          rt.status == EffectCascadeNodeStatus.processorUnavailable) {
        rt.status = EffectCascadeNodeStatus.stale;
      }
    }
    final completer = Completer<void>();
    _waiters.putIfAbsent(clipId, () => []).add(completer);
    _pending[clipId] = true;
    _scheduleDrain();
    _notify();
  }

  /// Reruns all stale AI downstream nodes for [clipId] strictly in topological
  /// order. Manual entry point: runs once even when automatic rerun is off.
  Future<void> rerunDownstreamForClip(String clipId) {
    if (_dead) return Future<void>.value();
    _syncProjectIdentity();
    final completer = Completer<void>();
    _waiters.putIfAbsent(clipId, () => []).add(completer);
    _pending[clipId] = true;
    if (session.hasActivePanelSession) {
      _deferredPanelChange = true;
    } else {
      _scheduleDrain();
    }
    return completer.future;
  }

  bool _needsUpdate(_NodeRuntimeState rt, {required bool retryFailed}) {
    switch (rt.status) {
      case EffectCascadeNodeStatus.stale:
      case EffectCascadeNodeStatus.upstreamUnavailable:
      case EffectCascadeNodeStatus.processorUnavailable:
      case EffectCascadeNodeStatus.queued:
        return true;
      case EffectCascadeNodeStatus.failed:
        return retryFailed;
      case EffectCascadeNodeStatus.upToDate:
      case EffectCascadeNodeStatus.running:
        return false;
    }
  }

  List<EffectDependencyNode> _clipAiNodes(
    EffectDependencyGraph graph,
    String clipId,
  ) {
    final out = <EffectDependencyNode>[];
    for (final nodeId in graph.topologicalOrder) {
      final node = graph.nodesById[nodeId]!;
      if (node.clipId != clipId) continue;
      if (!_isRerunnableAiStage(node.stage)) continue;
      out.add(node);
    }
    return out;
  }

  ({bool ok, String? reason}) _checkDirectAiUpstreams(
    String clipId,
    EffectDependencyNode node,
    EffectDependencyGraph graph,
  ) {
    for (final upId in node.dependsOn) {
      final up = graph.nodesById[upId];
      if (up == null || !_isRerunnableAiStage(up.stage)) continue;
      final upRt = _runtimeByNodeId[upId];
      final requiresArtifact =
          up.stage == EffectDependencyStage.aiCutout ||
          up.stage == EffectDependencyStage.aiDenoise;
      final artifactMissing =
          requiresArtifact &&
          (upRt?.artifactPath == null || upRt!.artifactPath!.isEmpty);
      if (upRt == null ||
          upRt.status != EffectCascadeNodeStatus.upToDate ||
          artifactMissing) {
        return (ok: false, reason: CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpstreamIncomplete(up.labelZh, node.labelZh));
      }
    }
    return (ok: true, reason: null);
  }

  String? _configuredClipPath(String clipId, String key) {
    final clips = session.professionalPanelPreview['clips'];
    if (clips is Map) {
      final cfg = clips[clipId];
      if (cfg is Map) {
        final v = cfg[key];
        if (v is String && v.trim().isNotEmpty) return v;
      }
    }
    return null;
  }

  /// Explicit input for a targeted cascade run when no upstream processed
  /// artifact exists. Never falls back to another clip's media.
  String? _targetClipOwnInput(String clipId, EffectDependencyStage stage) {
    final video =
        stage == EffectDependencyStage.aiCutout ||
        stage == EffectDependencyStage.aiMaskTracking;
    if (video) {
      final vision = _configuredClipPath(clipId, 'visionMediaPath');
      if (vision != null) return vision;
    }
    final asr = _configuredClipPath(clipId, 'asrMediaPath');
    if (asr != null) return asr;
    return _resolveRawSourcePathForClip(clipId);
  }

  bool _jobCanceledForNode(String clipId, EffectDependencyStage stage) {
    final kind = switch (stage) {
      EffectDependencyStage.aiCutout => BackgroundTaskKind.aiCutout,
      EffectDependencyStage.aiMaskTracking => BackgroundTaskKind.aiMaskTracking,
      EffectDependencyStage.aiDenoise => BackgroundTaskKind.aiDenoise,
      EffectDependencyStage.localAsr => BackgroundTaskKind.localAsr,
      _ => null,
    };
    if (kind == null) return false;
    BackgroundMediaJob? latest;
    for (final job in session.backgroundScheduler.snapshot().jobs) {
      if (job.kind == kind && job.targetClipId == clipId) {
        latest = job;
      }
    }
    return latest != null && latest.status == BackgroundMediaJobStatus.canceled;
  }

  Future<void> _runClip(
    String clipId, {
    required bool manual,
    required int epoch,
  }) async {
    if (_dead || epoch != _projectEpoch || _cycleBlocked) return;
    if (_findClip(clipId) == null) return;
    if (_cancelledClips.contains(clipId) && !manual) return;
    if (manual) _cancelledClips.remove(clipId);

    final attempted = <String>{};
    var firstProblem = '';
    var ranAny = false;
    final cancelEpoch = _cancelEpochByClip[clipId] ?? 0;

    while (true) {
      if (_dead || epoch != _projectEpoch || _cycleBlocked) return;
      if (session.hasActivePanelSession) return;
      if (_cancelledClips.contains(clipId)) return;
      if ((_cancelEpochByClip[clipId] ?? 0) != cancelEpoch) return;
      if (!manual && !_autoRerunEnabled) return;
      if (_pending.containsKey(clipId)) return;
      final graph = _lastCommittedGraph;
      if (graph == null) return;
      if (_findClip(clipId) == null) return;

      EffectDependencyNode? next;
      for (final node in _clipAiNodes(graph, clipId)) {
        if (attempted.contains(node.nodeId)) continue;
        final rt = _runtimeByNodeId[node.nodeId];
        if (rt == null) continue;
        if (_needsUpdate(rt, retryFailed: manual)) {
          next = node;
          break;
        }
      }
      if (next == null) break;
      final node = next;
      attempted.add(node.nodeId);
      final rt = _runtimeByNodeId[node.nodeId]!;

      if (_isClipUnwritable(clipId)) {
        _lockedClips.add(clipId);
        rt.status = EffectCascadeNodeStatus.stale;
        rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeTrackLocked;
        rt.errorCode = 'FIELD_LOCKED';
        _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeTrackLocked;
        _notify();
        return;
      }

      final upstream = _checkDirectAiUpstreams(clipId, node, graph);
      if (!upstream.ok) {
        rt.status = EffectCascadeNodeStatus.upstreamUnavailable;
        rt.staleReason = upstream.reason;
        rt.errorCode = 'UPSTREAM_ARTIFACT_UNAVAILABLE';
        if (firstProblem.isEmpty) firstProblem = upstream.reason ?? '';
        _notify();
        continue;
      }

      final cached = rt.completedByFingerprint[rt.inputFingerprint];
      if (cached != null && _cacheValid(node, cached, graph)) {
        _restoreFromCache(rt, cached);
        _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeHistoryRestored;
        _notify();
        continue;
      }

      final token = (version: rt.version, fingerprint: rt.inputFingerprint);
      final previousArtifact = rt.artifactPath;
      rt.runSerial++;
      rt.status = EffectCascadeNodeStatus.running;
      final upstreamLabel =
          rt.upstreamLabelZh ?? _firstUpstreamLabel(graph, node);
      _lastStatusMessage = upstreamLabel == null
          ? CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdatingInOrder(node.labelZh)
          : CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdatingInOrder(node.labelZh, upstreamLabel: upstreamLabel);
      _notify();

      ({
        bool ok,
        String? inputPath,
        String? message,
        String? errorCode,
        bool processorUnavailable,
      })
      resolved;
      try {
        resolved = await _prepareUpstreamInputForNode(
          clipId: clipId,
          node: node,
          graph: graph,
        );
      } catch (_) {
        resolved = (
          ok: false,
          inputPath: null,
          message: CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpstreamPrepareFailed(node.labelZh),
          errorCode: 'UPSTREAM_PREPARE_FAILED',
          processorUnavailable: false,
        );
      }
      if (_dead || epoch != _projectEpoch) return;

      final superseded =
          !isRunTokenCurrent(clipId, node.stage, token) ||
          _pending.containsKey(clipId);
      if (superseded || session.hasActivePanelSession) {
        if (rt.status == EffectCascadeNodeStatus.running) {
          rt.status = EffectCascadeNodeStatus.stale;
        }
        if (session.hasActivePanelSession) {
          _deferredDiscardedNodeIds.add(node.nodeId);
          _deferredPanelChange = true;
          _notify();
          return;
        }
        _notify();
        continue;
      }
      if (_cancelledClips.contains(clipId)) {
        rt.status = EffectCascadeNodeStatus.stale;
        rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdateCanceled;
        _notify();
        return;
      }
      if (!resolved.ok) {
        rt.status = resolved.processorUnavailable
            ? EffectCascadeNodeStatus.processorUnavailable
            : EffectCascadeNodeStatus.upstreamUnavailable;
        rt.staleReason = resolved.message;
        rt.errorCode = resolved.errorCode;
        _lastStatusMessage = resolved.message;
        if (firstProblem.isEmpty) firstProblem = resolved.message ?? '';
        _notify();
        continue;
      }

      var inputPath = resolved.inputPath;
      if (inputPath == null || inputPath.isEmpty) {
        inputPath = _targetClipOwnInput(clipId, node.stage);
        if (inputPath == null || inputPath.isEmpty) {
          rt.status = EffectCascadeNodeStatus.upstreamUnavailable;
          rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpstreamSourceMediaUnavailable(node.labelZh);
          rt.errorCode = 'SOURCE_PATH_UNAVAILABLE';
          if (firstProblem.isEmpty) firstProblem = rt.staleReason!;
          _notify();
          continue;
        }
      }

      ranAny = true;
      var threw = false;
      try {
        switch (node.stage) {
          case EffectDependencyStage.aiCutout:
            await controller.runLocalPortraitMatte(
              mediaPath: inputPath,
              targetClipId: clipId,
            );
          case EffectDependencyStage.aiMaskTracking:
            await controller.runLocalVisionTrack(
              mediaPath: inputPath,
              targetClipId: clipId,
            );
          case EffectDependencyStage.aiDenoise:
            await controller.runLocalVoiceEnhance(
              mediaPath: inputPath,
              targetClipId: clipId,
            );
          case EffectDependencyStage.localAsr:
            await controller.runLocalWhisperAsr(
              mediaPath: inputPath,
              targetClipId: clipId,
            );
          default:
            break;
        }
      } catch (_) {
        threw = true;
      }

      if (_dead || epoch != _projectEpoch) return;

      if (session.hasActivePanelSession) {
        if (rt.status == EffectCascadeNodeStatus.running) {
          rt.status = EffectCascadeNodeStatus.stale;
        }
        _deferredDiscardedNodeIds.add(node.nodeId);
        _deferredPanelChange = true;
        _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeAdjustingDeferred;
        _notify();
        return;
      }

      if (_cancelledClips.contains(clipId) ||
          (_cancelEpochByClip[clipId] ?? 0) != cancelEpoch) {
        if (rt.status != EffectCascadeNodeStatus.upToDate) {
          rt.status = EffectCascadeNodeStatus.stale;
          rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdateCanceled;
        }
        _notify();
        return;
      }

      if (!isRunTokenCurrent(clipId, node.stage, token)) {
        if (rt.status == EffectCascadeNodeStatus.running) {
          rt.status = EffectCascadeNodeStatus.stale;
        }
        _notify();
        continue;
      }

      if (_isClipUnwritable(clipId)) {
        _lockedClips.add(clipId);
        rt.status = EffectCascadeNodeStatus.stale;
        rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeTrackLocked;
        rt.errorCode = 'FIELD_LOCKED';
        _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeTrackLocked;
        _notify();
        return;
      }

      if (rt.status == EffectCascadeNodeStatus.running) {
        if (_jobCanceledForNode(clipId, node.stage)) {
          _cancelledClips.add(clipId);
          _cancelEpochByClip[clipId] = (_cancelEpochByClip[clipId] ?? 0) + 1;
          rt.status = EffectCascadeNodeStatus.stale;
          rt.staleReason = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdateCanceled;
          _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdateCanceled;
          _notify();
          return;
        }
        rt.status = EffectCascadeNodeStatus.failed;
        rt.staleReason = threw
            ? CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeNodeExecutionException(node.labelZh)
            : CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeNodeIncomplete(node.labelZh);
        if (firstProblem.isEmpty) firstProblem = rt.staleReason!;
        _notify();
        continue;
      }

      if (rt.status == EffectCascadeNodeStatus.upToDate) {
        if (rt.artifactPath != previousArtifact) {
          _invalidateUpToDateDependents(clipId, node.nodeId, attempted);
        }
      } else if (firstProblem.isEmpty) {
        firstProblem = rt.staleReason ?? CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeNodeNotUpdated(node.labelZh);
      }
    }

    if (_dead || epoch != _projectEpoch) return;
    if (_pending.containsKey(clipId)) return;
    final latest = _lastCommittedGraph;
    final nodes = latest == null
        ? const <EffectDependencyNode>[]
        : _clipAiNodes(latest, clipId);
    final allFresh = nodes.every((n) {
      final rt = _runtimeByNodeId[n.nodeId];
      return rt == null || rt.status == EffectCascadeNodeStatus.upToDate;
    });
    if (allFresh && ranAny) {
      _lastStatusMessage = CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpdatedInOrder;
    } else if (!allFresh && firstProblem.isNotEmpty) {
      _lastStatusMessage = firstProblem;
    }
    _notify();
  }

  void _invalidateUpToDateDependents(
    String clipId,
    String upstreamNodeId,
    Set<String> attempted,
  ) {
    final graph = _lastCommittedGraph;
    if (graph == null) return;
    for (final node in _clipAiNodes(graph, clipId)) {
      if (!node.dependsOn.contains(upstreamNodeId)) continue;
      final rt = _runtimeByNodeId[node.nodeId];
      if (rt == null) continue;
      if (rt.status == EffectCascadeNodeStatus.upToDate) {
        final cached = rt.completedByFingerprint[rt.inputFingerprint];
        if (cached != null && _cacheValid(node, cached, graph)) continue;
        rt.status = EffectCascadeNodeStatus.stale;
        rt.version++;
        attempted.remove(node.nodeId);
      }
    }
  }

  Future<
    ({
      bool ok,
      String? inputPath,
      String? message,
      String? errorCode,
      bool processorUnavailable,
    })
  >
  _prepareUpstreamInputForNode({
    required String clipId,
    required EffectDependencyNode node,
    required EffectDependencyGraph graph,
  }) async {
    if (node.stage == EffectDependencyStage.aiCutout ||
        node.stage == EffectDependencyStage.aiMaskTracking) {
      if (node.stage == EffectDependencyStage.aiMaskTracking) {
        final cutoutId = EffectDependencyGraph.stageNodeId(
          clipId,
          EffectDependencyStage.aiCutout,
        );
        if (node.dependsOn.contains(cutoutId)) {
          final cutoutPath = _runtimeByNodeId[cutoutId]?.artifactPath;
          if (cutoutPath == null || cutoutPath.isEmpty) {
            return (
              ok: false,
              inputPath: null,
              message: CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadePortraitMatteUnavailable,
              errorCode: 'UPSTREAM_ARTIFACT_UNAVAILABLE',
              processorUnavailable: false,
            );
          }
          return (
            ok: true,
            inputPath: cutoutPath,
            message: null,
            errorCode: null,
            processorUnavailable: false,
          );
        }
      }

      final enabledVisualEffects = _enabledVisualEffectsForClip(clipId);
      if (enabledVisualEffects.isNotEmpty) {
        final proc = _processor;
        if (proc == null || !proc.isAvailable) {
          return (
            ok: false,
            inputPath: null,
            message: CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeProcessorUnavailableOnPlatform,
            errorCode: 'EFFECT_CHAIN_PROCESSOR_UNAVAILABLE',
            processorUnavailable: true,
          );
        }
        final fxFp =
            _visualEffectsFingerprint(clipId, graph) ?? node.inputFingerprint;
        final cacheKey = '$clipId:$fxFp';
        final cachedPath = _effectChainArtifactByClipAndFp[cacheKey];
        if (cachedPath != null && cachedPath.isNotEmpty) {
          return (
            ok: true,
            inputPath: cachedPath,
            message: null,
            errorCode: null,
            processorUnavailable: false,
          );
        }
        final clip = _findClip(clipId);
        final sourcePath = _resolveRawSourcePathForClip(clipId);
        if (sourcePath == null || sourcePath.isEmpty) {
          return (
            ok: false,
            inputPath: null,
            message: CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeSourceMediaPathUnavailable,
            errorCode: 'SOURCE_PATH_UNAVAILABLE',
            processorUnavailable: false,
          );
        }
        final res = await proc.process(
          EffectChainProcessRequest(
            clipId: clipId,
            sourcePath: sourcePath,
            sourceStartUs: clip?.sourceInUs ?? 0,
            sourceEndUs: (clip?.sourceInUs ?? 0) + (clip?.durationUs ?? 0),
            inputFingerprint: fxFp,
            effects: enabledVisualEffects,
          ),
        );
        if (!res.isOk || res.outputPath == null || res.outputPath!.isEmpty) {
          return (
            ok: false,
            inputPath: null,
            message:
                res.message ??
                CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeUpstreamChainFailed(res.errorCode ?? 'FAILED'),
            errorCode: res.errorCode ?? 'EFFECT_CHAIN_FAILED',
            processorUnavailable: false,
          );
        }
        _effectChainArtifactByClipAndFp[cacheKey] = res.outputPath!;
        return (
          ok: true,
          inputPath: res.outputPath,
          message: null,
          errorCode: null,
          processorUnavailable: false,
        );
      }
    }

    if (node.stage == EffectDependencyStage.localAsr) {
      final denoiseId = EffectDependencyGraph.stageNodeId(
        clipId,
        EffectDependencyStage.aiDenoise,
      );
      if (node.dependsOn.contains(denoiseId)) {
        final denoisePath = _runtimeByNodeId[denoiseId]?.artifactPath;
        if (denoisePath == null || denoisePath.isEmpty) {
          return (
            ok: false,
            inputPath: null,
            message: CascadeKeyframeRaster3PanelsStrings.forLocale(StudioUiLocale.zhHans).cascadeSpeechDenoiseUnavailable,
            errorCode: 'UPSTREAM_ARTIFACT_UNAVAILABLE',
            processorUnavailable: false,
          );
        }
        return (
          ok: true,
          inputPath: denoisePath,
          message: null,
          errorCode: null,
          processorUnavailable: false,
        );
      }
    }

    return (
      ok: true,
      inputPath: null,
      message: null,
      errorCode: null,
      processorUnavailable: false,
    );
  }

  EffectDependencyGraph _buildCurrentGraph() {
    final inputs = <ClipDependencyInput>[];
    final hasExportJobs = controller.queue.jobs.isNotEmpty;
    final hasPrerenderJobs = session.backgroundScheduler
        .snapshot()
        .jobs
        .any((j) => j.kind == BackgroundTaskKind.smartPreRender);

    for (final clip in session.clips) {
      final stages =
          _registeredStagesByClip[clip.id] ?? const <EffectDependencyStage>{};
      final mediaEntry = _findMediaForClip(clip);
      final sourceHash =
          mediaEntry?.source.sourceHash ?? 'clip:${clip.id}:no-media';
      final effects = _visualEffectsForClip(clip.id);
      inputs.add(
        ClipDependencyInput(
          clipId: clip.id,
          sourceContentHash: sourceHash,
          sourceStartUs: clip.sourceInUs,
          sourceEndUs: clip.sourceInUs + clip.durationUs,
          speed: clip.rate,
          visualEffects: effects,
          includeAiCutout: stages.contains(EffectDependencyStage.aiCutout),
          aiCutoutParams: {'backgroundMode': controller.mattingBackgroundMode},
          includeAiMaskTracking: stages.contains(
            EffectDependencyStage.aiMaskTracking,
          ),
          aiMaskTrackingParams: {'targetAspect': controller.aspectTarget},
          includeAiDenoise: stages.contains(EffectDependencyStage.aiDenoise),
          aiDenoiseParams: {'presetId': controller.voiceEnhancePresetId},
          includeLocalAsr: stages.contains(EffectDependencyStage.localAsr),
          includeSmartPreRender: hasPrerenderJobs,
          includeExportRender: hasExportJobs,
        ),
      );
    }
    return EffectDependencyGraph.build(inputs);
  }

  void _syncRuntimeFromGraph(EffectDependencyGraph graph) {
    for (final nodeId in graph.topologicalOrder) {
      final node = graph.nodesById[nodeId]!;
      final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
      if (rt.inputFingerprint.isEmpty) {
        rt.inputFingerprint = node.inputFingerprint;
      }
    }
  }

  List<ClipEffectSpec> _visualEffectsForClip(String clipId) {
    final nle = session.professionalPanelPreview['nleDocument'];
    if (nle is! Map) return const [];
    final clipsRaw = nle['clips'];
    final effectsRaw = nle['effects'];
    if (clipsRaw is! List || effectsRaw is! List) return const [];

    Map? clipMap;
    for (final c in clipsRaw) {
      if (c is Map && c['id'] == clipId) {
        clipMap = c;
        break;
      }
    }
    if (clipMap == null) return const [];
    final ids = clipMap['effectIds'];
    if (ids is! List || ids.isEmpty) return const [];

    final byId = <String, Map>{};
    for (final e in effectsRaw) {
      if (e is Map && e['id'] is String) {
        byId[e['id'] as String] = e;
      }
    }

    final result = <ClipEffectSpec>[];
    for (var i = 0; i < ids.length; i++) {
      final id = ids[i]?.toString();
      if (id == null) continue;
      final fx = byId[id];
      if (fx == null) continue;
      final type = fx['type']?.toString() ?? '';
      if (type == 'gain' || type == 'volume' || type.isEmpty) continue;
      final enabled = fx['enabled'] is bool ? fx['enabled'] as bool : true;
      final paramsRaw = fx['parameters'];
      final params = paramsRaw is Map
          ? Map<String, Object?>.from(paramsRaw)
          : const <String, Object?>{};
      result.add(
        ClipEffectSpec(
          effectId: id,
          type: type,
          enabled: enabled,
          order: i,
          parameters: params,
        ),
      );
    }
    return result;
  }

  List<ClipEffectSpec> _enabledVisualEffectsForClip(String clipId) =>
      _visualEffectsForClip(clipId).where((e) => e.enabled).toList();

  String? _visualEffectsFingerprint(
    String clipId,
    EffectDependencyGraph graph,
  ) {
    EffectDependencyNode? lastFx;
    for (final id in graph.topologicalOrder) {
      final n = graph.nodesById[id]!;
      if (n.clipId == clipId &&
          n.stage == EffectDependencyStage.visualEffect) {
        lastFx = n;
      }
    }
    return lastFx?.inputFingerprint;
  }

  WorkbenchClip? _findClip(String clipId) {
    for (final c in session.clips) {
      if (c.id == clipId) return c;
    }
    return null;
  }

  MediaBinEntry? _findMediaForClip(WorkbenchClip clip) {
    final aid = clip.assetId;
    if (aid == null) return null;
    for (final m in session.media) {
      if (m.source.assetId == aid) return m;
    }
    return null;
  }

  String? _resolveRawSourcePathForClip(String clipId) {
    final clip = _findClip(clipId);
    if (clip == null) return null;
    return _findMediaForClip(clip)?.source.uri;
  }

  String? _firstUpstreamLabel(
    EffectDependencyGraph graph,
    EffectDependencyNode node,
  ) {
    if (node.dependsOn.isEmpty) return null;
    return graph.nodesById[node.dependsOn.first]?.labelZh;
  }

  static bool _isRerunnableAiStage(EffectDependencyStage stage) =>
      stage == EffectDependencyStage.aiCutout ||
      stage == EffectDependencyStage.aiMaskTracking ||
      stage == EffectDependencyStage.aiDenoise ||
      stage == EffectDependencyStage.localAsr;

  static EffectDependencyStage? _stageForKind(BackgroundTaskKind kind) =>
      switch (kind) {
        BackgroundTaskKind.aiCutout => EffectDependencyStage.aiCutout,
        BackgroundTaskKind.aiMaskTracking =>
          EffectDependencyStage.aiMaskTracking,
        BackgroundTaskKind.aiDenoise => EffectDependencyStage.aiDenoise,
        BackgroundTaskKind.localAsr => EffectDependencyStage.localAsr,
        _ => null,
      };
}
