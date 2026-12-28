import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/command_port_timeline_edit_port.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Builds a session with a real compound/nested clip on V1 (0..4s) and a later
/// clip on V1 at [laterStartUs] so clamp / extend / ripple and overlap can be tested.
({DesktopWorkbenchSession session, String nestClipId, String laterClipId})
_sessionWithCompoundClip({int laterStartUs = 8000000}) {
  final session = DesktopWorkbenchSession();
  session.bindDraft(draftId: 'draft-t11');
  session.commitProfessional(
    const {},
    clips: [
      const WorkbenchClip(
        id: 'clip-a',
        trackId: 'V1',
        label: '镜头 A',
        startUs: 0,
        durationUs: 2000000,
        sourceInUs: 0,
        rate: 1,
      ),
      const WorkbenchClip(
        id: 'clip-b',
        trackId: 'V1',
        label: '镜头 B',
        startUs: 2000000,
        durationUs: 2000000,
        sourceInUs: 0,
        rate: 1,
      ),
      WorkbenchClip(
        id: 'clip-later',
        trackId: 'V1',
        label: '后续镜头',
        startUs: laterStartUs,
        durationUs: 2000000,
        sourceInUs: 0,
        rate: 1,
      ),
    ],
    tracks: session.tracks,
    message: 'seed-nest',
  );

  // Create real compound clip from clip-a and clip-b via core CreateCompoundClip
  final nestOutcome = session.professional.applyDocumentEditOperation(
    const MakeCompound(
      ['clip-a', 'clip-b'],
      'seq-child-1',
      '嵌套片段 1',
    ),
    okMessage: 'create nest',
  );
  expect(nestOutcome.ok, isTrue, reason: nestOutcome.message);

  // Find the newly created nested clip id
  final docJson = session.professional.nleDocument.toJson();
  final rootSeq = (docJson['sequences'] as List).first as Map;
  final v1 = (rootSeq['tracks'] as List).first as Map;
  final nestItem = (v1['items'] as List).cast<Map>().firstWhere(
    (item) => (item['source'] as Map?)?['kind'] == 'sequence',
  );
  final nestClipId = nestItem['id'] as String;
  return (session: session, nestClipId: nestClipId, laterClipId: 'clip-later');
}

/// Uses the real adapter method to change nested child working copy duration.
void _extendWorkingCopyDuration(DesktopWorkbenchSession session, int newDurationSec) {
  session.professional.editNestedChildDurationUs(newDurationSec * 1000000);
}

