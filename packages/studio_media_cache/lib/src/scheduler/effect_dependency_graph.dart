/// Pure Dart clip effect dependency DAG, topological ordering, cycle detection,
/// upstream fingerprint chain, and diffing for cascade invalidation.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'canonical_json.dart';
import 'project_invalidation_bridge.dart';
import 'task_kind.dart';

/// Error code thrown when an effect dependency graph contains a cycle.
const String kEffectDependencyCycleErrorCode = 'EFFECT_DEPENDENCY_CYCLE';

/// Renderer fixed compositing order for built-in raster visual effects.
const List<String> kVisualEffectFixedOrder = <String>[
  'crop',
  'transform2d',
  'colorBasic',
  'opacity',
];

/// Stage of a node within a clip's effect dependency chain.
enum EffectDependencyStage {
  source,
  visualEffect,
  aiCutout,
  aiMaskTracking,
  aiDenoise,
  localAsr,
  smartPreRender,
  exportRender;

  String get labelZh => switch (this) {
    EffectDependencyStage.source => '源媒体',
    EffectDependencyStage.visualEffect => '画面效果',
    EffectDependencyStage.aiCutout => '人像抠像',
    EffectDependencyStage.aiMaskTracking => '视觉主体追踪',
    EffectDependencyStage.aiDenoise => '语音降噪',
    EffectDependencyStage.localAsr => '本地字幕识别',
    EffectDependencyStage.smartPreRender => '智能预渲染',
    EffectDependencyStage.exportRender => '导出渲染',
  };

  BackgroundTaskKind? get backgroundTaskKind => switch (this) {
    EffectDependencyStage.aiCutout => BackgroundTaskKind.aiCutout,
    EffectDependencyStage.aiMaskTracking => BackgroundTaskKind.aiMaskTracking,
    EffectDependencyStage.aiDenoise => BackgroundTaskKind.aiDenoise,
    EffectDependencyStage.localAsr => BackgroundTaskKind.localAsr,
    EffectDependencyStage.smartPreRender => BackgroundTaskKind.smartPreRender,
    EffectDependencyStage.exportRender => BackgroundTaskKind.exportRender,
    EffectDependencyStage.source || EffectDependencyStage.visualEffect => null,
  };
}

/// Logical processing branch so video and audio chains stay independent.
enum EffectDependencyBranch { shared, video, audio, sink }

/// Exception thrown fail-closed when a dependency cycle is detected.
final class EffectDependencyCycleException implements Exception {
  const EffectDependencyCycleException({
    required this.cycleNodeIds,
    this.code = kEffectDependencyCycleErrorCode,
    this.message = 'Effect dependency graph contains a cycle.',
  });

  final String code;
  final List<String> cycleNodeIds;
  final String message;

  @override
  String toString() =>
      'EffectDependencyCycleException($code: $message nodes=$cycleNodeIds)';
}

/// Directed dependency edge from [fromNodeId] (upstream) to [toNodeId] (downstream).
final class EffectDependencyEdge {
  const EffectDependencyEdge({
    required this.fromNodeId,
    required this.toNodeId,
  });

  final String fromNodeId;
  final String toNodeId;

  @override
  bool operator ==(Object other) =>
      other is EffectDependencyEdge &&
      other.fromNodeId == fromNodeId &&
      other.toNodeId == toNodeId;

  @override
  int get hashCode => Object.hash(fromNodeId, toNodeId);
}

/// Descriptor for a single document visual effect on a clip.
final class ClipEffectSpec {
  const ClipEffectSpec({
    required this.effectId,
    required this.type,
    required this.enabled,
    required this.order,
    this.parameters = const {},
  });

  final String effectId;
  final String type;
  final bool enabled;
  final int order;
  final Map<String, Object?> parameters;
}

/// Input snapshot for one clip used to build an [EffectDependencyGraph].
final class ClipDependencyInput {
  const ClipDependencyInput({
    required this.clipId,
    required this.sourceContentHash,
    required this.sourceStartUs,
    required this.sourceEndUs,
    this.speed = 1.0,
    this.visualEffects = const [],
    this.includeAiCutout = false,
    this.aiCutoutParams = const {},
    this.includeAiMaskTracking = false,
    this.aiMaskTrackingParams = const {},
    this.includeAiDenoise = false,
    this.aiDenoiseParams = const {},
    this.includeLocalAsr = false,
    this.localAsrParams = const {},
    this.includeSmartPreRender = false,
    this.includeExportRender = false,
  });

