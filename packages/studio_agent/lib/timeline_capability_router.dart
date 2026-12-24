/// Pure-Dart Web-safe Agent Timeline Capability Router (Slice A1).
///
/// Import this library directly in Web / cross-platform callers instead of
/// `package:studio_agent/studio_agent.dart` to avoid `dart:io` runtimes.
library;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'agent_codes.dart';
import 'timeline_capability_catalog.dart';
import 'timeline_edit_port.dart';
import 'timeline_route_types.dart';

export 'agent_codes.dart';
export 'timeline_capability_catalog.dart';
export 'timeline_edit_port.dart';
export 'timeline_route_types.dart';

final class TimelineCapabilityRouter {
  TimelineCapabilityRouter({
    required this.catalog,
    required this.port,
    this.viewStateProvider,
  });

  final TimelineCapabilityCatalog catalog;
  final TimelineEditPort port;
  final TimelineViewStateProvider? viewStateProvider;

  static final _stepRefPattern = RegExp(
    r'^\$([A-Za-z0-9][A-Za-z0-9._:@-]{0,127})\.([A-Za-z0-9_][A-Za-z0-9._-]{0,127})$',
  );

  /// Computes a deterministic approval token bound to plan content, catalog
  /// hash, and expectedRevision. Any change to the plan or catalog invalidates
  /// prior tokens.
  String approvalTokenFor(TimelineEditPlan plan) => contentHash({
    'catalogHash': catalog.hash,
    'plan': plan.canonicalPayloadForApproval(),
  });

  Future<TimelinePlanResult> execute(TimelineEditPlan plan) async {
    final baseRevision = port.revision;

    // Optimistic concurrency guard (BigInt revision).
    if (plan.expectedRevision != baseRevision) {
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRevision,
        predictedRevision: baseRevision,
        steps: const [],
        error: TimelineRouteError(
          code: revisionConflict,
          path: 'expectedRevision',
          message:
              'Expected revision ${plan.expectedRevision} does not match current revision $baseRevision.',
          hint: 'Call timeline.query.inspect and replan against revision $baseRevision.',
          recoverable: true,
          currentRevision: baseRevision.toString(),
        ),
      );
    }

    var workingDoc = port.current;
    final versions = _collectVersions(workingDoc);
    final stepOutputs = <String, Map<String, Object?>>{};
    final stepResults = <TimelineStepResult>[];
    final compiledOps = <EditOperation>[];
    var needsApproval = false;

    String nextVersion(String key) {
      final next = (versions[key] ?? BigInt.zero) + BigInt.one;
      versions[key] = next;
      return next.toString();
    }

