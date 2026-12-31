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

  String get labelZh => switch (this) {
    EffectCascadeNodeStatus.upToDate => '最新',
    EffectCascadeNodeStatus.stale => '上游已变化，待重跑',
    EffectCascadeNodeStatus.queued => '排队中',
    EffectCascadeNodeStatus.running => '运行中',
    EffectCascadeNodeStatus.failed => '失败',
    EffectCascadeNodeStatus.upstreamUnavailable => '上游产物不可用',
    EffectCascadeNodeStatus.processorUnavailable => '当前平台不可用',
  };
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
  });

  final String inputFingerprint;
  final String? artifactPath;
  final String? jobId;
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
  final Map<String, _CachedNodeResult> completedByFingerprint = {};
}

/// Coordinates per-clip effect dependency invalidation and topological reruns.
class EffectDependencyCascadeController extends ChangeNotifier {
  EffectDependencyCascadeController({
    required this.session,
    required this.controller,
    EffectChainProcessor? processor,
  }) {
    _processor = processor;
    _lastCommittedGraph = _buildCurrentGraph();
    _syncRuntimeFromGraph(_lastCommittedGraph!);
  }

  final DesktopWorkbenchSession session;
  final ProfessionalWorkbenchController controller;

  EffectChainProcessor? _processor;
  EffectChainProcessor? get processor => _processor;

  bool _autoRerunEnabled = false;
  bool get autoRerunEnabled => _autoRerunEnabled;
  set autoRerunEnabled(bool value) {
    if (_autoRerunEnabled == value) return;
    _autoRerunEnabled = value;
    notifyListeners();
  }

  void setProcessor(EffectChainProcessor? processor) {
    _processor = processor;
    notifyListeners();
  }

  final Map<String, Set<EffectDependencyStage>> _registeredStagesByClip = {};
  final Map<String, _NodeRuntimeState> _runtimeByNodeId = {};
  final Map<String, String> _effectChainArtifactByClipAndFp = {};
  final Set<String> _rerunningClips = {};

  EffectDependencyGraph? _lastCommittedGraph;
  EffectDependencyGraph? get currentGraph => _lastCommittedGraph;

  String? _lastStatusMessage;
  String? get lastStatusMessage => _lastStatusMessage;

  String? _lastErrorCode;
  String? get lastErrorCode => _lastErrorCode;