  final String clipId;
  final String sourceContentHash;
  final int sourceStartUs;
  final int sourceEndUs;
  final double speed;
  final List<ClipEffectSpec> visualEffects;
  final bool includeAiCutout;
  final Map<String, Object?> aiCutoutParams;
  final bool includeAiMaskTracking;
  final Map<String, Object?> aiMaskTrackingParams;
  final bool includeAiDenoise;
  final Map<String, Object?> aiDenoiseParams;
  final bool includeLocalAsr;
  final Map<String, Object?> localAsrParams;
  final bool includeSmartPreRender;
  final bool includeExportRender;
}

/// One node in an [EffectDependencyGraph].
final class EffectDependencyNode {
  const EffectDependencyNode({
    required this.nodeId,
    required this.clipId,
    required this.stage,
    required this.order,
    required this.labelZh,
    required this.paramsFingerprint,
    required this.inputFingerprint,
    required this.enabled,
    required this.branch,
    required this.dependsOn,
    this.effectType,
    this.effectId,
  });

  final String nodeId;
  final String clipId;
  final EffectDependencyStage stage;
  final int order;
  final String labelZh;
  final String paramsFingerprint;
  final String inputFingerprint;
  final bool enabled;
  final EffectDependencyBranch branch;
  final List<String> dependsOn;
  final String? effectType;
  final String? effectId;
}

/// Result of comparing two [EffectDependencyGraph] snapshots.
final class EffectDependencyDiff {
  const EffectDependencyDiff({
    required this.directlyChangedNodeIds,
    required this.invalidatedDownstreamNodeIds,
    required this.unaffectedNodeIds,
    required this.triggerByDownstreamNodeId,
  });

  /// Nodes added, removed, parameter-changed, toggled, or reordered directly.
  final Set<String> directlyChangedNodeIds;

  /// Transitive downstream nodes in topological order whose input fingerprint changed.
  final List<String> invalidatedDownstreamNodeIds;

  /// Nodes present in [after] whose input fingerprint did not change.
  final Set<String> unaffectedNodeIds;

  /// For each invalidated downstream node, the upstream changed node that triggered it.
  final Map<String, String> triggerByDownstreamNodeId;
}

/// Web-safe request contract for materializing an upstream visual effect chain.
final class EffectChainProcessRequest {
  const EffectChainProcessRequest({
    required this.clipId,
    required this.sourcePath,
    required this.sourceStartUs,
    required this.sourceEndUs,
    required this.inputFingerprint,
    required this.effects,
  });

  final String clipId;
  final String sourcePath;
  final int sourceStartUs;
  final int sourceEndUs;
  final String inputFingerprint;
  final List<ClipEffectSpec> effects;
}

/// Web-safe result contract for [EffectChainProcessor].
final class EffectChainProcessResult {
  const EffectChainProcessResult._({
    required this.isOk,
    this.outputPath,
    this.errorCode,
    this.message,
  });

  const EffectChainProcessResult.ok({
    required String outputPath,
    String? message,
  }) : this._(isOk: true, outputPath: outputPath, message: message);

  const EffectChainProcessResult.failure({
    required String errorCode,
    String? message,
  }) : this._(isOk: false, errorCode: errorCode, message: message);

  final bool isOk;
  final String? outputPath;
  final String? errorCode;
  final String? message;
}

/// Web-safe interface for a platform effect-chain processor (injected on desktop).
abstract interface class EffectChainProcessor {
  bool get isAvailable;
  String get capabilityNote;
  Future<EffectChainProcessResult> process(EffectChainProcessRequest request);
}

String _sha256Canonical(Object? value) {
  return sha256.convert(utf8.encode(canonicalJson(value))).toString();
}

String _visualEffectLabelZh(String type) {
  return switch (type) {
    'crop' => '画面裁剪',
    'transform2d' => '画面变换',
    'colorBasic' => '基础调色',
    'opacity' => '不透明度',
    'blur' => '画面模糊',
    'lut' => 'LUT 风格',
    'vignette' => '暗角',
    'sharpen' => '锐化',
    _ => '画面效果($type)',
  };
}