    for (final step in plan.steps) {
      // 1. Capability existence
      final desc = catalog.lookup(step.capabilityId);
      if (desc == null) {
        final candidates = catalog.suggestSimilar(step.capabilityId);
        return _fail(
          baseRevision: baseRevision,
          steps: stepResults,
          error: TimelineRouteError(
            code: capabilityUnknown,
            stepId: step.stepId,
            path: 'steps/${step.stepId}/capabilityId',
            message: 'Unknown capability ${step.capabilityId}.',
            hint: candidates.isEmpty
                ? 'Call timeline.query.capabilities to list available capabilities.'
                : 'Similar capabilities: ${candidates.join(', ')}',
            recoverable: true,
          ),
        );
      }

      // 2. Support status (pendingU3 / exempt)
      if (desc.supportStatus == TimelineSupportStatus.pendingU3) {
        return _fail(
          baseRevision: baseRevision,
          steps: stepResults,
          error: TimelineRouteError(
            code: capabilityPending,
            stepId: step.stepId,
            path: 'steps/${step.stepId}/capabilityId',
            message:
                'Capability ${step.capabilityId} is registered as pendingU3.',
            hint: 'Awaiting Undo R1 U3 document EditOperation support.',
            recoverable: false,
          ),
        );
      }
      if (desc.supportStatus == TimelineSupportStatus.exempt) {
        return _fail(
          baseRevision: baseRevision,
          steps: stepResults,
          error: TimelineRouteError(
            code: desc.exemptCode ?? capabilityExempt,
            stepId: step.stepId,
            path: 'steps/${step.stepId}/capabilityId',
            message:
                desc.exemptReason ??
                'Capability ${step.capabilityId} is explicitly exempt.',
            recoverable: false,
          ),
        );
      }

      if (desc.requiresApproval) {
        needsApproval = true;
      }

      // 3. Resolve $stepId.field references recursively in step.args
      final resolved = _resolveStepRefs(
        step.args,
        stepOutputs,
        stepId: step.stepId,
        path: 'steps/${step.stepId}/args',
      );
      if (resolved.error != null) {
        return _fail(
          baseRevision: baseRevision,
          steps: stepResults,
          error: resolved.error!,
        );
      }
      final resolvedArgs = resolved.value as Map<String, Object?>;

      // 4. Parameter schema validation
      final schemaErr = desc.paramsSchema.validate(
        resolvedArgs,
        path: 'steps/${step.stepId}/args',
        stepId: step.stepId,
      );
      if (schemaErr != null) {
        return _fail(
          baseRevision: baseRevision,
          steps: stepResults,
          error: schemaErr,
        );
      }

      // 5. Reference existence checks on working document
      final refErr = _checkEntityReferences(
        workingDoc,
        resolvedArgs,
        stepId: step.stepId,
      );
      if (refErr != null) {
        return _fail(
          baseRevision: baseRevision,
          steps: stepResults,
          error: refErr,
        );
      }

      // 6. Execute read-only query or compile + dry-apply edit operation
      if (desc.sideEffect == TimelineSideEffect.readOnly) {
        final handler = desc.readHandler;
        if (handler == null) {
          return _fail(
            baseRevision: baseRevision,
            steps: stepResults,
            error: TimelineRouteError(
              code: capabilityPending,
              stepId: step.stepId,
              path: 'steps/${step.stepId}',
              message: 'Read-only capability ${step.capabilityId} has no handler.',
              recoverable: false,
            ),
          );
        }
        try {
          final data = handler(
            TimelineQueryContext(
              document: workingDoc,
              args: resolvedArgs,
              catalog: catalog,
              viewState: viewStateProvider?.call(),
            ),
          );
          stepOutputs[step.stepId] = data;
          stepResults.add(
            TimelineStepResult(
              stepId: step.stepId,
              capabilityId: step.capabilityId,
              ok: true,
              data: data,
              outputs: data,
            ),
          );
        } on StudioException catch (e) {
          return _fail(
            baseRevision: baseRevision,
            steps: stepResults,
            error: _mapStudioException(
              e,
              workingDoc,
              stepId: step.stepId,
              defaultPath: 'steps/${step.stepId}/args',
            ),
          );
        }
      } else {
        final compiler = desc.compiler;
        if (compiler == null) {
          return _fail(
            baseRevision: baseRevision,
            steps: stepResults,
            error: TimelineRouteError(
              code: capabilityPending,
              stepId: step.stepId,
              path: 'steps/${step.stepId}',
              message: 'Edit capability ${step.capabilityId} has no compiler.',
              recoverable: false,
            ),
          );
        }
        var idCounter = 0;
        String allocateId() =>
            'agent-${plan.planId}-${step.stepId}-${++idCounter}';

        try {
          final compiled = compiler(
            TimelineStepCompileContext(
              document: workingDoc,
              args: resolvedArgs,
              planId: plan.planId,
              stepId: step.stepId,
              allocateId: allocateId,
            ),
          );
          final beforeStep = workingDoc;
          final afterStep = applyEdit(
            beforeStep,
            compiled.operation,
            nextVersion: nextVersion,
            newId: allocateId,
          );
          final stepDiff = computeTimelineDiff(beforeStep, afterStep);
          workingDoc = afterStep;
          compiledOps.add(compiled.operation);
          stepOutputs[step.stepId] = compiled.outputs;
          stepResults.add(
            TimelineStepResult(
              stepId: step.stepId,
              capabilityId: step.capabilityId,
              ok: true,
              outputs: compiled.outputs,
              diff: stepDiff,
            ),
          );
        } on StudioException catch (e) {
          return _fail(
            baseRevision: baseRevision,
            steps: stepResults,
            error: _mapStudioException(
              e,
              workingDoc,
              stepId: step.stepId,
              defaultPath: 'steps/${step.stepId}/args',
            ),
          );
        }
      }
    }