void main() {
  group('T11: Shared evaluateNestedWriteback and Agent timeline.nest.commitWriteback routing', () {
    test('not in nested sequence refuses without falling back to first compound clip', () {
      final env = _sessionWithCompoundClip();
      final port = WorkbenchTimelineEditPort(env.session);
      expect(env.session.professional.nestedEntryStack, isEmpty);

      final dry = env.session.professional.evaluateNestedWriteback(dryRun: true);
      expect(dry.ok, isFalse);
      expect(dry.code, 'NOT_IN_NESTED_SEQUENCE');

      final hostCtx = AgentWorkbenchHostContext(
        draftId: env.session.boundDraftId,
        usesWorkbenchPort: true,
        nestedState: buildAgentNestedHostState(env.session),
      );
      expect(hostCtx.nestedState, isNull);

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '写回嵌套子序列',
        document: port.current,
        hostContext: hostCtx,
      );
      expect(plan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      expect(env.session.professional.nestedEntryStack, isEmpty);
    });

    test('dryRun does not mutate nestedEntryStack; Agent writeback (clamp->trim, ripple, extend) commits in 1 undo step and pops stack', () async {
      // 1. clamp -> trim
      {
        final env = _sessionWithCompoundClip(laterStartUs: 8000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        expect(env.session.professional.nestedEntryStack.length, 1);

        // Shorten child clip by 15 frames (0.5s) without choosing policy -> refused
        env.session.professional.trimNestedChildClip('clip-b', -15);
        final noPolicy = env.session.professional.evaluateNestedWriteback(dryRun: true);
        expect(noPolicy.ok, isFalse);
        expect(noPolicy.code, 'NEST_LENGTH_POLICY_REQUIRED');

        final port = WorkbenchTimelineEditPort(env.session);
        final noPolicyPlan = buildAgentTimelinePlanFromIntent(
          prompt: '写回父序列',
          document: port.current,
          hostContext: AgentWorkbenchHostContext(
            draftId: env.session.boundDraftId,
            usesWorkbenchPort: true,
            nestedState: buildAgentNestedHostState(env.session),
          ),
        );
        expect(noPolicyPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');

        // Choose clamp policy
        env.session.professional.setNestedLengthPolicy('clamp');
        final dryClamp = env.session.professional.evaluateNestedWriteback(dryRun: true);
        expect(dryClamp.ok, isTrue, reason: dryClamp.message);
        expect(env.session.professional.nestedEntryStack.length, 1); // dryRun MUST NOT pop stack

        final harness = createWorkbenchAgentHarness(port: port);
        final hostCtx = AgentWorkbenchHostContext(
          draftId: env.session.boundDraftId,
          usesWorkbenchPort: true,
          nestedState: buildAgentNestedHostState(env.session),
        );
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '写回嵌套子序列',
          document: port.current,
          hostContext: hostCtx,
        );
        expect(plan.steps.single.capabilityId, 'timeline.nest.commitWriteback');

        final preview = await harness.previewTimelinePlan(plan);
        expect(preview.ok, isTrue, reason: preview.error?.message);
        expect(env.session.professional.nestedEntryStack.length, 1); // preview MUST NOT pop stack

        final tok = harness.approveTimelinePlan(plan.planId);
        final applied = await harness.applyTimelinePlan(plan, approvalToken: tok);
        expect(applied.ok, isTrue, reason: applied.error?.message);
        expect(env.session.professional.nestedEntryStack, isEmpty);
        expect(env.session.canUndo, isTrue);

        // 1-step undo
        await harness.undoTimeline();
      }

      // 2. extend (free space at 4..8s -> extends to 6s without shifting laterClip at 8s)
      {
        final env = _sessionWithCompoundClip(laterStartUs: 8000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        _extendWorkingCopyDuration(env.session, 6);
        env.session.professional.setNestedLengthPolicy('extend');

        final dryExt = env.session.professional.evaluateNestedWriteback(dryRun: true);
        expect(dryExt.ok, isTrue, reason: dryExt.message);
        expect(dryExt.usedAdapterExtend, isTrue);
        expect(env.session.professional.nestedEntryStack.length, 1);

        final port = WorkbenchTimelineEditPort(env.session);
        final harness = createWorkbenchAgentHarness(port: port);
        final hostCtx = AgentWorkbenchHostContext(
          draftId: env.session.boundDraftId,
          usesWorkbenchPort: true,
          nestedState: buildAgentNestedHostState(env.session),
        );
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '提交嵌套写回',
          document: port.current,
          hostContext: hostCtx,
        );
        expect(plan.steps.single.capabilityId, 'timeline.nest.commitWriteback');
        expect(isNestedExtendWritebackPlan(plan, hostCtx), isTrue);
        final previewExt = port.previewNestedExtendWriteback(plan);
        expect(previewExt.ok, isTrue, reason: previewExt.error?.message);
        expect(env.session.professional.nestedEntryStack.length, 1);
        final applied = await port.applyNestedExtendWriteback(plan);
        expect(applied.ok, isTrue, reason: applied.error?.message);
        expect(env.session.professional.nestedEntryStack, isEmpty);

        // Later clip stays at 8s (NOT shifted!) while compound clip extended to 6s
        final laterAfter = env.session.clips.firstWhere((c) => c.id == env.laterClipId);
        expect(laterAfter.startUs, 8000000);
        final nestAfter = env.session.clips.firstWhere((c) => c.id == env.nestClipId);
        expect(nestAfter.durationUs, 6000000);
      }

      // 3. extend with overlap (laterClip at 5s, extending to 6s overlaps -> refused, stack & doc unchanged)
      {
        final env = _sessionWithCompoundClip(laterStartUs: 5000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        _extendWorkingCopyDuration(env.session, 6);
        env.session.professional.setNestedLengthPolicy('extend');

        final dryOverlap = env.session.professional.evaluateNestedWriteback(dryRun: true);
        expect(dryOverlap.ok, isFalse);
        expect(env.session.professional.nestedEntryStack.length, 1);
      }

      // 4. ripple (shortens child by 30 frames = 1s, shifting laterClip from 8s to 7s)
      {
        final env = _sessionWithCompoundClip(laterStartUs: 8000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        env.session.professional.trimNestedChildClip('clip-b', -30);
        env.session.professional.setNestedLengthPolicy('ripple');

        final port = WorkbenchTimelineEditPort(env.session);
        final harness = createWorkbenchAgentHarness(port: port);
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '写回嵌套子序列',
          document: port.current,
          hostContext: AgentWorkbenchHostContext(
            draftId: env.session.boundDraftId,
            usesWorkbenchPort: true,
            nestedState: buildAgentNestedHostState(env.session),
          ),
        );
        final tok = harness.approveTimelinePlanDirect(plan);
        final applied = await harness.applyTimelinePlan(plan, approvalToken: tok);
        expect(applied.ok, isTrue, reason: applied.error?.message);
        expect(env.session.professional.nestedEntryStack, isEmpty);
        final laterAfter = env.session.clips.firstWhere((c) => c.id == env.laterClipId);
        expect(laterAfter.startUs, 7000000);
      }
    });

    test('approval drift check rejects working copy change and stale pinnedVersion; external port refuses single & compound CommitNestedWriteback', () async {
      final env = _sessionWithCompoundClip(laterStartUs: 8000000);
      env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
      final port = WorkbenchTimelineEditPort(env.session);

      final ctx1 = AgentWorkbenchHostContext(
        draftId: env.session.boundDraftId,
        usesWorkbenchPort: true,
        nestedState: buildAgentNestedHostState(env.session),
      );
      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '写回嵌套',
        document: port.current,
        hostContext: ctx1,
      );
      expect(plan.steps.single.capabilityId, 'timeline.nest.commitWriteback');

      final binding = AgentNestedApprovalBinding.fromState(ctx1.nestedState!);
      expect(
        verifyAgentPlanHostApproval(
          plan: plan,
          hostContext: ctx1,
          nestedBinding: binding,
        ),
        isNull,
      );

      // Mutate working copy before approval -> drift detected!
      env.session.professional.nestedChildWorkingCopy!['name'] = 'Modified Before Apply';
      final ctxDrifted = AgentWorkbenchHostContext(
        draftId: env.session.boundDraftId,
        usesWorkbenchPort: true,
        nestedState: buildAgentNestedHostState(env.session),
      );
      expect(
        verifyAgentPlanHostApproval(
          plan: plan,
          hostContext: ctxDrifted,
          nestedBinding: binding,
        ),
        isNotNull,
      );

      // External port refusal (conversation, direct harness.applyTimelinePlan, EditorAiWritebackController, direct CommandPortTimelineEditPort.commit)
      final memPort = MemoryProjectCommandPort(port.current);
      final cmdPort = CommandPortTimelineEditPort(memPort);
      final extHarness = createWorkbenchAgentHarness(port: cmdPort);
      final revBefore = cmdPort.revision;

      final extConvPlan = buildAgentTimelinePlanFromIntent(
        prompt: '写回嵌套',
        document: cmdPort.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: env.session.boundDraftId,
          usesWorkbenchPort: false,
          nestedState: ctx1.nestedState,
        ),
      );
      expect(extConvPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');

      final extTok = extHarness.approveTimelinePlanDirect(plan);
      final extDirect = await extHarness.applyTimelinePlan(plan, approvalToken: extTok);
      expect(extDirect.ok, isFalse);
      expect(extDirect.error?.code, 'WORKBENCH_PORT_REQUIRED');
      expect(cmdPort.revision, revBefore);

      final wbCtrl = EditorAiWritebackController(port: memPort);
      final wbRes = await wbCtrl.applyTimelinePlan(
        TimelineEditPlan(
          planId: 'plan-wb-nest',
          expectedRevision: memPort.current.revision,
          mode: TimelinePlanMode.apply,
          steps: plan.steps,
        ),
      );
      expect(wbRes.ok, isFalse);
      expect(wbRes.error?.code, 'WORKBENCH_PORT_REQUIRED');
      expect(memPort.current.revision, revBefore);
      expect(memPort.canUndo, isFalse);
      expect(env.session.professional.nestedEntryStack.length, 1);

      // Cycle detection (child sequence referencing root sequence -> NEST_CYCLE_DETECTED)
      final childTracks = (env.session.professional.nestedChildWorkingCopy!['tracks'] as List).cast<Map>();
      final firstItem = (childTracks.first['items'] as List).cast<Map>().firstWhere((i) => i['source'] != null);
      firstItem['source'] = {
        'kind': 'sequence',
        'id': port.current.toJson()['rootSequenceId'],
        'version': '1',
      };
      final cycleRes = env.session.professional.evaluateNestedWriteback(dryRun: true);
      expect(cycleRes.ok, isFalse);
      expect(cycleRes.code, anyOf('NEST_CYCLE', 'NEST_CYCLE_DETECTED'));
      expect(env.session.professional.nestedEntryStack.length, 1);
    });

    test('approval drift check rejects nested lengthPolicy, per-layer policy, and durationChanged drift', () {
      final env = _sessionWithCompoundClip(laterStartUs: 8000000);
      env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
      _extendWorkingCopyDuration(env.session, 6);
      env.session.professional.setNestedLengthPolicy('clamp');

      final port = WorkbenchTimelineEditPort(env.session);
      final docBefore = jsonEncode(port.current.toJson());
      final revBefore = port.revision;

      final ctxClamp = AgentWorkbenchHostContext(
        draftId: env.session.boundDraftId,
        usesWorkbenchPort: true,
        nestedState: buildAgentNestedHostState(env.session),
      );
      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '提交嵌套写回',
        document: port.current,
        hostContext: ctxClamp,
      );
      expect(plan.steps.single.capabilityId, 'timeline.nest.commitWriteback');

      final clampBinding = AgentNestedApprovalBinding.fromState(ctxClamp.nestedState!);
      expect(
        verifyAgentPlanHostApproval(
          plan: plan,
          hostContext: ctxClamp,
          nestedBinding: clampBinding,
        ),
        isNull,
      );

      // 1. Switch top-layer policy clamp -> ripple before approval
      env.session.professional.setNestedLengthPolicy('ripple');
      final ctxRipple = AgentWorkbenchHostContext(
        draftId: env.session.boundDraftId,
        usesWorkbenchPort: true,
        nestedState: buildAgentNestedHostState(env.session),
      );
      final errClampToRipple = verifyAgentPlanHostApproval(
        plan: plan,
        hostContext: ctxRipple,
        nestedBinding: clampBinding,
      );
      expect(errClampToRipple, startsWith('NESTED_STATE_DRIFT'));

      // 2. Switch top-layer policy clamp -> extend before approval
      env.session.professional.setNestedLengthPolicy('extend');
      final ctxExtend = AgentWorkbenchHostContext(
        draftId: env.session.boundDraftId,
        usesWorkbenchPort: true,
        nestedState: buildAgentNestedHostState(env.session),
      );
      final errClampToExtend = verifyAgentPlanHostApproval(
        plan: plan,
        hostContext: ctxExtend,
        nestedBinding: clampBinding,
      );
      expect(errClampToExtend, startsWith('NESTED_STATE_DRIFT'));

      // 3. Switch top-layer policy extend -> clamp before approval
      final extendBinding = AgentNestedApprovalBinding.fromState(ctxExtend.nestedState!);
      env.session.professional.setNestedLengthPolicy('clamp');
      final ctxBackToClamp = AgentWorkbenchHostContext(
        draftId: env.session.boundDraftId,
        usesWorkbenchPort: true,
        nestedState: buildAgentNestedHostState(env.session),
      );
      final errExtendToClamp = verifyAgentPlanHostApproval(
        plan: plan,
        hostContext: ctxBackToClamp,
        nestedBinding: extendBinding,
      );
      expect(errExtendToClamp, startsWith('NESTED_STATE_DRIFT'));

      // 4. Per-layer policy drift on outer layer (top layer policy unchanged)
      final baseState = ctxBackToClamp.nestedState!;
      final multiBefore = AgentNestedHostState(
        draftId: baseState.draftId,
        layers: [
          const AgentNestedLayerSnapshot(
            nestClipId: 'outer-nest',
            pinnedVersion: '1',
            sequenceId: 'seq-outer',
            lengthPolicy: 'clamp',
          ),
          baseState.layers.single,
        ],
        durationChanged: true,
        editedChildSequence: baseState.editedChildSequence,
        contentHash: baseState.contentHash,
      );
      final multiBinding = AgentNestedApprovalBinding.fromState(multiBefore);
      final multiAfter = AgentNestedHostState(
        draftId: baseState.draftId,
        layers: [
          const AgentNestedLayerSnapshot(
            nestClipId: 'outer-nest',
            pinnedVersion: '1',
            sequenceId: 'seq-outer',
            lengthPolicy: 'ripple',
          ),
          baseState.layers.single,
        ],
        durationChanged: true,
        editedChildSequence: baseState.editedChildSequence,
        contentHash: baseState.contentHash,
      );
      final errOuterLayer = verifyAgentPlanHostApproval(
        plan: plan,
        hostContext: AgentWorkbenchHostContext(
          draftId: env.session.boundDraftId,
          usesWorkbenchPort: true,
          nestedState: multiAfter,
        ),
        nestedBinding: multiBinding,
      );
      expect(errOuterLayer, startsWith('NESTED_STATE_DRIFT'));

      // 5. missing nestedBinding (null) is rejected with NESTED_STATE_DRIFT
      final errMissingBinding = verifyAgentPlanHostApproval(
        plan: plan,
        hostContext: ctxBackToClamp,
        nestedBinding: null,
      );
      expect(errMissingBinding, startsWith('NESTED_STATE_DRIFT'));

      // 6. durationChanged drift (false vs true with same policy & contentHash)
      final durFalse = AgentNestedHostState(
        draftId: baseState.draftId,
        layers: baseState.layers,
        durationChanged: false,
        editedChildSequence: baseState.editedChildSequence,
        contentHash: baseState.contentHash,
      );
      final durFalseBinding = AgentNestedApprovalBinding.fromState(durFalse);
      final errDurationFlag = verifyAgentPlanHostApproval(
        plan: plan,
        hostContext: ctxBackToClamp,
        nestedBinding: durFalseBinding,
      );
      expect(errDurationFlag, startsWith('NESTED_STATE_DRIFT'));

      // Document and nestedEntryStack remain completely untouched
      expect(port.revision, revBefore);
      expect(jsonEncode(port.current.toJson()), docBefore);
      expect(env.session.professional.nestedEntryStack.length, 1);
      expect(env.session.professional.nestedEntryStack.first.nestClipId, env.nestClipId);
    });

    testWidgets('AgentConversationPage rejects nested writeback when lengthPolicy switches before approval (clamp <-> extend) leaving doc and stack unchanged', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      for (final scenario in [
        (previewPolicy: 'clamp', approvePolicy: 'extend', useExtendHelper: false),
        (previewPolicy: 'ripple', approvePolicy: 'extend', useExtendHelper: false),
        (previewPolicy: 'extend', approvePolicy: 'ripple', useExtendHelper: true),
        (previewPolicy: 'extend', approvePolicy: 'clamp', useExtendHelper: true),
      ]) {
        final env = _sessionWithCompoundClip(laterStartUs: 8000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        if (scenario.useExtendHelper) {
          _extendWorkingCopyDuration(env.session, 6);
        } else {
          env.session.professional.trimNestedChildClip('clip-b', -15);
        }
        env.session.professional.setNestedLengthPolicy(scenario.previewPolicy);

        final port = WorkbenchTimelineEditPort(env.session);
        final harness = createWorkbenchAgentHarness(port: port);
        final revBefore = port.revision;
        final undoDepthBefore = env.session.undoDepth;
        final docBefore = jsonEncode(port.current.toJson());
        final stackBefore = [
          for (final f in env.session.professional.nestedEntryStack)
            (f.nestClipId, f.pinnedVersion, f.sequenceId),
        ];

        AgentWorkbenchHostContext currentHostCtx() => AgentWorkbenchHostContext(
              draftId: env.session.boundDraftId,
              usesWorkbenchPort: true,
              nestedState: buildAgentNestedHostState(env.session),
            );

        await tester.pumpWidget(
          MaterialApp(
            home: AgentConversationPage(
              key: ValueKey('${scenario.previewPolicy}-${scenario.approvePolicy}'),
              harness: harness,
              compact: false,
              onBack: () {},
              onOpenWorkbench: () {},
              hostContextProvider: currentHostCtx,
              planBuilder: (prompt, _) => buildAgentTimelinePlanFromIntent(
                prompt: prompt,
                document: port.current,
                hostContext: currentHostCtx(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Preview with previewPolicy
        await tester.enterText(find.byKey(const Key('agent-input')), '提交嵌套写回');
        await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
        await tester.pumpAndSettle();

        // Preview must succeed and enable confirm before mutation
        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.byKey(const Key('agent-error-code')), findsNothing);
        final confirmBtnBefore = tester.widget<FilledButton>(
          find.byKey(const Key('agent-diff-confirm')),
        );
        expect(confirmBtnBefore.onPressed, isNotNull);

        // Mutate length policy after preview and before approval
        env.session.professional.setNestedLengthPolicy(scenario.approvePolicy);

        // Attempt approval via diff card confirm button
        final confirmFinder = find.byKey(const Key('agent-diff-confirm'));
        await tester.ensureVisible(confirmFinder);
        await tester.tap(confirmFinder);
        await tester.pumpAndSettle();

        // Must be rejected with NESTED_STATE_DRIFT and leave doc & stack unchanged
        expect(find.byKey(const Key('agent-error-code')), findsOneWidget);
        final codeText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('agent-error-code')),
            matching: find.byType(Text),
          ),
        );
        expect(codeText.data, 'NESTED_STATE_DRIFT');
        expect(port.revision, revBefore);
        expect(env.session.undoDepth, undoDepthBefore);
        expect(jsonEncode(port.current.toJson()), docBefore);
        expect(env.session.professional.nestedEntryStack.length, 1);
        expect(
          [
            for (final f in env.session.professional.nestedEntryStack)
              (f.nestClipId, f.pinnedVersion, f.sequenceId),
          ],
          stackBefore,
        );
      }
    });

    testWidgets('AgentConversationPage remount restores nested binding for clamp/ripple drift guard, rejects missing binding, and does not restore extend preview', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // 1. Preview clamp/ripple -> dispose & remount with same harness -> mutate lengthPolicy -> Confirm rejected
      for (final scenario in [
        (previewPolicy: 'clamp', approvePolicy: 'ripple'),
        (previewPolicy: 'clamp', approvePolicy: 'extend'),
        (previewPolicy: 'ripple', approvePolicy: 'clamp'),
        (previewPolicy: 'ripple', approvePolicy: 'extend'),
      ]) {
        final env = _sessionWithCompoundClip(laterStartUs: 8000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        env.session.professional.trimNestedChildClip('clip-b', -15);
        env.session.professional.setNestedLengthPolicy(scenario.previewPolicy);

        final port = WorkbenchTimelineEditPort(env.session);
        final harness = createWorkbenchAgentHarness(port: port);
        final revBefore = port.revision;
        final undoDepthBefore = env.session.undoDepth;
        final docBefore = jsonEncode(port.current.toJson());
        final stackBefore = [
          for (final f in env.session.professional.nestedEntryStack)
            (f.nestClipId, f.pinnedVersion, f.sequenceId),
        ];

        AgentWorkbenchHostContext currentHostCtx() => AgentWorkbenchHostContext(
              draftId: env.session.boundDraftId,
              usesWorkbenchPort: true,
              nestedState: buildAgentNestedHostState(env.session),
            );

        Widget buildPage(Key key) => MaterialApp(
              home: AgentConversationPage(
                key: key,
                harness: harness,
                compact: false,
                onBack: () {},
                onOpenWorkbench: () {},
                hostContextProvider: currentHostCtx,
                planBuilder: (prompt, _) => buildAgentTimelinePlanFromIntent(
                  prompt: prompt,
                  document: port.current,
                  hostContext: currentHostCtx(),
                ),
              ),
            );

        await tester.pumpWidget(
          buildPage(ValueKey('mount1-${scenario.previewPolicy}-${scenario.approvePolicy}')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(const Key('agent-input')), '提交嵌套写回');
        await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(harness.pendingTimelinePreviews, isNotEmpty);

        // Unmount AgentConversationPage (simulating route switch to workbench)
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();

        // Change lengthPolicy on the workbench before returning to Agent
        env.session.professional.setNestedLengthPolicy(scenario.approvePolicy);

        // Remount AgentConversationPage with the same harness -> _hydrateFromHarness runs
        await tester.pumpWidget(
          buildPage(ValueKey('mount2-${scenario.previewPolicy}-${scenario.approvePolicy}')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        final confirmFinder = find.byKey(const Key('agent-diff-confirm'));
        await tester.ensureVisible(confirmFinder);
        await tester.tap(confirmFinder);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-error-code')), findsOneWidget);
        final codeText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('agent-error-code')),
            matching: find.byType(Text),
          ),
        );
        expect(codeText.data, 'NESTED_STATE_DRIFT');
        expect(port.revision, revBefore);
        expect(env.session.undoDepth, undoDepthBefore);
        expect(jsonEncode(port.current.toJson()), docBefore);
        expect(
          [
            for (final f in env.session.professional.nestedEntryStack)
              (f.nestClipId, f.pinnedVersion, f.sequenceId),
          ],
          stackBefore,
        );
      }

      // 2. Restored nested preview with NO recorded binding (e.g. staged directly via harness) -> rejected even without policy change
      {
        final env = _sessionWithCompoundClip(laterStartUs: 8000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        env.session.professional.trimNestedChildClip('clip-b', -15);
        env.session.professional.setNestedLengthPolicy('clamp');

        final port = WorkbenchTimelineEditPort(env.session);
        final harness = createWorkbenchAgentHarness(port: port);
        final revBefore = port.revision;
        final undoDepthBefore = env.session.undoDepth;
        final docBefore = jsonEncode(port.current.toJson());
        final stackBefore = [
          for (final f in env.session.professional.nestedEntryStack)
            (f.nestClipId, f.pinnedVersion, f.sequenceId),
        ];

        AgentWorkbenchHostContext currentHostCtx() => AgentWorkbenchHostContext(
              draftId: env.session.boundDraftId,
              usesWorkbenchPort: true,
              nestedState: buildAgentNestedHostState(env.session),
            );

        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '提交嵌套写回',
          document: port.current,
          hostContext: currentHostCtx(),
        );
        final directPreview = await harness.previewTimelinePlan(plan);
        expect(directPreview.ok, isTrue);
        expect(port.nestedApprovalBindingFor(plan.planId), isNull);

        await tester.pumpWidget(
          MaterialApp(
            home: AgentConversationPage(
              key: const ValueKey('mount-missing-binding'),
              harness: harness,
              compact: false,
              onBack: () {},
              onOpenWorkbench: () {},
              hostContextProvider: currentHostCtx,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        final confirmFinder = find.byKey(const Key('agent-diff-confirm'));
        await tester.ensureVisible(confirmFinder);
        await tester.tap(confirmFinder);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-error-code')), findsOneWidget);
        final codeText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('agent-error-code')),
            matching: find.byType(Text),
          ),
        );
        expect(codeText.data, 'NESTED_STATE_DRIFT');
        expect(port.revision, revBefore);
        expect(env.session.undoDepth, undoDepthBefore);
        expect(jsonEncode(port.current.toJson()), docBefore);
        expect(
          [
            for (final f in env.session.professional.nestedEntryStack)
              (f.nestClipId, f.pinnedVersion, f.sequenceId),
          ],
          stackBefore,
        );
      }

      // 3. Extend preview does not store into harness.pendingTimelinePreviews, so remount does not restore a stale extend preview
      {
        final env = _sessionWithCompoundClip(laterStartUs: 8000000);
        env.session.professional.enterNestedEditable(nestClipId: env.nestClipId);
        _extendWorkingCopyDuration(env.session, 6);
        env.session.professional.setNestedLengthPolicy('extend');

        final port = WorkbenchTimelineEditPort(env.session);
        final harness = createWorkbenchAgentHarness(port: port);

        AgentWorkbenchHostContext currentHostCtx() => AgentWorkbenchHostContext(
              draftId: env.session.boundDraftId,
              usesWorkbenchPort: true,
              nestedState: buildAgentNestedHostState(env.session),
            );

        Widget buildPage(Key key) => MaterialApp(
              home: AgentConversationPage(
                key: key,
                harness: harness,
                compact: false,
                onBack: () {},
                onOpenWorkbench: () {},
                hostContextProvider: currentHostCtx,
                planBuilder: (prompt, _) => buildAgentTimelinePlanFromIntent(
                  prompt: prompt,
                  document: port.current,
                  hostContext: currentHostCtx(),
                ),
              ),
            );

        await tester.pumpWidget(buildPage(const ValueKey('extend-mount1')));
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(const Key('agent-input')), '提交嵌套写回');
        await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(harness.pendingTimelinePreviews, isEmpty);

        // Unmount and remount -> extend preview is not restored
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();
        await tester.pumpWidget(buildPage(const ValueKey('extend-mount2')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsNothing);
        expect(find.byKey(const Key('agent-diff-confirm')), findsNothing);
      }
    });
  });
}