List<ClipEffectSpec> _normalizeVisualEffectOrder(List<ClipEffectSpec> effects) {
  if (effects.length <= 1) return List<ClipEffectSpec>.of(effects);
  final indexed = effects.asMap().entries.toList();
  // Sort by input order first.
  indexed.sort((a, b) => a.value.order.compareTo(b.value.order));
  final ordered = indexed.map((e) => e.value).toList();
  // If all effects are in kVisualEffectFixedOrder, sort by fixed compositing order
  // so reordering fixed-order effects that do not change actual compositing result
  // produces the same normalized chain.
  final allFixed = ordered.every(
    (e) => kVisualEffectFixedOrder.contains(e.type),
  );
  if (allFixed) {
    ordered.sort((a, b) {
      final ai = kVisualEffectFixedOrder.indexOf(a.type);
      final bi = kVisualEffectFixedOrder.indexOf(b.type);
      if (ai != bi) return ai.compareTo(bi);
      return a.effectId.compareTo(b.effectId);
    });
  }
  return ordered;
}

final class _PendingNode {
  _PendingNode({
    required this.nodeId,
    required this.clipId,
    required this.stage,
    required this.order,
    required this.labelZh,
    required this.enabled,
    required this.branch,
    required this.sourceContentHash,
    required this.sourceStartUs,
    required this.sourceEndUs,
    required this.paramsMap,
    this.effectType,
    this.effectId,
  });

  final String nodeId;
  final String clipId;
  final EffectDependencyStage stage;
  final int order;
  final String labelZh;
  final bool enabled;
  final EffectDependencyBranch branch;
  final String sourceContentHash;
  final int sourceStartUs;
  final int sourceEndUs;
  final Map<String, Object?> paramsMap;
  final String? effectType;
  final String? effectId;
  final List<String> upstream = [];
}

/// Immutable per-project effect dependency DAG.
final class EffectDependencyGraph {
  const EffectDependencyGraph._(
    this._topologicalIndex,
    this._downstreamMap, {
    required this.nodesById,
    required this.edges,
    required this.topologicalOrder,
  });

  final Map<String, EffectDependencyNode> nodesById;
  final List<EffectDependencyEdge> edges;
  final List<String> topologicalOrder;
  final Map<String, int> _topologicalIndex;
  final Map<String, List<String>> _downstreamMap;

  static String sourceNodeId(String clipId) => 'clip:$clipId:source';

  static String effectNodeId(String clipId, String effectId) =>
      'clip:$clipId:effect:$effectId';

  static String stageNodeId(String clipId, EffectDependencyStage stage) =>
      'clip:$clipId:${stage.name}';

  int topologicalIndexOf(String nodeId) => _topologicalIndex[nodeId] ?? -1;

  List<String> upstreamOf(String nodeId) =>
      nodesById[nodeId]?.dependsOn ?? const [];

  List<String> downstreamOf(String nodeId) =>
      _downstreamMap[nodeId] ?? const [];

