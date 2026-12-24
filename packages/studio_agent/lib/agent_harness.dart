import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'agent_availability.dart';
import 'agent_journal.dart';
import 'budget_controller.dart';
import 'context_builder.dart';
import 'llm_runtime.dart';
import 'format_repair.dart';
import 'message_protocol.dart';
import 'model_pack.dart';
import 'plan_validator.dart';
import 'timeline_capability_router.dart';
import 'tool_registry.dart';

typedef Hook = void Function(String phase, Map<String, Object?> ctx);

final class TurnInput {
  TurnInput({
    required this.sessionId,
    required this.turnId,
    required this.messageId,
    required this.commandId,
    required List<ContextSegment> segments,
    this.toolsEnabled = true,
  }) : segments = List.unmodifiable(segments) {
    requireId(sessionId);
    requireId(turnId);
    requireId(messageId);
    requireId(commandId);
  }

  final String sessionId, turnId, messageId, commandId;
  final List<ContextSegment> segments;
  final bool toolsEnabled;
}

final class TurnResult {
  TurnResult({
    required this.text,
    this.toolName,
    this.toolResult,
    this.pendingApproval = false,
    this.applied = false,
    this.approvalCommandId,
  });

  final String text;
  final String? toolName;
  final Map<String, Object?>? toolResult;
  final bool pendingApproval;
  final bool applied;
  final String? approvalCommandId;
}

/// turn / run / step loop with fail-closed middleware, approval gates,
/// duplicate-command suppression, and late-result CAS against hand edits.
final class AgentHarness {
  AgentHarness({
    required this.runtime,
    required this.registry,
    required this.packRegistry,
    this.timelineRouter,
    List<Hook>? hooks,
  }) : hooks = List.unmodifiable(hooks ?? const []);

  final LlmRuntimeAdapter runtime;
  final ToolRegistry registry;
  final ModelPackRegistry packRegistry;
  final TimelineCapabilityRouter? timelineRouter;
  final List<Hook> hooks;
  final MessageLog messages = MessageLog();
  final AgentJournal journal = AgentJournal();
  final BudgetController budget = BudgetController();
  final Map<String, int> projectRevision = {};
  final Set<String> approvedCommands = {};
  final Map<String, ToolCallPlan> pendingPlans = {};
  final Map<String, String> pendingText = {};
  String? pendingSteer;
  final Map<String, void Function()> _repairGuards = {};
  final Map<String, TimelineEditPlan> pendingTimelinePlans = {};
  final Map<String, TimelinePlanResult> pendingTimelinePreviews = {};
  final Map<String, String> approvedTimelineTokens = {};
  int _timelineJournalSeq = 0;

  void _runHooks(String phase, Map<String, Object?> ctx) {
    for (final hook in hooks) {
      hook(phase, ctx);
    }
    // Hooks may not register tools or approve commands.
    if (ctx['escalate'] == true || ctx['registerTool'] != null) {
      throw const StudioException(hookPrivilegeEscalation);
    }
  }

  AgentAvailability availability() => AgentAvailability.inspect(packRegistry);

  void steer([String text = 'steer']) {
    pendingSteer = text;
  }

  void cancel() {
    budget.cancel();
    runtime.cancel();
  }

  void approve(String commandId) {
    requireId(commandId);
    approvedCommands.add(commandId);
  }

  /// Record a user hand-edit so a late tool result cannot overwrite it.
  void handEdit(String projectId, {required int revision}) {
    requireId(projectId);
    projectRevision[projectId] = revision;
  }

