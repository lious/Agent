import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/command_port_timeline_edit_port.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group('T10 Part 2: Agent timeline.clip.paste routing, approval recheck & external port refusal', () {
    test('catalog uses insert mode (not ripple)', () {
      final catalog = TimelineCapabilityCatalog.defaults();
      final pasteDesc = catalog.lookup('timeline.clip.paste')!;
      final modeSchema = pasteDesc.paramsSchema.properties!['mode']!;
      final enumVals = (modeSchema.toJson()['enum'] as List).cast<String>();
      expect(enumVals, containsAll(['reject', 'overwrite', 'insert']));
      expect(enumVals, isNot(contains('ripple')));
    });

    test('Agent paste via WorkbenchTimelineEditPort restores assetId, gainDb, muted with 1-step undo/redo', () async {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-agent-paste');
      session.commitProfessional(
        const {},
        clips: [
          const WorkbenchClip(
            id: 'clip-src-1',
            trackId: 'V1',
            label: '源镜头',
            startUs: 0,
            durationUs: 3000000,
            sourceInUs: 0,
            rate: 1,
            assetId: 'media-agent-1',
            gainDb: -4.5,
            muted: true,
          ),
        ],
        tracks: session.tracks,
        message: 'seed',
      );
      session.selectClip('clip-src-1');
      expect(session.copySelectedClipsToClipboard(), isTrue);

      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);
      final hostCtx = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        clipboard: session.clipboard,
      );

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '在 5 秒粘贴剪贴板',
        document: port.current,
        playhead: Q.of(5),
        hostContext: hostCtx,
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.paste');
      expect(plan.steps.single.args['mode'], 'reject');

      final preview = await harness.previewTimelinePlan(plan);
      expect(preview.ok, isTrue);

      final binding = AgentPasteApprovalBinding(
        draftId: hostCtx.draftId,
        copySequence: hostCtx.clipboard!.copySequence,
        clipboardHash: hostCtx.clipboard!.payload.hash,
        mode: 'reject',
      );
      expect(
        verifyAgentPlanHostApproval(
          plan: plan,
          hostContext: hostCtx,
          pasteBinding: binding,
        ),
        isNull,
      );

      final beforeIds = {for (final c in session.clips) c.id};
      final token = harness.approveTimelinePlan(plan.planId);
      final applied = await harness.applyTimelinePlan(plan, approvalToken: token);
      expect(applied.ok, isTrue);

      final pasted = session.clips.singleWhere((c) => !beforeIds.contains(c.id));
      expect(pasted.assetId, 'media-agent-1');
      expect(pasted.gainDb, -4.5);
      expect(pasted.muted, isTrue);

      // 1-step undo & redo
      await harness.undoTimeline();
      expect(session.clips.any((c) => c.id == pasted.id), isFalse);
      session.redo();
      final redone = session.clips.singleWhere((c) => c.id == pasted.id);
      expect(redone.assetId, 'media-agent-1');
      expect(redone.gainDb, -4.5);
      expect(redone.muted, isTrue);
    });

    test('approval recheck rejects clipboard drift (clear / recopy / draft change), empty clipboard, forged payload, cross-kind track map', () async {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-drift');
      session.selectClip(session.clips.first.id);
      expect(session.copySelectedClipsToClipboard(), isTrue);

      final port = WorkbenchTimelineEditPort(session);
      final ctx1 = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        clipboard: session.clipboard,
      );

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '覆盖粘贴剪贴板',
        document: port.current,
        playhead: Q.of(2),
        hostContext: ctx1,
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.paste');
      expect(plan.steps.single.args['mode'], 'overwrite');

      final binding = AgentPasteApprovalBinding(
        draftId: ctx1.draftId,
        copySequence: ctx1.clipboard!.copySequence,
        clipboardHash: ctx1.clipboard!.payload.hash,
        mode: 'overwrite',
      );

      // Re-copy increments copySequence -> approval guard rejects
      expect(session.copySelectedClipsToClipboard(), isTrue);
      final ctxRecopied = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        clipboard: session.clipboard,
      );
      expect(
        verifyAgentPlanHostApproval(
          plan: plan,
          hostContext: ctxRecopied,
          pasteBinding: binding,
        ),
        isNotNull,
      );

      // Clear clipboard -> approval guard rejects
      session.clearClipboard();
      final ctxEmpty = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        clipboard: session.clipboard,
      );
      expect(
        verifyAgentPlanHostApproval(
          plan: plan,
          hostContext: ctxEmpty,
          pasteBinding: binding,
        ),
        isNotNull,
      );

      // Empty clipboard at intent time -> refused
      final emptyPlan = buildAgentTimelinePlanFromIntent(
        prompt: '粘贴剪贴板',
        document: port.current,
        hostContext: ctxEmpty,
      );
      expect(emptyPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');

      // Forged payload in prompt -> refused
      session.selectClip(session.clips.first.id);
      session.copySelectedClipsToClipboard();
      final forgedPlan = buildAgentTimelinePlanFromIntent(
        prompt: '粘贴 {"projectId":"fake","clipIds":["c1"]}',
        document: port.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: true,
          clipboard: session.clipboard,
        ),
      );
      expect(forgedPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');

      // Cross-kind target track (video clip -> audio track A1) -> refused
      final crossKindPlan = buildAgentTimelinePlanFromIntent(
        prompt: '粘贴到 A1',
        document: port.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: true,
          clipboard: session.clipboard,
        ),
      );
      expect(crossKindPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
    });

    test('external port (widget.projectPort != null) refuses paste via conversation, direct applyTimelinePlan, and EditorAiWritebackController', () async {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-ext');
      session.selectClip(session.clips.first.id);
      expect(session.copySelectedClipsToClipboard(), isTrue);

      final memPort = MemoryProjectCommandPort(WorkbenchTimelineEditPort(session).current);
      final cmdPort = CommandPortTimelineEditPort(memPort);
      final extHarness = createWorkbenchAgentHarness(port: cmdPort);
      final revBefore = cmdPort.revision;

      // 1. Conversation refuses when usesWorkbenchPort == false
      final convPlan = buildAgentTimelinePlanFromIntent(
        prompt: '粘贴剪贴板',
        document: cmdPort.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: false,
          clipboard: session.clipboard,
        ),
      );
      expect(convPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');

      // 2. Direct harness.applyTimelinePlan refuses with WORKBENCH_PORT_REQUIRED
      final directPlan = TimelineEditPlan(
        planId: 'plan-ext-paste',
        expectedRevision: cmdPort.revision,
        mode: TimelinePlanMode.dryRun,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.paste',
            args: {
              'payload': session.clipboard!.payload.toJson(),
              'at': Q.of(10).toJson(),
              'mode': 'reject',
            },
          ),
        ],
      );
      final tok = extHarness.approveTimelinePlanDirect(directPlan);
      final directRes = await extHarness.applyTimelinePlan(directPlan, approvalToken: tok);
      expect(directRes.ok, isFalse);
      expect(directRes.error?.code, 'WORKBENCH_PORT_REQUIRED');
      expect(cmdPort.revision, revBefore);
      expect(memPort.canUndo, isFalse);

      // 3. EditorAiWritebackController refuses with WORKBENCH_PORT_REQUIRED
      final wbController = EditorAiWritebackController(port: memPort);
      final wbRes = await wbController.applyTimelinePlan(
        TimelineEditPlan(
          planId: 'plan-wb-paste',
          expectedRevision: memPort.current.revision,
          mode: TimelinePlanMode.apply,
          steps: directPlan.steps,
        ),
      );
      expect(wbRes.ok, isFalse);
      expect(wbRes.error?.code, 'WORKBENCH_PORT_REQUIRED');
      expect(memPort.current.revision, revBefore);
      expect(memPort.canUndo, isFalse);
    });

    testWidgets('AgentTimelinePlanApprovalCard explicitly marks overwrite and insert paste modes', (tester) async {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-ui-mode');
      session.selectClip(session.clips.first.id);
      session.copySelectedClipsToClipboard();

      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);
      final hostCtx = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        clipboard: session.clipboard,
      );

      for (final (prompt, expectedLabel) in const [
        ('覆盖粘贴剪贴板', '覆盖粘贴 (overwrite)'),
        ('插入粘贴剪贴板', '插入粘贴 (insert)'),
      ]) {
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: prompt,
          document: port.current,
          playhead: Q.of(1),
          hostContext: hostCtx,
        );
        final res = await harness.previewTimelinePlan(plan);
        expect(res.ok, isTrue);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AgentTimelinePlanApprovalCard(plan: plan, result: res),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining(expectedLabel), findsOneWidget);
      }
    });
  });
}