  List<String> transitiveDownstreamOf(Iterable<String> startNodeIds) {
    final visited = <String>{};
    final queue = <String>[];
    for (final start in startNodeIds) {
      for (final next in downstreamOf(start)) {
        if (visited.add(next)) {
          queue.add(next);
        }
      }
    }
    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      for (final next in downstreamOf(current)) {
        if (visited.add(next)) {
          queue.add(next);
        }
      }
    }
    final ordered = visited.toList()
      ..sort((a, b) => topologicalIndexOf(a).compareTo(topologicalIndexOf(b)));
    return List.unmodifiable(ordered);
  }

  /// Build an [EffectDependencyGraph] from clip snapshots.
  /// Throws [EffectDependencyCycleException] with [kEffectDependencyCycleErrorCode]
  /// if any cycle exists.
  static EffectDependencyGraph build(
    List<ClipDependencyInput> clips, {
    List<EffectDependencyEdge> extraEdges = const [],
  }) {
    final pending = <String, _PendingNode>{};
    final edgeList = <EffectDependencyEdge>[];
    final edgeSet = <EffectDependencyEdge>{};

    void addEdge(String from, String to) {
      if (!pending.containsKey(from) || !pending.containsKey(to)) return;
      final edge = EffectDependencyEdge(fromNodeId: from, toNodeId: to);
      if (edgeSet.add(edge)) {
        edgeList.add(edge);
        pending[to]!.upstream.add(from);
      }
    }

    for (final clip in clips) {
      final srcId = sourceNodeId(clip.clipId);
      pending[srcId] = _PendingNode(
        nodeId: srcId,
        clipId: clip.clipId,
        stage: EffectDependencyStage.source,
        order: 0,
        labelZh: EffectDependencyStage.source.labelZh,
        enabled: true,
        branch: EffectDependencyBranch.shared,
        sourceContentHash: clip.sourceContentHash,
        sourceStartUs: clip.sourceStartUs,
        sourceEndUs: clip.sourceEndUs,
        paramsMap: {
          'speed': clip.speed,
          'sourceStartUs': clip.sourceStartUs,
          'sourceEndUs': clip.sourceEndUs,
        },
      );

      // Visual chain: source -> visualEffects (normalized order) -> aiCutout -> aiMaskTracking
      var lastVisualId = srcId;
      final normalizedEffects = _normalizeVisualEffectOrder(clip.visualEffects);
      for (var i = 0; i < normalizedEffects.length; i++) {
        final fx = normalizedEffects[i];
        final fxNodeId = effectNodeId(clip.clipId, fx.effectId);
        pending[fxNodeId] = _PendingNode(
          nodeId: fxNodeId,
          clipId: clip.clipId,
          stage: EffectDependencyStage.visualEffect,
          order: i,
          labelZh: _visualEffectLabelZh(fx.type),
          enabled: fx.enabled,
          branch: EffectDependencyBranch.video,
          sourceContentHash: clip.sourceContentHash,
          sourceStartUs: clip.sourceStartUs,
          sourceEndUs: clip.sourceEndUs,
          paramsMap: {
            'effectId': fx.effectId,
            'type': fx.type,
            'enabled': fx.enabled,
            'effectiveOrder': i,
            'parameters': fx.parameters,
          },
          effectType: fx.type,
          effectId: fx.effectId,
        );
        addEdge(lastVisualId, fxNodeId);
        lastVisualId = fxNodeId;
      }

      if (clip.includeAiCutout) {
        final id = stageNodeId(clip.clipId, EffectDependencyStage.aiCutout);
        pending[id] = _PendingNode(
          nodeId: id,
          clipId: clip.clipId,
          stage: EffectDependencyStage.aiCutout,
          order: normalizedEffects.length + 1,
          labelZh: EffectDependencyStage.aiCutout.labelZh,
          enabled: true,
          branch: EffectDependencyBranch.video,
          sourceContentHash: clip.sourceContentHash,
          sourceStartUs: clip.sourceStartUs,
          sourceEndUs: clip.sourceEndUs,
          paramsMap: clip.aiCutoutParams,
        );
        addEdge(lastVisualId, id);
        lastVisualId = id;
      }

      if (clip.includeAiMaskTracking) {
        final id = stageNodeId(
          clip.clipId,
          EffectDependencyStage.aiMaskTracking,
        );
        pending[id] = _PendingNode(
          nodeId: id,
          clipId: clip.clipId,
          stage: EffectDependencyStage.aiMaskTracking,
          order: normalizedEffects.length + 2,
          labelZh: EffectDependencyStage.aiMaskTracking.labelZh,
          enabled: true,
          branch: EffectDependencyBranch.video,
          sourceContentHash: clip.sourceContentHash,
          sourceStartUs: clip.sourceStartUs,
          sourceEndUs: clip.sourceEndUs,
          paramsMap: clip.aiMaskTrackingParams,
        );
        addEdge(lastVisualId, id);
        lastVisualId = id;
      }

      // Audio chain: source -> aiDenoise -> localAsr (completely separate from visualEffects)
      var lastAudioId = srcId;
      if (clip.includeAiDenoise) {
        final id = stageNodeId(clip.clipId, EffectDependencyStage.aiDenoise);
        pending[id] = _PendingNode(
          nodeId: id,
          clipId: clip.clipId,
          stage: EffectDependencyStage.aiDenoise,
          order: 1,
          labelZh: EffectDependencyStage.aiDenoise.labelZh,
          enabled: true,
          branch: EffectDependencyBranch.audio,
          sourceContentHash: clip.sourceContentHash,
          sourceStartUs: clip.sourceStartUs,
          sourceEndUs: clip.sourceEndUs,
          paramsMap: clip.aiDenoiseParams,
        );
        addEdge(lastAudioId, id);
        lastAudioId = id;
      }

      if (clip.includeLocalAsr) {
        final id = stageNodeId(clip.clipId, EffectDependencyStage.localAsr);
        pending[id] = _PendingNode(
          nodeId: id,
          clipId: clip.clipId,
          stage: EffectDependencyStage.localAsr,
          order: 2,
          labelZh: EffectDependencyStage.localAsr.labelZh,
          enabled: true,
          branch: EffectDependencyBranch.audio,
          sourceContentHash: clip.sourceContentHash,
          sourceStartUs: clip.sourceStartUs,
          sourceEndUs: clip.sourceEndUs,
          paramsMap: clip.localAsrParams,
        );
        addEdge(lastAudioId, id);
        lastAudioId = id;
      }

      // Sinks: smartPreRender & exportRender
      if (clip.includeSmartPreRender) {
        final id = stageNodeId(
          clip.clipId,
          EffectDependencyStage.smartPreRender,
        );
        pending[id] = _PendingNode(
          nodeId: id,
          clipId: clip.clipId,
          stage: EffectDependencyStage.smartPreRender,
          order: 100,
          labelZh: EffectDependencyStage.smartPreRender.labelZh,
          enabled: true,
          branch: EffectDependencyBranch.sink,
          sourceContentHash: clip.sourceContentHash,
          sourceStartUs: clip.sourceStartUs,
          sourceEndUs: clip.sourceEndUs,
          paramsMap: const {},
        );
        addEdge(lastVisualId, id);
        if (lastAudioId != srcId) {
          addEdge(lastAudioId, id);
        }
      }

      if (clip.includeExportRender) {
        final id = stageNodeId(clip.clipId, EffectDependencyStage.exportRender);
        pending[id] = _PendingNode(
          nodeId: id,
          clipId: clip.clipId,
          stage: EffectDependencyStage.exportRender,
          order: 101,
          labelZh: EffectDependencyStage.exportRender.labelZh,
          enabled: true,
          branch: EffectDependencyBranch.sink,
          sourceContentHash: clip.sourceContentHash,
          sourceStartUs: clip.sourceStartUs,
          sourceEndUs: clip.sourceEndUs,
          paramsMap: const {},
        );
        addEdge(lastVisualId, id);
        if (lastAudioId != srcId) {
          addEdge(lastAudioId, id);
        }
      }
    }

    for (final extra in extraEdges) {
      addEdge(extra.fromNodeId, extra.toNodeId);
    }

    // Kahn's topological sort with deterministic tie-breaking.
    final inDegree = <String, int>{
      for (final id in pending.keys) id: 0,
    };
    final downstream = <String, List<String>>{
      for (final id in pending.keys) id: <String>[],
    };
    for (final edge in edgeList) {
      inDegree[edge.toNodeId] = (inDegree[edge.toNodeId] ?? 0) + 1;
      downstream[edge.fromNodeId]!.add(edge.toNodeId);
    }

    int compareNodeIds(String a, String b) {
      final na = pending[a]!;
      final nb = pending[b]!;
      final c = na.clipId.compareTo(nb.clipId);
      if (c != 0) return c;
      final s = na.stage.index.compareTo(nb.stage.index);
      if (s != 0) return s;
      final o = na.order.compareTo(nb.order);
      if (o != 0) return o;
      return a.compareTo(b);
    }

    final ready = inDegree.entries
        .where((e) => e.value == 0)
        .map((e) => e.key)
        .toList()
      ..sort(compareNodeIds);

    final topo = <String>[];
    while (ready.isNotEmpty) {
      final current = ready.removeAt(0);
      topo.add(current);
      for (final next in downstream[current]!) {
        final nextDeg = inDegree[next]! - 1;
        inDegree[next] = nextDeg;
        if (nextDeg == 0) {
          ready.add(next);
          ready.sort(compareNodeIds);
        }
      }
    }

    if (topo.length != pending.length) {
      final cycleNodes = inDegree.entries
          .where((e) => e.value > 0)
          .map((e) => e.key)
          .toList()
        ..sort();
      throw EffectDependencyCycleException(cycleNodeIds: cycleNodes);
    }

    // Compute upstream fingerprint chain in topological order.
    final nodes = <String, EffectDependencyNode>{};
    final topoIndex = <String, int>{};
    for (var i = 0; i < topo.length; i++) {
      final id = topo[i];
      topoIndex[id] = i;
      final p = pending[id]!;
      final paramsFp = _sha256Canonical({
        'stage': p.stage.name,
        'enabled': p.enabled,
        'effectType': p.effectType,
        'params': p.paramsMap,
      });
      final upstreamFps = <String>[
        for (final upId in p.upstream) nodes[upId]!.inputFingerprint,
      ];
      final kindForFp =
          p.stage.backgroundTaskKind ?? BackgroundTaskKind.smartPreRender;
      final inputFp = UpstreamFingerprintChain.computeOutputFingerprint(
        kind: kindForFp,
        sourceContentHash: p.sourceContentHash,
        upstreamOutputFingerprints: upstreamFps,
        parameters: {
          'nodeId': p.nodeId,
          'stage': p.stage.name,
          'enabled': p.enabled,
          'effectType': p.effectType,
          'order': p.order,
          'paramsFingerprint': paramsFp,
        },
        startUs: p.sourceStartUs,
        endUs: p.sourceEndUs,
      );
      nodes[id] = EffectDependencyNode(
        nodeId: p.nodeId,
        clipId: p.clipId,
        stage: p.stage,
        order: p.order,
        labelZh: p.labelZh,
        paramsFingerprint: paramsFp,
        inputFingerprint: inputFp,
        enabled: p.enabled,
        branch: p.branch,
        dependsOn: List.unmodifiable(p.upstream),
        effectType: p.effectType,
        effectId: p.effectId,
      );
    }

    return EffectDependencyGraph._(
      Map.unmodifiable(topoIndex),
      Map.unmodifiable({
        for (final e in downstream.entries) e.key: List<String>.unmodifiable(e.value),
      }),
      nodesById: Map.unmodifiable(nodes),
      edges: List.unmodifiable(edgeList),
      topologicalOrder: List.unmodifiable(topo),
    );
  }
}