  Future<TurnResult> runTurn(
    TurnInput input, {
    int? expectedRevision,
    DateTime Function()? now,
    Duration? timeout,
    DateTime? startedAt,
  }) async {
    budget.requireOpen();
    availability().requireAgent();
    DateTime stamp() => (now ?? DateTime.now)();
    final started = startedAt ?? stamp();
    void requireDeadline() {
      if (timeout == null) return;
      if (!stamp().difference(started).isNegative &&
          stamp().difference(started) >= timeout) {
        throw const StudioException(recoverableTimeout);
      }
    }

    try {
      requireDeadline();
      messages.requireFresh(input.commandId);
      messages.accept(
        AgentMessage(
          id: input.messageId,
          sessionId: input.sessionId,
          turnId: input.turnId,
          role: MessageRole.user,
          body: input.segments.map((s) => s.body).join('\n'),
          trusted: input.segments.every((s) => s.trusted),
        ),
      );
      _runHooks('beforeTurn', {});
      final prompt = ContextBuilder().build(
        segments: input.segments,
        runtime: runtime,
      );
      final cap = runtime.capabilities();
      if (input.toolsEnabled && !cap.supportsTools) {
        throw const StudioException(toolsUnsupported);
      }
      final pack = packRegistry.loadedPack;
      final manifest = pack == null
          ? null
          : packRegistry.inspectCatalog(pack.packId);
      final runtimeIdentity = runtime.runtimeId;
      final revisions = Map<String, int>.from(projectRevision);
      final catalog = RepairCatalog(registry);
      final catalogHash = catalog.hash;
      void requireRepairFresh() {
        budget.requireOpen();
        requireDeadline();
        final current = runtime.capabilities();
        if (!identical(packRegistry.loadedPack, pack) ||
            (pack != null &&
                !identical(
                  packRegistry.inspectCatalog(pack.packId),
                  manifest,
                )) ||
            runtime.runtimeId != runtimeIdentity ||
            current.runtimeId != cap.runtimeId ||
            current.supportsTools != cap.supportsTools ||
            current.contextTokens != cap.contextTokens ||
            current.outputTokens != cap.outputTokens ||
            revisions.length != projectRevision.length ||
            revisions.entries.any((e) => projectRevision[e.key] != e.value)) {
          throw const StudioException(
            planInvalid,
            'format-repair-context-drift',
          );
        }
        catalog.requireCurrent(catalogHash);
      }

      final validator = PlanValidator(
        registry,
        untrustedBodies: ContextBuilder.untrustedBodies(input.segments),
      );
      final generated = await FormatRepairGeneration(
        runtime: runtime,
        budget: budget,
        journal: journal,
        catalog: catalog,
        identity: [
          input.sessionId,
          input.turnId,
          input.messageId,
          input.commandId,
        ],
        checkFresh: requireRepairFresh,
        validate: validator.validate,
        now: stamp,
      ).generate(prompt, input.toolsEnabled);
      final rawTool = generated.raw;
      final turnPayload = <String, Object?>{'text': generated.text};
      if (rawTool != null) {
        turnPayload['toolCall'] = rawTool;
      }
      journal.append(
        id: 'j-${input.commandId}',
        kind: 'turn',
        commandId: input.commandId,
        payload: turnPayload,
        at: DateTime.now().toUtc(),
      );
      if (rawTool == null) {
        return TurnResult(text: generated.text);
      }
      final plan = PlanValidator(
        registry,
        untrustedBodies: ContextBuilder.untrustedBodies(input.segments),
      ).validate(rawTool);
      if (generated.repaired) {
        requireRepairFresh();
        final approvalId =
            'fra1-${repairHash(jsonEncode([input.commandId, 2, generated.promptHash, generated.schemaHash, repairHash(rawTool)]))}';
        // A repaired proposal has its own fresh confirmation key. The original
        // public command remains claimed and cannot authorize this proposal.
        pendingPlans[approvalId] = plan;
        pendingText[approvalId] = generated.text;
        _repairGuards[approvalId] = () {
          requireRepairFresh();
          if (expectedRevision != null) {
            final current =
                projectRevision[plan.arguments['clipId'] as String? ??
                    'project'] ??
                0;
            if (current != expectedRevision) {
              throw const StudioException(handEditCas, 'revision');
            }
          }
        };
        return TurnResult(
          text: generated.text,
          toolName: plan.name,
          pendingApproval: true,
          approvalCommandId: approvalId,
        );
      }
      budget.recordToolCall(
        jsonEncode({'name': plan.name, 'args': plan.arguments}),
      );
      final tool = registry.lookup(plan.name)!;
      if (tool.requiresApproval &&
          !approvedCommands.contains(input.commandId)) {
        _runHooks('beforeApproval', {'tool': plan.name});
        journal.append(
          id: 'j-${input.commandId}-pending',
          kind: 'pendingApproval',
          commandId: '${input.commandId}-pending',
          payload: {'tool': plan.name},
          at: DateTime.now().toUtc(),
        );
        pendingPlans[input.commandId] = plan;
        pendingText[input.commandId] = generated.text;
        return TurnResult(
          text: generated.text,
          toolName: plan.name,
          pendingApproval: true,
          applied: false,
        );
      }
      if (expectedRevision != null) {
        final current =
            projectRevision[plan.arguments['clipId'] as String? ?? 'project'] ??
            0;
        if (current != expectedRevision) {
          throw StudioException(handEditCas, 'revision');
        }
      }
      final result = await tool.handler(plan.arguments);
      journal.append(
        id: 'j-${input.commandId}-tool',
        kind: 'toolResult',
        commandId: '${input.commandId}-tool',
        payload: result,
        at: DateTime.now().toUtc(),
      );
      return TurnResult(
        text: generated.text,
        toolName: plan.name,
        toolResult: result,
        applied: true,
      );
    } on StudioException catch (e) {
      if (e.code == hookPrivilegeEscalation) rethrow;
      final recoverable = e.code == recoverableTimeout;
      journal.append(
        id: 'j-${input.commandId}-err',
        kind: 'error',
        commandId: '${input.commandId}-err',
        payload: {'code': e.code, 'path': e.path, 'recoverable': recoverable},
        at: stamp().toUtc(),
      );
      rethrow;
    }
  }