    final overallDiff = computeTimelineDiff(port.current, workingDoc);
    final noChange = overallDiff.noDocumentChange;
    final predictedRev = (compiledOps.isEmpty || noChange)
        ? baseRevision
        : baseRevision + BigInt.one;

    // dryRun or read-only plans never mutate the port.
    if (plan.mode == TimelinePlanMode.dryRun || compiledOps.isEmpty) {
      return TimelinePlanResult(
        ok: true,
        baseRevision: baseRevision,
        predictedRevision: predictedRev,
        steps: stepResults,
        diff: overallDiff,
        approvalRequired: needsApproval,
        noDocumentChange: noChange,
      );
    }

    // Apply mode: enforce approval token when destructive/requiresApproval.
    if (needsApproval) {
      final expectedToken = approvalTokenFor(plan);
      if (plan.approvalToken == null || plan.approvalToken != expectedToken) {
        return TimelinePlanResult(
          ok: false,
          baseRevision: baseRevision,
          predictedRevision: predictedRev,
          steps: stepResults,
          diff: overallDiff,
          approvalRequired: true,
          noDocumentChange: noChange,
          error: const TimelineRouteError(
            code: approvalRequired,
            path: 'approvalToken',
            message:
                'Plan contains destructive or approval-gated edits and requires a valid bound approval token.',
            hint: 'Present the dryRun diff to the user and retry with approvalToken.',
            recoverable: true,
          ),
        );
      }
    }

    // No-op edit plan: do not write a command or bump revision.
    if (noChange) {
      return TimelinePlanResult(
        ok: true,
        baseRevision: baseRevision,
        predictedRevision: baseRevision,
        steps: stepResults,
        diff: overallDiff,
        approvalRequired: needsApproval,
        noDocumentChange: true,
      );
    }