  /// Ensure a clip has [stage] tracked in its dependency graph.
  void ensureStageRegistered(String clipId, EffectDependencyStage stage) {
    final set = _registeredStagesByClip.putIfAbsent(clipId, () => {});
    if (set.add(stage)) {
      final graph = _buildCurrentGraph();
      _lastCommittedGraph = graph;
      _syncRuntimeFromGraph(graph);
      notifyListeners();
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
  jobDependencyInfoFor(String clipId, BackgroundTaskKind kind) {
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
    for (final upId in node.dependsOn) {
      final upJobId = _runtimeByNodeId[upId]?.lastJobId;
      if (upJobId != null && upJobId.isNotEmpty) {
        deps.add(upJobId);
      }
    }
    final topoIdx = graph.topologicalIndexOf(nodeId);
    final upLabel = _firstUpstreamLabel(graph, node) ?? '源媒体';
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
    );
    notifyListeners();
  }

  /// Called by [ProfessionalWorkbenchController] on committed project changes.
  void onProjectChanged(ProjectChangeInput change) {
    if (session.hasActivePanelSession) return;
    _reconcileWithCurrentProject(isHistoryRestore: false);
  }

  /// Called by [ProfessionalWorkbenchController] on Undo/Redo history restore.
  void onHistoryRestored() {
    _reconcileWithCurrentProject(isHistoryRestore: true);
  }

  /// Notify the cascade that an AI parameter (e.g. voice denoise preset or
  /// matting background mode) changed and should be reflected in the graph.
  void notifyAiParameterChanged(String clipId) {
    _reconcileWithCurrentProject(isHistoryRestore: false);
  }

  void _reconcileWithCurrentProject({required bool isHistoryRestore}) {
    EffectDependencyGraph nextGraph;
    try {
      nextGraph = _buildCurrentGraph();
    } on EffectDependencyCycleException catch (e) {
      _lastErrorCode = e.code;
      _lastStatusMessage = '检测到效果依赖环（${e.code}），已拒绝级联重跑';
      notifyListeners();
      return;
    }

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
      return;
    }

    final clipsToAutoRerun = <String>{};
    final scheduler = session.backgroundScheduler;

    for (final nodeId in diff.directlyChangedNodeIds) {
      final node = nextGraph.nodesById[nodeId];
      if (node == null) continue;
      final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
      if (rt.inputFingerprint != node.inputFingerprint) {
        rt.version++;
        rt.inputFingerprint = node.inputFingerprint;
      }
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
      final triggerLabel = triggerNode?.labelZh ?? '上游效果';
      rt.upstreamLabelZh = triggerLabel;
      rt.staleReason = '因上游 $triggerLabel 变化';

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

      rt.status = EffectCascadeNodeStatus.stale;
      final existingJobId = rt.lastJobId;
      if (existingJobId != null) {
        final job = scheduler.job(existingJobId);
        if (job != null &&
            (job.status == BackgroundMediaJobStatus.completed ||
                job.status == BackgroundMediaJobStatus.queued)) {
          scheduler.markStale(
            existingJobId,
            reason: 'UPSTREAM_EFFECT_CHANGED:${triggerId ?? nodeId}',
          );
        }
      }
      if (_isRerunnableAiStage(node.stage)) {
        clipsToAutoRerun.add(node.clipId);
      }
    }

    _syncRuntimeFromGraph(nextGraph);
    _lastStatusMessage = diff.invalidatedDownstreamNodeIds.isEmpty
        ? null
        : '上游效果已变化，${diff.invalidatedDownstreamNodeIds.length} 个下游节点待更新';
    notifyListeners();

    if (_autoRerunEnabled && clipsToAutoRerun.isNotEmpty) {
      for (final cid in clipsToAutoRerun) {
        scheduleMicrotask(() {
          unawaited(rerunDownstreamForClip(cid));
        });
      }
    }
  }

  void _handleHistoryRestore(EffectDependencyGraph restoredGraph) {
    final scheduler = session.backgroundScheduler;
    final toRestoreJobs = <String, String>{};

    for (final nodeId in restoredGraph.topologicalOrder) {
      final node = restoredGraph.nodesById[nodeId]!;
      final rt = _runtimeByNodeId.putIfAbsent(nodeId, _NodeRuntimeState.new);
      final cached = rt.completedByFingerprint[node.inputFingerprint];
      if (cached != null) {
        rt.version++;
        rt.inputFingerprint = node.inputFingerprint;
        rt.status = EffectCascadeNodeStatus.upToDate;
        rt.staleReason = null;
        rt.errorCode = null;
        rt.artifactPath = cached.artifactPath;
        rt.lastJobId = cached.jobId;
        if (cached.jobId != null) {
          final job = scheduler.job(cached.jobId!);
          if (job != null && job.stale) {
            toRestoreJobs[job.jobId] = job.fingerprint;
          }
        }
      } else if (rt.inputFingerprint.isNotEmpty &&
          rt.inputFingerprint != node.inputFingerprint &&
          _isRerunnableAiStage(node.stage)) {
        rt.version++;
        rt.inputFingerprint = node.inputFingerprint;
        rt.status = EffectCascadeNodeStatus.stale;
        rt.staleReason = '历史状态已恢复，下游需按新指纹更新';
        if (rt.lastJobId != null) {
          final job = scheduler.job(rt.lastJobId!);
          if (job != null && !job.stale) {
            scheduler.markStale(
              job.jobId,
              reason: 'UPSTREAM_EFFECT_CHANGED:history_restore',
            );
          }
        }
      } else {
        rt.inputFingerprint = node.inputFingerprint;
      }
    }

    if (toRestoreJobs.isNotEmpty) {
      controller.invalidationBridge.restoreMatchingFingerprints(toRestoreJobs);
    }
    notifyListeners();
  }