  /// Execute a previously previewed tool after an explicit approval.
  /// Side effects stay 0 until this method runs.
  Future<TurnResult> applyApproved(String commandId) async {
    budget.requireOpen();
    if (!approvedCommands.contains(commandId)) {
      throw StudioException(approvalRequired, commandId);
    }
    final guard = _repairGuards.remove(commandId);
    if (guard != null) {
      try {
        guard();
      } on Object {
        pendingPlans.remove(commandId);
        pendingText.remove(commandId);
        approvedCommands.remove(commandId);
        rethrow;
      }
    }
    final plan = pendingPlans.remove(commandId);
    if (plan == null) {
      throw StudioException(planInvalid, commandId);
    }
    if (guard != null) {
      budget.recordToolCall(
        jsonEncode({'name': plan.name, 'args': plan.arguments}),
      );
    }
    final tool = registry.lookup(plan.name)!;
    final result = await tool.handler(plan.arguments);
    journal.append(
      id: 'j-$commandId-tool',
      kind: 'toolResult',
      commandId: '$commandId-tool',
      payload: result,
      at: DateTime.now().toUtc(),
    );
    return TurnResult(
      text: pendingText[commandId] ?? '',
      toolName: plan.name,
      toolResult: result,
      applied: true,
    );
  }

  /// A late tool result arriving after a hand-edit is dropped, not applied.
  void applyLateResult({
    required String projectId,
    required int resultRevision,
    required Map<String, Object?> payload,
  }) {
    final current = projectRevision[projectId] ?? 0;
    if (resultRevision != current) {
      throw StudioException(lateResultDropped, projectId);
    }
  }

  TimelineCapabilityRouter _requireTimelineRouter() {
    final router = timelineRouter;
    if (router == null) {
      throw const StudioException(capabilityPending, 'timelineRouter');
    }
    return router;
  }

  /// Inspect the real timeline document through [TimelineCapabilityRouter].
  Future<TimelinePlanResult> inspectTimeline({
    Map<String, Object?> args = const {},
    String planId = 'inspect',
    DateTime Function()? now,
  }) async {
    budget.requireOpen();
    final router = _requireTimelineRouter();
    final stamp = (now ?? DateTime.now)().toUtc();
    final seq = ++_timelineJournalSeq;
    final result = await router.execute(
      TimelineEditPlan(
        planId: planId,
        expectedRevision: router.port.revision,
        mode: TimelinePlanMode.dryRun,
        steps: [
          TimelinePlanStep(
            stepId: 'inspect',
            capabilityId: 'timeline.query.inspect',
            args: args,
          ),
        ],
      ),
    );
    journal.append(
      id: 'j-tl-inspect-$seq',
      kind: 'timelineInspect',
      commandId: '$planId-inspect-$seq',
      payload: {
        'planId': planId,
        'ok': result.ok,
        'baseRevision': result.baseRevision.toString(),
      },
      at: stamp,
    );
    return result;
  }

  /// Preview a multi-step [TimelineEditPlan] in dry-run mode without mutating
  /// the document, revision, or undo stack.
  Future<TimelinePlanResult> previewTimelinePlan(
    TimelineEditPlan plan, {
    DateTime Function()? now,
  }) async {
    budget.requireOpen();
    final router = _requireTimelineRouter();
    final stamp = (now ?? DateTime.now)().toUtc();
    final seq = ++_timelineJournalSeq;
    final dryRunPlan = TimelineEditPlan(
      planId: plan.planId,
      expectedRevision: plan.expectedRevision,
      mode: TimelinePlanMode.dryRun,
      steps: plan.steps,
      label: plan.label,
      approvalToken: plan.approvalToken,
    );
    final result = await router.execute(dryRunPlan);
    if (result.ok) {
      pendingTimelinePlans[plan.planId] = dryRunPlan;
      pendingTimelinePreviews[plan.planId] = result;
    }
    journal.append(
      id: 'j-tl-dryrun-$seq',
      kind: 'timelineDryRun',
      commandId: '${plan.planId}-dryrun-$seq',
      payload: {
        'planId': plan.planId,
        'ok': result.ok,
        'approvalRequired': result.approvalRequired,
        'baseRevision': result.baseRevision.toString(),
        'predictedRevision': result.predictedRevision.toString(),
        if (result.error != null) 'errorCode': result.error!.code,
      },
      at: stamp,
    );
    return result;
  }

