/// XD10 Batch 40: Pure-Dart, Web-safe declarative multi-peer same-session chaos
/// scenario runner and reproducible audit reporter.
///
/// Orchestrates 2-N peers across [ComputeSessionCoordinator],
/// [ComputeSessionFleetLiveTransportBridge] (Batch 37),
/// [ComputeSessionFleetAuditTrail] (Batch 38), and
/// [ComputeSessionFleetWireMesh] (Batch 39) with deterministic microtask
/// pumping, zero wall-clock or timer dependencies, automatic `try/finally`
/// reverse-order resource teardown, canonical SHA-256 [reportDigest], and
/// permanent honesty locks.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'compute_schedule_view_model.dart';
import 'compute_session_coordinator.dart';
import 'compute_session_fleet_audit_trail.dart';
import 'compute_session_fleet_live_transport_bridge.dart';
import 'compute_session_fleet_wire_mesh.dart';

/// Declarative step kinds supported by [ComputeSessionFleetChaosScenarioRunner].
enum ComputeSessionFleetChaosStepKind {
  publishDiagnostics,
  runControlCycle,
  isolatePeer,
  restorePeer,
  partitionRoute,
  healRoute,
  setRouteHoldQueue,
  flushHeldRoute,
  dropHeldRoute,
  detachPeer,
}

String _requireNonEmpty(String? value, String fieldName) {
  if (value == null || value.trim().isEmpty) {
    throw ArgumentError.value(value, fieldName, 'must be a non-empty string');
  }
  return value;
}

int _requireNonNegativeInt(int? value, String fieldName) {
  if (value == null || value < 0) {
    throw ArgumentError.value(value, fieldName, 'must be a non-negative integer');
  }
  return value;
}

Object? _canonicalize(Object? value) {
  if (value is Map) {
    final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
    final result = <String, Object?>{};
    for (final key in sortedKeys) {
      result[key] = _canonicalize(value[key]);
    }
    return result;
  }
  if (value is List) {
    return value.map<Object?>(_canonicalize).toList(growable: false);
  }
  return value;
}

String _canonicalSha256(Map<String, Object?> payload) {
  final canonicalJson = jsonEncode(_canonicalize(payload));
  return sha256.convert(utf8.encode(canonicalJson)).toString();
}

/// Immutable declarative chaos step with strict fail-closed validation and
/// JSON round-trip support.
final class ComputeSessionFleetChaosStep {
  ComputeSessionFleetChaosStep({
    required this.kind,
    this.peerId,
    this.fromPeerId,
    this.toPeerId,
    this.atMs,
    this.hold,
    this.reverseOrder = false,
  }) {
    _validate();
  }