    // Multi-step apply guard: NEVER degrade to sequential per-step commits
    // when U1 CompoundEditOperation is unavailable.
    if (compiledOps.length > 1) {
      if (!port.supportsCompound) {
        return TimelinePlanResult(
          ok: false,
          baseRevision: baseRevision,
          predictedRevision: predictedRev,
          steps: stepResults,
          diff: overallDiff,
          approvalRequired: needsApproval,
          error: const TimelineRouteError(
            code: transactionUnavailable,
            path: 'steps',
            message:
                'Multi-step atomic apply requires Undo R1 U1 CompoundEditOperation support on TimelineEditPort.',
            hint: 'Use mode: dryRun to preview, or execute single-step plans until U1 lands.',
            recoverable: false,
          ),
        );
      }
      // U1 CompoundEditOperation will be constructed here once merged in A2.
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRevision,
        predictedRevision: predictedRev,
        steps: stepResults,
        diff: overallDiff,
        approvalRequired: needsApproval,
        error: const TimelineRouteError(
          code: transactionUnavailable,
          path: 'steps',
          message: 'CompoundEditOperation packaging lands in Slice A2 after U1.',
          recoverable: false,
        ),
      );
    }

    // Single-step apply: commit atomically with expectedRevision CAS.
    try {
      final committed = await port.commit(
        compiledOps.single,
        expectedRevision: plan.expectedRevision,
      );
      return TimelinePlanResult(
        ok: true,
        baseRevision: baseRevision,
        predictedRevision: committed.revision,
        steps: stepResults,
        diff: overallDiff,
        approvalRequired: needsApproval,
        noDocumentChange: committed.hash == port.current.hash &&
            committed.revision == baseRevision,
      );
    } on StudioException catch (e) {
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRevision,
        predictedRevision: baseRevision,
        steps: stepResults,
        diff: overallDiff,
        approvalRequired: needsApproval,
        error: TimelineRouteError(
          code: e.code,
          path: e.path.isEmpty ? 'commit' : e.path,
          message: 'Commit failed: ${e.code}',
          recoverable: e.code == revisionConflict,
          currentRevision: e.code == revisionConflict
              ? port.revision.toString()
              : null,
        ),
      );
    }
  }

  TimelinePlanResult _fail({
    required BigInt baseRevision,
    required List<TimelineStepResult> steps,
    required TimelineRouteError error,
  }) => TimelinePlanResult(
    ok: false,
    baseRevision: baseRevision,
    predictedRevision: baseRevision,
    steps: steps,
    error: error,
  );

  ({Object? value, TimelineRouteError? error}) _resolveStepRefs(
    Object? value,
    Map<String, Map<String, Object?>> stepOutputs, {
    required String stepId,
    required String path,
  }) {
    if (value is String) {
      final match = _stepRefPattern.firstMatch(value);
      if (match != null) {
        final targetStep = match.group(1)!;
        final targetField = match.group(2)!;
        final outputs = stepOutputs[targetStep];
        if (outputs == null || !outputs.containsKey(targetField)) {
          final available = [
            for (final e in stepOutputs.entries)
              for (final k in e.value.keys) '\$${e.key}.$k',
          ];
          return (
            value: null,
            error: TimelineRouteError(
              code: refNotFound,
              stepId: stepId,
              path: path,
              message: 'Unresolved step reference $value.',
              hint: available.isEmpty
                  ? 'No prior step outputs available.'
                  : 'Available references: ${available.take(8).join(', ')}',
              recoverable: true,
            ),
          );
        }
        return (value: outputs[targetField], error: null);
      }
      return (value: value, error: null);
    }
    if (value is List) {
      final out = <Object?>[];
      for (var i = 0; i < value.length; i++) {
        final r = _resolveStepRefs(
          value[i],
          stepOutputs,
          stepId: stepId,
          path: '$path[$i]',
        );
        if (r.error != null) return r;
        out.add(r.value);
      }
      return (value: out, error: null);
    }
    if (value is Map) {
      final out = <String, Object?>{};
      for (final entry in value.entries) {
        final k = entry.key as String;
        final r = _resolveStepRefs(
          entry.value,
          stepOutputs,
          stepId: stepId,
          path: '$path/$k',
        );
        if (r.error != null) return r;
        out[k] = r.value;
      }
      return (value: out, error: null);
    }
    return (value: value, error: null);
  }

  TimelineRouteError? _checkEntityReferences(
    ProjectDocument doc,
    Map<String, Object?> args, {
    required String stepId,
  }) {
    final index = _DocumentEntityIndex.from(doc);

    TimelineRouteError? checkOne(
      String field,
      Object? raw,
      Set<String> validIds,
      String entityLabel,
    ) {
      if (raw is! String) return null;
      if (validIds.contains(raw)) return null;
      final candidates = (validIds.toList()..sort()).take(8).toList();
      return TimelineRouteError(
        code: refNotFound,
        stepId: stepId,
        path: 'steps/$stepId/args/$field',
        message: '$entityLabel $raw not found in current document.',
        hint: candidates.isEmpty
            ? 'Document has no $entityLabel entries.'
            : 'Available ${entityLabel}s: ${candidates.join(', ')}',
        recoverable: true,
      );
    }

    final checks = <(String, Set<String>, String)>[
      ('sequenceId', index.sequenceIds, 'sequence'),
      ('trackId', index.trackIds, 'track'),
      ('clipId', index.clipIds, 'clip'),
      ('effectId', index.effectIds, 'effect'),
      ('transitionId', index.transitionIds, 'transition'),
      ('assetId', index.assetIds, 'asset'),
    ];
    for (final (field, validIds, label) in checks) {
      if (args.containsKey(field) && args[field] != null) {
        final err = checkOne(field, args[field], validIds, label);
        if (err != null) return err;
      }
    }
    if (args['trackIds'] is List) {
      final list = (args['trackIds'] as List).cast<Object?>();
      for (var i = 0; i < list.length; i++) {
        final err = checkOne('trackIds[$i]', list[i], index.trackIds, 'track');
        if (err != null) return err;
      }
    }
    if (args['clipIds'] is List) {
      final list = (args['clipIds'] as List).cast<Object?>();
      for (var i = 0; i < list.length; i++) {
        final err = checkOne('clipIds[$i]', list[i], index.clipIds, 'clip');
        if (err != null) return err;
      }
    }
    return null;
  }

  TimelineRouteError _mapStudioException(
    StudioException e,
    ProjectDocument doc, {
    required String stepId,
    required String defaultPath,
  }) {
    String? hint;
    if (e.code == refNotFound) {
      final idx = _DocumentEntityIndex.from(doc);
      final clips = (idx.clipIds.toList()..sort()).take(8).toList();
      if (clips.isNotEmpty) {
        hint = 'Available clips: ${clips.join(', ')}';
      }
    }
    final isRecoverable =
        e.code == refNotFound ||
        e.code == timeOutOfRange ||
        e.code == toolSchemaInvalid ||
        e.code == 'INVALID_RANGE' ||
        e.code == 'OFF_FRAME_GRID';
    return TimelineRouteError(
      code: e.code,
      stepId: stepId,
      path: e.path.isEmpty ? defaultPath : e.path,
      message: 'Operation failed with ${e.code}.',
      hint: hint,
      recoverable: isRecoverable,
    );
  }
}