  /// Issue a bound approval token for a previously previewed timeline plan.
  String approveTimelinePlan(String planId, {DateTime Function()? now}) {
    requireId(planId);
    final plan = pendingTimelinePlans[planId];
    if (plan == null) {
      throw StudioException(planInvalid, planId);
    }
    return approveTimelinePlanDirect(plan, now: now);
  }

  /// Issue a bound approval token directly for [plan] (bound to plan content,
  /// catalog hash, and expectedRevision).
  String approveTimelinePlanDirect(
    TimelineEditPlan plan, {
    DateTime Function()? now,
  }) {
    final router = _requireTimelineRouter();
    final token = router.approvalTokenFor(plan);
    approvedTimelineTokens[plan.planId] = token;
    final seq = ++_timelineJournalSeq;
    journal.append(
      id: 'j-tl-approve-$seq',
      kind: 'timelineApproved',
      commandId: '${plan.planId}-approve-$seq',
      payload: {
        'planId': plan.planId,
        'expectedRevision': plan.expectedRevision.toString(),
      },
      at: (now ?? DateTime.now)().toUtc(),
    );
    return token;
  }

  /// Apply a multi-step [TimelineEditPlan] through [TimelineCapabilityRouter],
  /// enforcing approval tokens, atomic compound commits, and optimistic
  /// [expectedRevision] conflict detection against concurrent user edits.
  Future<TimelinePlanResult> applyTimelinePlan(
    TimelineEditPlan plan, {
    String? approvalToken,
    DateTime Function()? now,
  }) async {
    budget.requireOpen();
    final router = _requireTimelineRouter();
    final stamp = (now ?? DateTime.now)().toUtc();
    _runHooks('beforeTimelineApply', {
      'planId': plan.planId,
      'stepCount': plan.steps.length,
    });
    final effectiveToken =
        approvalToken ??
        plan.approvalToken ??
        approvedTimelineTokens[plan.planId];
    final applyPlan = TimelineEditPlan(
      planId: plan.planId,
      expectedRevision: plan.expectedRevision,
      mode: TimelinePlanMode.apply,
      steps: plan.steps,
      label: plan.label,
      approvalToken: effectiveToken,
    );
    final result = await router.execute(applyPlan);
    final seq = ++_timelineJournalSeq;
    if (result.ok) {
      pendingTimelinePlans.remove(plan.planId);
      pendingTimelinePreviews.remove(plan.planId);
      approvedTimelineTokens.remove(plan.planId);
      journal.append(
        id: 'j-tl-apply-$seq',
        kind: 'timelineApply',
        commandId: '${plan.planId}-apply-$seq',
        payload: {
          'planId': plan.planId,
          'baseRevision': result.baseRevision.toString(),
          'predictedRevision': result.predictedRevision.toString(),
          'noDocumentChange': result.noDocumentChange,
        },
        at: stamp,
      );
    } else {
      journal.append(
        id: 'j-tl-err-$seq',
        kind: 'timelineError',
        commandId: '${plan.planId}-err-$seq',
        payload: {
          'planId': plan.planId,
          'code': result.error?.code,
          'path': result.error?.path,
          if (result.error?.currentRevision != null)
            'currentRevision': result.error!.currentRevision,
        },
        at: stamp,
      );
    }
    return result;
  }

  /// Undo the latest committed command on the routed timeline port in one step.
  Future<ProjectDocument> undoTimeline({DateTime Function()? now}) async {
    budget.requireOpen();
    final router = _requireTimelineRouter();
    final doc = await router.port.undo(expectedRevision: router.port.revision);
    final seq = ++_timelineJournalSeq;
    journal.append(
      id: 'j-tl-undo-$seq',
      kind: 'timelineUndo',
      commandId: 'timeline-undo-$seq',
      payload: {'revision': doc.revision.toString()},
      at: (now ?? DateTime.now)().toUtc(),
    );
    return doc;
  }

  /// Redo the latest undone command on the routed timeline port in one step.
  Future<ProjectDocument> redoTimeline({DateTime Function()? now}) async {
    budget.requireOpen();
    final router = _requireTimelineRouter();
    final doc = await router.port.redo(expectedRevision: router.port.revision);
    final seq = ++_timelineJournalSeq;
    journal.append(
      id: 'j-tl-redo-$seq',
      kind: 'timelineRedo',
      commandId: 'timeline-redo-$seq',
      payload: {'revision': doc.revision.toString()},
      at: (now ?? DateTime.now)().toUtc(),
    );
    return doc;
  }
}