  /// Reruns all stale AI downstream nodes for [clipId] strictly in topological order.
  Future<void> rerunDownstreamForClip(String clipId) async {
    if (_rerunningClips.contains(clipId)) return;
    _rerunningClips.add(clipId);
    try {
      final graph = _lastCommittedGraph ?? _buildCurrentGraph();
      final staleAiNodes = <EffectDependencyNode>[];
      for (final nodeId in graph.topologicalOrder) {
        final node = graph.nodesById[nodeId]!;
        if (node.clipId != clipId) continue;
        if (!_isRerunnableAiStage(node.stage)) continue;
        final rt = _runtimeByNodeId[nodeId];
        if (rt != null &&
            (rt.status == EffectCascadeNodeStatus.stale ||
                rt.status == EffectCascadeNodeStatus.upstreamUnavailable ||
                rt.status == EffectCascadeNodeStatus.processorUnavailable)) {
          staleAiNodes.add(node);
        }
      }

      if (staleAiNodes.isEmpty) return;

      for (final node in staleAiNodes) {
        final rt = _runtimeByNodeId[node.nodeId]!;
        rt.status = EffectCascadeNodeStatus.queued;
      }
      notifyListeners();

      final previousSelected = _selectedClipId();
      if (session.clips.any((c) => c.id == clipId) &&
          previousSelected != clipId) {
        session.selectClip(clipId);
      }

      try {
        for (final node in staleAiNodes) {
          final rt = _runtimeByNodeId[node.nodeId]!;
          final latestGraph = _lastCommittedGraph ?? graph;
          final latestNode = latestGraph.nodesById[node.nodeId];
          if (latestNode == null) continue;

          final resolved = await _prepareUpstreamInputForNode(
            clipId: clipId,
            node: latestNode,
            graph: latestGraph,
          );
          if (!resolved.ok) {
            rt.status = resolved.processorUnavailable
                ? EffectCascadeNodeStatus.processorUnavailable
                : EffectCascadeNodeStatus.upstreamUnavailable;
            rt.staleReason = resolved.message;
            rt.errorCode = resolved.errorCode;
            _lastStatusMessage = resolved.message;
            notifyListeners();
            continue;
          }

          rt.status = EffectCascadeNodeStatus.running;
          notifyListeners();

          switch (latestNode.stage) {
            case EffectDependencyStage.aiCutout:
              await controller.runLocalPortraitMatte(
                mediaPath: resolved.inputPath,
              );
            case EffectDependencyStage.aiMaskTracking:
              await controller.runLocalVisionTrack(
                mediaPath: resolved.inputPath,
              );
            case EffectDependencyStage.aiDenoise:
              await controller.runLocalVoiceEnhance(
                mediaPath: resolved.inputPath,
              );
            case EffectDependencyStage.localAsr:
              await controller.runLocalWhisperAsr(
                mediaPath: resolved.inputPath,
              );
            default:
              break;
          }

          if (rt.status == EffectCascadeNodeStatus.running) {
            rt.status = EffectCascadeNodeStatus.failed;
            notifyListeners();
          }
        }
      } finally {
        if (previousSelected != null &&
            previousSelected != _selectedClipId() &&
            session.clips.any((c) => c.id == previousSelected)) {
          session.selectClip(previousSelected);
        }
      }
    } finally {
      _rerunningClips.remove(clipId);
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
              message: '上游人像抠像产物不可用，拒绝回退原始媒体',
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
            message: '当前平台不可用真实效果链处理',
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
            message: '源媒体路径不可用',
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
                '上游效果链处理失败（${res.errorCode ?? "FAILED"}），不回退原始媒体',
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
            message: '上游语音降噪产物不可用，拒绝回退原始媒体',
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

  String? _selectedClipId() {
    for (final c in session.clips) {
      if (c.selected) return c.id;
    }
    return null;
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