final class _DocumentEntityIndex {
  _DocumentEntityIndex({
    required this.sequenceIds,
    required this.trackIds,
    required this.clipIds,
    required this.effectIds,
    required this.transitionIds,
    required this.assetIds,
  });

  factory _DocumentEntityIndex.from(ProjectDocument doc) {
    final j = doc.toJson();
    final seqIds = <String>{};
    final trackIds = <String>{};
    final clipIds = <String>{};
    for (final s in (j['sequences'] as List).cast<Map<String, dynamic>>()) {
      seqIds.add(s['id'] as String);
      for (final t in (s['tracks'] as List).cast<Map<String, dynamic>>()) {
        trackIds.add(t['id'] as String);
        for (final item in (t['items'] as List).cast<Map<String, dynamic>>()) {
          if (item.containsKey('source')) {
            clipIds.add(item['id'] as String);
          }
        }
      }
    }
    final effectIds = {
      for (final e in (j['effects'] as List).cast<Map<String, dynamic>>())
        e['id'] as String,
    };
    final transitionIds = {
      for (final t in (j['transitions'] as List).cast<Map<String, dynamic>>())
        t['id'] as String,
    };
    final assetIds = {
      for (final a in (j['assets'] as List).cast<Map<String, dynamic>>())
        a['id'] as String,
    };
    return _DocumentEntityIndex(
      sequenceIds: seqIds,
      trackIds: trackIds,
      clipIds: clipIds,
      effectIds: effectIds,
      transitionIds: transitionIds,
      assetIds: assetIds,
    );
  }

  final Set<String> sequenceIds;
  final Set<String> trackIds;
  final Set<String> clipIds;
  final Set<String> effectIds;
  final Set<String> transitionIds;
  final Set<String> assetIds;
}

Map<String, BigInt> _collectVersions(ProjectDocument doc) {
  final out = <String, BigInt>{};
  void scan(Object? x) {
    if (x is Map) {
      final id = x['id'];
      final ver = x['version'];
      if (id is String && ver is String) {
        final parsed = BigInt.tryParse(ver);
        if (parsed != null) {
          final cur = out[id];
          if (cur == null || parsed > cur) out[id] = parsed;
        }
      }
      for (final v in x.values) {
        scan(v);
      }
    } else if (x is List) {
      for (final v in x) {
        scan(v);
      }
    }
  }

  scan(doc.toJson());
  return out;
}