  factory ComputeSessionFleetChaosStep.publishDiagnostics({
    required String peerId,
    required int atMs,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.publishDiagnostics,
        peerId: peerId,
        atMs: atMs,
      );

  factory ComputeSessionFleetChaosStep.runControlCycle({
    required String peerId,
    required int atMs,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.runControlCycle,
        peerId: peerId,
        atMs: atMs,
      );

  factory ComputeSessionFleetChaosStep.isolatePeer({
    required String peerId,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.isolatePeer,
        peerId: peerId,
      );

  factory ComputeSessionFleetChaosStep.restorePeer({
    required String peerId,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.restorePeer,
        peerId: peerId,
      );

  factory ComputeSessionFleetChaosStep.partitionRoute({
    required String fromPeerId,
    required String toPeerId,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.partitionRoute,
        fromPeerId: fromPeerId,
        toPeerId: toPeerId,
      );

  factory ComputeSessionFleetChaosStep.healRoute({
    required String fromPeerId,
    required String toPeerId,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.healRoute,
        fromPeerId: fromPeerId,
        toPeerId: toPeerId,
      );

  factory ComputeSessionFleetChaosStep.setRouteHoldQueue({
    required String fromPeerId,
    required String toPeerId,
    required bool hold,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.setRouteHoldQueue,
        fromPeerId: fromPeerId,
        toPeerId: toPeerId,
        hold: hold,
      );

  factory ComputeSessionFleetChaosStep.flushHeldRoute({
    required String fromPeerId,
    required String toPeerId,
    bool reverseOrder = false,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.flushHeldRoute,
        fromPeerId: fromPeerId,
        toPeerId: toPeerId,
        reverseOrder: reverseOrder,
      );

  factory ComputeSessionFleetChaosStep.dropHeldRoute({
    required String fromPeerId,
    required String toPeerId,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.dropHeldRoute,
        fromPeerId: fromPeerId,
        toPeerId: toPeerId,
      );

  factory ComputeSessionFleetChaosStep.detachPeer({
    required String peerId,
  }) =>
      ComputeSessionFleetChaosStep(
        kind: ComputeSessionFleetChaosStepKind.detachPeer,
        peerId: peerId,
      );

  factory ComputeSessionFleetChaosStep.fromJson(Map<String, Object?> json) {
    final rawKind = json['kind'];
    if (rawKind is! String) {
      throw ArgumentError.value(rawKind, 'kind', 'must be a string');
    }
    ComputeSessionFleetChaosStepKind? parsedKind;
    for (final candidate in ComputeSessionFleetChaosStepKind.values) {
      if (candidate.name == rawKind) {
        parsedKind = candidate;
        break;
      }
    }
    if (parsedKind == null) {
      throw ArgumentError.value(rawKind, 'kind', 'unknown chaos step kind');
    }

    final rawPeerId = json['peerId'];
    final rawFrom = json['fromPeerId'];
    final rawTo = json['toPeerId'];
    final rawAtMs = json['atMs'];
    final rawHold = json['hold'];
    final rawReverse = json['reverseOrder'];

    if (rawPeerId != null && rawPeerId is! String) {
      throw ArgumentError.value(rawPeerId, 'peerId', 'must be a string');
    }
    if (rawFrom != null && rawFrom is! String) {
      throw ArgumentError.value(rawFrom, 'fromPeerId', 'must be a string');
    }
    if (rawTo != null && rawTo is! String) {
      throw ArgumentError.value(rawTo, 'toPeerId', 'must be a string');
    }
    if (rawAtMs != null && rawAtMs is! int) {
      throw ArgumentError.value(rawAtMs, 'atMs', 'must be an int');
    }
    if (rawHold != null && rawHold is! bool) {
      throw ArgumentError.value(rawHold, 'hold', 'must be a bool');
    }
    if (rawReverse != null && rawReverse is! bool) {
      throw ArgumentError.value(rawReverse, 'reverseOrder', 'must be a bool');
    }

    return ComputeSessionFleetChaosStep(
      kind: parsedKind,
      peerId: rawPeerId as String?,
      fromPeerId: rawFrom as String?,
      toPeerId: rawTo as String?,
      atMs: rawAtMs as int?,
      hold: rawHold as bool?,
      reverseOrder: (rawReverse as bool?) ?? false,
    );
  }

  final ComputeSessionFleetChaosStepKind kind;
  final String? peerId;
  final String? fromPeerId;
  final String? toPeerId;
  final int? atMs;
  final bool? hold;
  final bool reverseOrder;

  void _validate() {
    switch (kind) {
      case ComputeSessionFleetChaosStepKind.publishDiagnostics:
      case ComputeSessionFleetChaosStepKind.runControlCycle:
        _requireNonEmpty(peerId, 'peerId');
        _requireNonNegativeInt(atMs, 'atMs');
      case ComputeSessionFleetChaosStepKind.isolatePeer:
      case ComputeSessionFleetChaosStepKind.restorePeer:
      case ComputeSessionFleetChaosStepKind.detachPeer:
        _requireNonEmpty(peerId, 'peerId');
      case ComputeSessionFleetChaosStepKind.partitionRoute:
      case ComputeSessionFleetChaosStepKind.healRoute:
      case ComputeSessionFleetChaosStepKind.flushHeldRoute:
      case ComputeSessionFleetChaosStepKind.dropHeldRoute:
        final from = _requireNonEmpty(fromPeerId, 'fromPeerId');
        final to = _requireNonEmpty(toPeerId, 'toPeerId');
        if (from == to) {
          throw ArgumentError('fromPeerId and toPeerId must differ: $from');
        }
      case ComputeSessionFleetChaosStepKind.setRouteHoldQueue:
        final from = _requireNonEmpty(fromPeerId, 'fromPeerId');
        final to = _requireNonEmpty(toPeerId, 'toPeerId');
        if (from == to) {
          throw ArgumentError('fromPeerId and toPeerId must differ: $from');
        }
        if (hold == null) {
          throw ArgumentError.value(hold, 'hold', 'must be non-null bool');
        }
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'kind': kind.name,
        if (peerId != null) 'peerId': peerId,
        if (fromPeerId != null) 'fromPeerId': fromPeerId,
        if (toPeerId != null) 'toPeerId': toPeerId,
        if (atMs != null) 'atMs': atMs,
        if (hold != null) 'hold': hold,
        if (kind == ComputeSessionFleetChaosStepKind.flushHeldRoute)
          'reverseOrder': reverseOrder,
      };
}

/// Immutable declarative chaos scenario with fail-closed validation at
/// construction time (including peer membership for every step).
final class ComputeSessionFleetChaosScenario {
  static const int schemaVersion = 1;

  ComputeSessionFleetChaosScenario({
    required String scenarioId,
    required String sessionId,
    required List<String> peerIds,
    required List<ComputeSessionFleetChaosStep> steps,
    this.maxHeldPerRoute = ComputeSessionFleetWireMesh.defaultMaxHeldPerRoute,
    this.maxAuditEntriesPerPeer = ComputeSessionFleetAuditTrail.defaultMaxEntries,
  })  : scenarioId = _requireNonEmpty(scenarioId, 'scenarioId'),
        sessionId = _requireNonEmpty(sessionId, 'sessionId'),
        peerIds = _validateAndSortPeers(peerIds),
        steps = List<ComputeSessionFleetChaosStep>.unmodifiable(steps) {
    if (maxHeldPerRoute < 1) {
      throw ArgumentError.value(
        maxHeldPerRoute,
        'maxHeldPerRoute',
        'must be >= 1',
      );
    }
    if (maxAuditEntriesPerPeer < 1) {
      throw ArgumentError.value(
        maxAuditEntriesPerPeer,
        'maxAuditEntriesPerPeer',
        'must be >= 1',
      );
    }
    final peerSet = this.peerIds.toSet();
    for (var i = 0; i < this.steps.length; i++) {
      final step = this.steps[i];
      if (step.peerId != null && !peerSet.contains(step.peerId)) {
        throw ArgumentError(
          'step[$i] references unknown peerId "${step.peerId}"',
        );
      }
      if (step.fromPeerId != null && !peerSet.contains(step.fromPeerId)) {
        throw ArgumentError(
          'step[$i] references unknown fromPeerId "${step.fromPeerId}"',
        );
      }
      if (step.toPeerId != null && !peerSet.contains(step.toPeerId)) {
        throw ArgumentError(
          'step[$i] references unknown toPeerId "${step.toPeerId}"',
        );
      }
    }
  }

  factory ComputeSessionFleetChaosScenario.fromJson(Map<String, Object?> json) {
    final rawVersion = json['schemaVersion'];
    if (rawVersion != schemaVersion) {
      throw ArgumentError.value(
        rawVersion,
        'schemaVersion',
        'expected $schemaVersion',
      );
    }
    final rawScenarioId = json['scenarioId'];
    final rawSessionId = json['sessionId'];
    final rawPeers = json['peerIds'];
    final rawSteps = json['steps'];
    final rawMaxHeld = json['maxHeldPerRoute'];
    final rawMaxAudit = json['maxAuditEntriesPerPeer'];

    if (rawScenarioId is! String) {
      throw ArgumentError.value(rawScenarioId, 'scenarioId', 'must be a string');
    }
    if (rawSessionId is! String) {
      throw ArgumentError.value(rawSessionId, 'sessionId', 'must be a string');
    }
    if (rawPeers is! List) {
      throw ArgumentError.value(rawPeers, 'peerIds', 'must be a list');
    }
    final parsedPeers = <String>[];
    for (final item in rawPeers) {
      if (item is! String) {
        throw ArgumentError.value(item, 'peerIds', 'elements must be strings');
      }
      parsedPeers.add(item);
    }
    if (rawSteps is! List) {
      throw ArgumentError.value(rawSteps, 'steps', 'must be a list');
    }
    final parsedSteps = <ComputeSessionFleetChaosStep>[];
    for (final item in rawSteps) {
      if (item is! Map) {
        throw ArgumentError.value(item, 'steps', 'elements must be objects');
      }
      final stepMap = <String, Object?>{};
      item.forEach((key, value) {
        stepMap[key.toString()] = value;
      });
      parsedSteps.add(ComputeSessionFleetChaosStep.fromJson(stepMap));
    }
    if (rawMaxHeld != null && rawMaxHeld is! int) {
      throw ArgumentError.value(rawMaxHeld, 'maxHeldPerRoute', 'must be an int');
    }
    if (rawMaxAudit != null && rawMaxAudit is! int) {
      throw ArgumentError.value(
        rawMaxAudit,
        'maxAuditEntriesPerPeer',
        'must be an int',
      );
    }

    return ComputeSessionFleetChaosScenario(
      scenarioId: rawScenarioId,
      sessionId: rawSessionId,
      peerIds: parsedPeers,
      steps: parsedSteps,
      maxHeldPerRoute:
          (rawMaxHeld as int?) ?? ComputeSessionFleetWireMesh.defaultMaxHeldPerRoute,
      maxAuditEntriesPerPeer:
          (rawMaxAudit as int?) ?? ComputeSessionFleetAuditTrail.defaultMaxEntries,
    );
  }

  static List<String> _validateAndSortPeers(List<String> raw) {
    if (raw.length < 2) {
      throw ArgumentError.value(
        raw.length,
        'peerIds',
        'must contain at least 2 distinct peerIds',
      );
    }
    final seen = <String>{};
    for (final id in raw) {
      _requireNonEmpty(id, 'peerIds');
      if (!seen.add(id)) {
        throw ArgumentError.value(id, 'peerIds', 'duplicate peerId');
      }
    }
    final sorted = seen.toList()..sort();
    return List<String>.unmodifiable(sorted);
  }

  final String scenarioId;
  final String sessionId;
  final List<String> peerIds;
  final List<ComputeSessionFleetChaosStep> steps;
  final int maxHeldPerRoute;
  final int maxAuditEntriesPerPeer;

  Map<String, Object?> toJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'scenarioId': scenarioId,
        'sessionId': sessionId,
        'peerIds': List<String>.of(peerIds),
        'maxHeldPerRoute': maxHeldPerRoute,
        'maxAuditEntriesPerPeer': maxAuditEntriesPerPeer,
        'steps': steps.map((s) => s.toJson()).toList(growable: false),
      };
}

/// Immutable per-step execution result.
final class ComputeSessionFleetChaosStepResult {
  const ComputeSessionFleetChaosStepResult({
    required this.stepIndex,
    required this.kind,
    required this.succeeded,
    required this.affectedCount,
    required this.note,
  });

  final int stepIndex;
  final ComputeSessionFleetChaosStepKind kind;
  final bool succeeded;
  final int affectedCount;
  final String note;

  Map<String, Object?> toJson() => <String, Object?>{
        'stepIndex': stepIndex,
        'kind': kind.name,
        'succeeded': succeeded,
        'affectedCount': affectedCount,
        'note': note,
      };
}

/// Immutable end-of-run summary for a single peer.
final class ComputeSessionFleetChaosPeerSummary {
  ComputeSessionFleetChaosPeerSummary({
    required this.peerId,
    required this.acceptedInboundFrameCount,
    required this.rejectedInboundFrameCount,
    required this.auditTotalRecordedCount,
    required this.auditEvictedCount,
    required this.auditTrailDigest,
    required Map<String, Object?> auditJson,
  }) : auditJson = Map<String, Object?>.unmodifiable(auditJson);

  final String peerId;
  final int acceptedInboundFrameCount;
  final int rejectedInboundFrameCount;
  final int auditTotalRecordedCount;
  final int auditEvictedCount;
  final String auditTrailDigest;
  final Map<String, Object?> auditJson;

  Map<String, Object?> toJson() => <String, Object?>{
        'peerId': peerId,
        'acceptedInboundFrameCount': acceptedInboundFrameCount,
        'rejectedInboundFrameCount': rejectedInboundFrameCount,
        'auditTotalRecordedCount': auditTotalRecordedCount,
        'auditEvictedCount': auditEvictedCount,
        'auditTrailDigest': auditTrailDigest,
        'auditJson': auditJson,
      };
}

/// Immutable reproducible chaos scenario audit report with canonical SHA-256
/// [reportDigest] and permanent honesty locks.
final class ComputeSessionFleetChaosReport {
  static const int schemaVersion = 1;

  ComputeSessionFleetChaosReport._({
    required this.scenarioId,
    required this.sessionId,
    required List<String> peerIds,
    required List<ComputeSessionFleetChaosStepResult> stepResults,
    required List<ComputeSessionFleetChaosPeerSummary> peerSummaries,
    required Map<String, Object?> meshSnapshot,
    required this.meshClosedAfterRun,
    required this.reportDigest,
  })  : peerIds = List<String>.unmodifiable(peerIds),
        stepResults = List<ComputeSessionFleetChaosStepResult>.unmodifiable(
          stepResults,
        ),
        peerSummaries = List<ComputeSessionFleetChaosPeerSummary>.unmodifiable(
          peerSummaries,
        ),
        meshSnapshot = Map<String, Object?>.unmodifiable(meshSnapshot);

  final String scenarioId;
  final String sessionId;
  final List<String> peerIds;
  final List<ComputeSessionFleetChaosStepResult> stepResults;
  final List<ComputeSessionFleetChaosPeerSummary> peerSummaries;
  final Map<String, Object?> meshSnapshot;
  final bool meshClosedAfterRun;
  final String reportDigest;

  /// Permanent honesty locks: direct RTC is blocked by managed network policy,
  /// six-platform real-device verification is not claimed from Linux tests,
  /// and preview/export parity remains overall false.
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  Map<String, Object?> toJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'scenarioId': scenarioId,
        'sessionId': sessionId,
        'peerIds': List<String>.of(peerIds),
        'stepResults': stepResults.map((r) => r.toJson()).toList(growable: false),
        'peerSummaries':
            peerSummaries.map((p) => p.toJson()).toList(growable: false),
        'meshSnapshot': meshSnapshot,
        'meshClosedAfterRun': meshClosedAfterRun,
        'directRtcAvailable': directRtcAvailable,
        'sixPlatformVerified': sixPlatformVerified,
        'previewExportConsistent': previewExportConsistent,
        'reportDigest': reportDigest,
      };
}

/// Stateless pure-Dart chaos scenario orchestrator.
abstract final class ComputeSessionFleetChaosScenarioRunner {
  static Future<void> _pumpMicrotasks() async {
    for (var i = 0; i < 8; i++) {
      await Future<void>.microtask(() {});
    }
  }

  /// Executes [scenario] deterministically with zero timers or wall-clock
  /// reads, collects pre-close mesh and per-peer audit snapshots, tears down
  /// all internal resources in strict reverse order inside `finally`, and
  /// returns an immutable [ComputeSessionFleetChaosReport].
  static Future<ComputeSessionFleetChaosReport> run(
    ComputeSessionFleetChaosScenario scenario,
  ) async {
    final mesh = ComputeSessionFleetWireMesh(
      sessionId: scenario.sessionId,
      maxHeldPerRoute: scenario.maxHeldPerRoute,
    );
    final bridges = <String, ComputeSessionFleetLiveTransportBridge>{};
    final trails = <String, ComputeSessionFleetAuditTrail>{};

    late final List<ComputeSessionFleetChaosStepResult> stepResults;
    late final List<ComputeSessionFleetChaosPeerSummary> peerSummaries;
    late final Map<String, Object?> meshSnapshot;

    try {
      for (final peerId in scenario.peerIds) {
        final coordinator = ComputeSessionCoordinator(
          sessionId: scenario.sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final bridge = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordinator,
          localPeerId: peerId,
        );
        final trail = ComputeSessionFleetAuditTrail(
          sessionId: scenario.sessionId,
          maxEntries: scenario.maxAuditEntriesPerPeer,
        );
        trail.attachBridge(bridge);
        mesh.attachPeer(bridge);
        bridges[peerId] = bridge;
        trails[peerId] = trail;
      }

      stepResults = <ComputeSessionFleetChaosStepResult>[];
      for (var i = 0; i < scenario.steps.length; i++) {
        final step = scenario.steps[i];
        switch (step.kind) {
          case ComputeSessionFleetChaosStepKind.publishDiagnostics:
            final bridge = bridges[step.peerId!]!;
            final env = bridge.publishLocalDiagnostics(emittedAtMs: step.atMs!);
            await _pumpMicrotasks();
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: env != null,
                affectedCount: env != null ? 1 : 0,
                note: env != null ? 'published' : 'not_published',
              ),
            );
          case ComputeSessionFleetChaosStepKind.runControlCycle:
            final bridge = bridges[step.peerId!]!;
            final snap = bridge.runCycle(evaluatedAtMs: step.atMs!);
            await _pumpMicrotasks();
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: snap != null,
                affectedCount: snap != null ? 1 : 0,
                note: snap != null ? 'cycle_completed' : 'cycle_skipped',
              ),
            );
          case ComputeSessionFleetChaosStepKind.isolatePeer:
            mesh.isolatePeer(step.peerId!);
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: true,
                affectedCount: 1,
                note: 'peer_isolated',
              ),
            );
          case ComputeSessionFleetChaosStepKind.restorePeer:
            mesh.restorePeer(step.peerId!);
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: true,
                affectedCount: 1,
                note: 'peer_restored',
              ),
            );
          case ComputeSessionFleetChaosStepKind.partitionRoute:
            mesh.partitionRoute(step.fromPeerId!, step.toPeerId!);
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: true,
                affectedCount: 1,
                note: 'route_partitioned',
              ),
            );
          case ComputeSessionFleetChaosStepKind.healRoute:
            mesh.healRoute(step.fromPeerId!, step.toPeerId!);
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: true,
                affectedCount: 1,
                note: 'route_healed',
              ),
            );
          case ComputeSessionFleetChaosStepKind.setRouteHoldQueue:
            mesh.setRouteHoldQueue(
              step.fromPeerId!,
              step.toPeerId!,
              step.hold!,
            );
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: true,
                affectedCount: 1,
                note: step.hold! ? 'hold_enabled' : 'hold_disabled',
              ),
            );
          case ComputeSessionFleetChaosStepKind.flushHeldRoute:
            final delivered = mesh.flushHeldRoute(
              step.fromPeerId!,
              step.toPeerId!,
              reverseOrder: step.reverseOrder,
            );
            await _pumpMicrotasks();
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: true,
                affectedCount: delivered,
                note: step.reverseOrder ? 'flushed_reversed' : 'flushed_fifo',
              ),
            );
          case ComputeSessionFleetChaosStepKind.dropHeldRoute:
            final dropped = mesh.dropHeldRoute(
              step.fromPeerId!,
              step.toPeerId!,
            );
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: true,
                affectedCount: dropped,
                note: 'held_dropped',
              ),
            );
          case ComputeSessionFleetChaosStepKind.detachPeer:
            final detached = await mesh.detachPeer(step.peerId!);
            await _pumpMicrotasks();
            stepResults.add(
              ComputeSessionFleetChaosStepResult(
                stepIndex: i,
                kind: step.kind,
                succeeded: detached,
                affectedCount: detached ? 1 : 0,
                note: detached ? 'peer_detached' : 'peer_not_attached',
              ),
            );
        }
      }

      // Capture final pre-close mesh and per-peer summaries before teardown.
      meshSnapshot = mesh.toSnapshotJson();
      peerSummaries = scenario.peerIds.map((peerId) {
        final bridge = bridges[peerId]!;
        final trail = trails[peerId]!;
        return ComputeSessionFleetChaosPeerSummary(
          peerId: peerId,
          acceptedInboundFrameCount: bridge.acceptedInboundFrameCount,
          rejectedInboundFrameCount: bridge.rejectedInboundFrameCount,
          auditTotalRecordedCount: trail.totalRecordedCount,
          auditEvictedCount: trail.evictedCount,
          auditTrailDigest: trail.trailDigest,
          auditJson: trail.toAuditJson(),
        );
      }).toList(growable: false);
    } finally {
      for (final peerId in scenario.peerIds.reversed) {
        final trail = trails[peerId];
        if (trail != null) {
          await trail.close();
        }
      }
      await mesh.close();
      for (final peerId in scenario.peerIds.reversed) {
        final bridge = bridges[peerId];
        if (bridge != null) {
          await bridge.close();
        }
      }
    }

    final digestPayload = <String, Object?>{
      'schemaVersion': ComputeSessionFleetChaosReport.schemaVersion,
      'scenarioId': scenario.scenarioId,
      'sessionId': scenario.sessionId,
      'peerIds': List<String>.of(scenario.peerIds),
      'stepResults': stepResults.map((r) => r.toJson()).toList(growable: false),
      'peerSummaries':
          peerSummaries.map((p) => p.toJson()).toList(growable: false),
      'meshSnapshot': meshSnapshot,
      'meshClosedAfterRun': true,
      'directRtcAvailable': false,
      'sixPlatformVerified': false,
      'previewExportConsistent': false,
    };
    final digest = _canonicalSha256(digestPayload);

    return ComputeSessionFleetChaosReport._(
      scenarioId: scenario.scenarioId,
      sessionId: scenario.sessionId,
      peerIds: scenario.peerIds,
      stepResults: stepResults,
      peerSummaries: peerSummaries,
      meshSnapshot: meshSnapshot,
      meshClosedAfterRun: true,
      reportDigest: digest,
    );
  }
}