/// Diff two [EffectDependencyGraph] snapshots to determine directly changed nodes,
/// invalidated downstream nodes (in topological order), and unaffected nodes.
EffectDependencyDiff diffEffectDependencyGraphs(
  EffectDependencyGraph before,
  EffectDependencyGraph after,
) {
  final directlyChanged = <String>{};
  final removedNodeIds = <String>{};

  for (final entry in before.nodesById.entries) {
    if (!after.nodesById.containsKey(entry.key)) {
      directlyChanged.add(entry.key);
      removedNodeIds.add(entry.key);
    }
  }

  for (final entry in after.nodesById.entries) {
    final id = entry.key;
    final afterNode = entry.value;
    final beforeNode = before.nodesById[id];
    if (beforeNode == null) {
      directlyChanged.add(id);
      continue;
    }
    if (beforeNode.paramsFingerprint != afterNode.paramsFingerprint ||
        beforeNode.enabled != afterNode.enabled ||
        beforeNode.order != afterNode.order) {
      directlyChanged.add(id);
    }
  }

  final invalidated = <String>[];
  final triggerByDownstream = <String, String>{};
  final unaffected = <String>{};

  for (final id in after.topologicalOrder) {
    final afterNode = after.nodesById[id]!;
    final beforeNode = before.nodesById[id];
    if (beforeNode == null) {
      continue;
    }
    final fpChanged = beforeNode.inputFingerprint != afterNode.inputFingerprint;
    if (!fpChanged) {
      unaffected.add(id);
      continue;
    }
    // Check if an upstream node triggered this change.
    String? trigger;
    for (final upId in afterNode.dependsOn) {
      if (directlyChanged.contains(upId)) {
        trigger = upId;
        break;
      }
      final propagated = triggerByDownstream[upId];
      if (propagated != null) {
        trigger = propagated;
        break;
      }
    }
    if (trigger == null && removedNodeIds.isNotEmpty) {
      // A removed node in the same clip/branch caused this node's upstream chain to change.
      for (final removedId in removedNodeIds) {
        final removedNode = before.nodesById[removedId]!;
        if (removedNode.clipId == afterNode.clipId &&
            (removedNode.branch == afterNode.branch ||
                afterNode.branch == EffectDependencyBranch.sink)) {
          trigger = removedId;
          break;
        }
      }
    }
    if (trigger != null) {
      invalidated.add(id);
      triggerByDownstream[id] = trigger;
    } else if (!directlyChanged.contains(id)) {
      invalidated.add(id);
    }
  }

  return EffectDependencyDiff(
    directlyChangedNodeIds: Set.unmodifiable(directlyChanged),
    invalidatedDownstreamNodeIds: List.unmodifiable(invalidated),
    unaffectedNodeIds: Set.unmodifiable(unaffected),
    triggerByDownstreamNodeId: Map.unmodifiable(triggerByDownstream),
  );
}