/// Computes a structured diff between [before] and [after], aligning entities
/// by ID and ignoring `version` fields, producing `summary`,
/// `affectedTrackIds`, `affectedRange`, and duration deltas.
TimelinePlanDiff computeTimelineDiff(
  ProjectDocument before,
  ProjectDocument after,
) {
  final bJson = before.toJson();
  final aJson = after.toJson();
  final noChange = before.hash == after.hash;

  final durBefore = _rootDuration(bJson);
  final durAfter = _rootDuration(aJson);
  final durDelta = durAfter - durBefore;

  final bEntities = _extractEntities(bJson);
  final aEntities = _extractEntities(aJson);

  final added = <TimelineEntityDiff>[];
  final removed = <TimelineEntityDiff>[];
  final modified = <TimelineEntityDiff>[];
  final affectedTrackIds = <String>{};
  Q? minStart;
  Q? maxEnd;

  void includeRange(TimelineTimeSpan? span) {
    if (span == null) return;
    if (minStart == null || span.start < minStart!) minStart = span.start;
    if (maxEnd == null || span.end > maxEnd!) maxEnd = span.end;
  }

  final allKeys = <String>{...bEntities.keys, ...aEntities.keys}.toList()
    ..sort();
  for (final key in allKeys) {
    final b = bEntities[key];
    final a = aEntities[key];
    if (b == null && a != null) {
      added.add(
        TimelineEntityDiff(
          entityType: a.type,
          entityId: a.id,
          trackId: a.trackId,
          after: a.normalized,
        ),
      );
      if (a.trackId != null) affectedTrackIds.add(a.trackId!);
      includeRange(a.span);
    } else if (b != null && a == null) {
      removed.add(
        TimelineEntityDiff(
          entityType: b.type,
          entityId: b.id,
          trackId: b.trackId,
          before: b.normalized,
        ),
      );
      if (b.trackId != null) affectedTrackIds.add(b.trackId!);
      includeRange(b.span);
    } else if (b != null && a != null) {
      if (contentHash(b.normalized) != contentHash(a.normalized)) {
        modified.add(
          TimelineEntityDiff(
            entityType: a.type,
            entityId: a.id,
            trackId: a.trackId ?? b.trackId,
            before: b.normalized,
            after: a.normalized,
          ),
        );
        if (b.trackId != null) affectedTrackIds.add(b.trackId!);
        if (a.trackId != null) affectedTrackIds.add(a.trackId!);
        includeRange(b.span);
        includeRange(a.span);
      }
    }
  }

  // Also detect project title change.
  if (bJson['title'] != aJson['title']) {
    modified.add(
      TimelineEntityDiff(
        entityType: 'project',
        entityId: aJson['projectId'] as String,
        before: {'title': bJson['title']},
        after: {'title': aJson['title']},
      ),
    );
  }

  final sortedTracks = affectedTrackIds.toList()..sort();
  final affectedRange = (minStart != null && maxEnd != null)
      ? TimelineTimeSpan(start: minStart!, end: maxEnd!)
      : null;

  final summaryParts = <String>[];
  if (noChange) {
    summaryParts.add('无时间线变更');
  } else {
    if (added.isNotEmpty) summaryParts.add('新增 ${added.length} 项');
    if (modified.isNotEmpty) summaryParts.add('修改 ${modified.length} 项');
    if (removed.isNotEmpty) summaryParts.add('删除 ${removed.length} 项');
    if (sortedTracks.isNotEmpty) {
      summaryParts.add('涉及轨道 ${sortedTracks.length} 条');
    }
    if (durDelta != Q.of(0)) {
      summaryParts.add('总时长变化 $durDelta s');
    }
  }

  return TimelinePlanDiff(
    summary: summaryParts.join('，'),
    affectedTrackIds: sortedTracks,
    affectedRange: affectedRange,
    added: added,
    removed: removed,
    modified: modified,
    durationBefore: durBefore,
    durationAfter: durAfter,
    durationDelta: durDelta,
    noDocumentChange: noChange,
  );
}

Q _rootDuration(Map<String, dynamic> docJson) {
  final rootId = docJson['rootSequenceId'] as String;
  final seqs = (docJson['sequences'] as List).cast<Map<String, dynamic>>();
  final seq = seqs.where((s) => s['id'] == rootId).firstOrNull;
  if (seq == null) return Q.of(0);
  return Q.fromJson(Map<String, dynamic>.from(seq['duration'] as Map));
}

final class _ExtractedEntity {
  const _ExtractedEntity({
    required this.type,
    required this.id,
    required this.normalized,
    this.trackId,
    this.span,
  });

  final String type;
  final String id;
  final String? trackId;
  final TimelineTimeSpan? span;
  final Map<String, Object?> normalized;
}

Map<String, Object?> _stripVersion(Map<String, dynamic> raw) {
  final copy = <String, Object?>{};
  for (final e in raw.entries) {
    if (e.key == 'version' || e.key == 'items') continue;
    copy[e.key] = e.value;
  }
  return copy;
}

TimelineTimeSpan? _spanFromRange(Object? raw) {
  if (raw is! Map) return null;
  final start = Q.fromJson(Map<String, dynamic>.from(raw['start'] as Map));
  final dur = Q.fromJson(Map<String, dynamic>.from(raw['duration'] as Map));
  return TimelineTimeSpan(start: start, end: start + dur);
}

Map<String, _ExtractedEntity> _extractEntities(Map<String, dynamic> docJson) {
  final out = <String, _ExtractedEntity>{};
  for (final seq in (docJson['sequences'] as List).cast<Map<String, dynamic>>()) {
    for (final track in (seq['tracks'] as List).cast<Map<String, dynamic>>()) {
      final tid = track['id'] as String;
      out['track:$tid'] = _ExtractedEntity(
        type: 'track',
        id: tid,
        trackId: tid,
        normalized: _stripVersion(track),
      );
      for (final item in (track['items'] as List).cast<Map<String, dynamic>>()) {
        if (!item.containsKey('source')) continue;
        final cid = item['id'] as String;
        out['clip:$cid'] = _ExtractedEntity(
          type: 'clip',
          id: cid,
          trackId: tid,
          span: _spanFromRange(item['timelineRange']),
          normalized: _stripVersion(item),
        );
      }
    }
  }
  for (final tr in (docJson['transitions'] as List).cast<Map<String, dynamic>>()) {
    final id = tr['id'] as String;
    final cut = Q.fromJson(Map<String, dynamic>.from(tr['cut'] as Map));
    final before = Q.fromJson(Map<String, dynamic>.from(tr['before'] as Map));
    final after = Q.fromJson(Map<String, dynamic>.from(tr['after'] as Map));
    out['transition:$id'] = _ExtractedEntity(
      type: 'transition',
      id: id,
      trackId: tr['trackId'] as String?,
      span: TimelineTimeSpan(start: cut - before, end: cut + after),
      normalized: _stripVersion(tr),
    );
  }
  for (final fx in (docJson['effects'] as List).cast<Map<String, dynamic>>()) {
    final id = fx['id'] as String;
    out['effect:$id'] = _ExtractedEntity(
      type: 'effect',
      id: id,
      normalized: _stripVersion(fx),
    );
  }
  for (final c in (docJson['captions'] as List).cast<Map<String, dynamic>>()) {
    final id = c['id'] as String;
    out['caption:$id'] = _ExtractedEntity(
      type: 'caption',
      id: id,
      trackId: c['trackId'] as String?,
      span: _spanFromRange(c['timelineRange']),
      normalized: _stripVersion(c),
    );
  }
  for (final m in (docJson['markers'] as List).cast<Map<String, dynamic>>()) {
    final id = m['id'] as String;
    final time = Q.fromJson(Map<String, dynamic>.from(m['time'] as Map));
    final dur = Q.fromJson(Map<String, dynamic>.from(m['duration'] as Map));
    out['marker:$id'] = _ExtractedEntity(
      type: 'marker',
      id: id,
      span: TimelineTimeSpan(start: time, end: time + dur),
      normalized: _stripVersion(m),
    );
  }
  return out;
}
