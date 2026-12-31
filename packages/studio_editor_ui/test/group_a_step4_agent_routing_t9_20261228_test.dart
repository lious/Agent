import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/command_port_timeline_edit_port.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

DesktopWorkbenchSession _newSession() {
  final session = DesktopWorkbenchSession();
  return session;
}

String _firstCap(TimelineEditPlan plan) => plan.steps.first.capabilityId;
Map<String, Object?> _firstArgs(TimelineEditPlan plan) => plan.steps.first.args;

void main() {
  group('T9.1 Read-only queries (inspect, clip, capabilities) and inline rendering', () {
    test('inspect includes playhead and selection via viewStateProvider without mutating revision or undo', () async {
      final session = _newSession();
      session.scrubTo(2000000);
      final firstClip = session.clips.first;
      session.selectClip(firstClip.id);

      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(
        port: port,
        viewStateProvider: () => TimelineViewState(
          playhead: Q(BigInt.from(session.playheadUs), BigInt.from(1000000)),
          selectedClipIds: [for (final c in session.selected) c.id],
        ),
      );

      final beforeRev = port.revision;
      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '查看时间线全貌',
        document: port.current,
        playhead: Q(BigInt.from(session.playheadUs), BigInt.from(1000000)),
        selectedClipIds: [for (final c in session.selected) c.id],
      );
      expect(_firstCap(plan), 'timeline.query.inspect');
      expect(isReadOnlyTimelinePlan(plan), isTrue);

      final res = await harness.previewTimelinePlan(plan);
      expect(res.ok, isTrue);
      expect(res.noDocumentChange, isTrue);
      expect(port.revision, beforeRev);
      expect(session.canUndo, isFalse);

      final data = res.steps.first.data!;
      expect(data['playhead'], Q.of(2).toJson());
      final selection = data['selection'] as Map<String, Object?>;
      expect(selection['clipIds'], contains(firstClip.id));
    });

    test('clip query uses single selection or explicit id, refuses guess on empty or multi-selection', () async {
      final session = _newSession();
      final port = WorkbenchTimelineEditPort(session);
      final doc = port.current;
      final clips = session.clips;
      expect(clips.length, greaterThanOrEqualTo(2));

      // Empty selection -> refuse guess
      final emptyPlan = buildAgentTimelinePlanFromIntent(
        prompt: '查询当前片段详情',
        document: doc,
        selectedClipIds: const [],
      );
      expect(_firstCap(emptyPlan), 'timeline.intent.unrecognized');

      // Multi-selection -> refuse guess
      final multiPlan = buildAgentTimelinePlanFromIntent(
        prompt: '查询片段详情',
        document: doc,
        selectedClipIds: [clips[0].id, clips[1].id],
      );
      expect(_firstCap(multiPlan), 'timeline.intent.unrecognized');

      // Single selection -> routes to timeline.query.clip
      final singlePlan = buildAgentTimelinePlanFromIntent(
        prompt: '查看选中片段详情',
        document: doc,
        selectedClipIds: [clips[0].id],
      );
      expect(_firstCap(singlePlan), 'timeline.query.clip');
      expect(_firstArgs(singlePlan)['clipId'], clips[0].id);

      // Explicit clip id -> routes to timeline.query.clip
      final explicitPlan = buildAgentTimelinePlanFromIntent(
        prompt: '查询片段 ${clips[1].id} 详情',
        document: doc,
        selectedClipIds: const [],
      );
      expect(_firstCap(explicitPlan), 'timeline.query.clip');
      expect(_firstArgs(explicitPlan)['clipId'], clips[1].id);
    });

    test('capabilities query classifies four states: 已接对话 / 仅目录注册 / 豁免 / 关闭', () async {
      final session = _newSession();
      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '查看能力目录',
        document: port.current,
      );
      expect(_firstCap(plan), 'timeline.query.capabilities');
      expect(_firstArgs(plan)['includeUnsupported'], isTrue);

      final res = await harness.previewTimelinePlan(plan);
      expect(res.ok, isTrue);
      final caps = (res.steps.first.data!['capabilities'] as List)
          .cast<Map<String, Object?>>();

      AgentCapabilityDisplayState stateOf(String id) {
        final found = caps.firstWhere((c) => c['capabilityId'] == id);
        return classifyAgentTimelineCapability(found);
      }

      expect(stateOf('timeline.query.inspect'), AgentCapabilityDisplayState.conversationWired);
      expect(stateOf('timeline.track.setVisualMuteSolo'), AgentCapabilityDisplayState.conversationWired);
      expect(stateOf('timeline.audio.appendAsset'), AgentCapabilityDisplayState.conversationWired);
      expect(stateOf('timeline.asset.appendVideo'), AgentCapabilityDisplayState.exempt);
      expect(stateOf('timeline.asset.attachPreviewProxies'), AgentCapabilityDisplayState.exempt);
      expect(stateOf('timeline.asset.discardPreviewProxies'), AgentCapabilityDisplayState.exempt);
      expect(stateOf('timeline.caption.explicitSourceCrop'), AgentCapabilityDisplayState.closed);
    });

    testWidgets('AgentConversationPage renders read-only query inline (desktop & compact), disables confirm, clears pending, writes no history', (tester) async {
      for (final compact in [false, true]) {
        tester.view.physicalSize = compact ? const Size(420, 900) : const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final session = _newSession();
        final port = WorkbenchTimelineEditPort(session);
        final harness = createWorkbenchAgentHarness(
          port: port,
          viewStateProvider: () => TimelineViewState(
            playhead: Q(BigInt.from(session.playheadUs), BigInt.from(1000000)),
            selectedClipIds: [for (final c in session.selected) c.id],
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: AgentConversationPage(
              harness: harness,
              compact: compact,
              onBack: () {},
              onOpenWorkbench: () {},
              planBuilder: (prompt, _) => buildAgentTimelinePlanFromIntent(
                prompt: prompt,
                document: port.current,
                playhead: Q(BigInt.from(session.playheadUs), BigInt.from(1000000)),
                selectedClipIds: [for (final c in session.selected) c.id],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(const Key('agent-input')), '查看能力目录');
        await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-readonly-query-result')), findsOneWidget);
        expect(harness.pendingTimelinePlans, isEmpty);
        expect(harness.pendingTimelinePreviews, isEmpty);

        final confirmBtn = tester.widget<FilledButton>(
          find.byKey(const Key('agent-diff-confirm')),
        );
        expect(confirmBtn.onPressed, isNull);
        final shellConfirmBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('shell-agent-confirm')),
        );
        expect(shellConfirmBtn.onPressed, isNull);
        expect(session.canUndo, isFalse);
      }
    });
  });

  group('T9.2 timeline.track.setVisualMuteSolo routing, validation and 1-step undo/redo', () {
    test('video & caption tracks support mute/unmute/solo/unsolo with single optional field and 1-step undo/redo', () async {
      final session = _newSession();
      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);

      // Mute main video track
      final mutePlan = buildAgentTimelinePlanFromIntent(
        prompt: '主视频轨静音',
        document: port.current,
      );
      expect(_firstCap(mutePlan), 'timeline.track.setVisualMuteSolo');
      expect(_firstArgs(mutePlan)['muted'], isTrue);
      expect(_firstArgs(mutePlan).containsKey('solo'), isFalse);

      final preview = await harness.previewTimelinePlan(mutePlan);
      expect(preview.ok, isTrue);
      final token = harness.approveTimelinePlan(mutePlan.planId);
      final applied = await harness.applyTimelinePlan(mutePlan, approvalToken: token);
      expect(applied.ok, isTrue);

      final videoTrackId = _firstArgs(mutePlan)['trackId'] as String;
      expect(session.tracks.firstWhere((t) => t.id == videoTrackId).muted, isTrue);
      expect(session.canUndo, isTrue);

      // 1-step undo restores muted=false
      final undoRes = await harness.undoTimeline();
      expect(undoRes.revision, greaterThan(applied.baseRevision));
      expect(session.tracks.firstWhere((t) => t.id == videoTrackId).muted, isFalse);

      // Redo restores muted=true
      session.redo();
      expect(session.tracks.firstWhere((t) => t.id == videoTrackId).muted, isTrue);

      // Add a caption via SetCaption so the projected document has a real caption track
      final capPlan = buildAgentTimelinePlanFromIntent(
        prompt: '添加字幕：T9 字幕',
        document: port.current,
      );
      final capTok = harness.approveTimelinePlanDirect(capPlan);
      final capRes = await harness.applyTimelinePlan(capPlan, approvalToken: capTok);
      expect(capRes.ok, isTrue);
      // Caption track solo & English unsolo
      final soloPlan = buildAgentTimelinePlanFromIntent(
        prompt: '字幕轨独奏',
        document: port.current,
      );
      expect(_firstCap(soloPlan), 'timeline.track.setVisualMuteSolo');
      expect(_firstArgs(soloPlan)['solo'], isTrue);
      expect(_firstArgs(soloPlan).containsKey('muted'), isFalse);
      final soloToken = harness.approveTimelinePlanDirect(soloPlan);
      final soloApplied = await harness.applyTimelinePlan(soloPlan, approvalToken: soloToken);
      expect(soloApplied.ok, isTrue);
      final capTrackId = _firstArgs(soloPlan)['trackId'] as String;
      expect(session.tracks.firstWhere((t) => t.id == capTrackId).solo, isTrue);

      final unsoloPlan = buildAgentTimelinePlanFromIntent(
        prompt: 'unsolo caption track',
        document: port.current,
      );
      expect(_firstCap(unsoloPlan), 'timeline.track.setVisualMuteSolo');
      expect(_firstArgs(unsoloPlan)['solo'], isFalse);
      final unsoloToken = harness.approveTimelinePlanDirect(unsoloPlan);
      final unsoloApplied = await harness.applyTimelinePlan(unsoloPlan, approvalToken: unsoloToken);
      expect(unsoloApplied.ok, isTrue);
      expect(session.tracks.firstWhere((t) => t.id == capTrackId).solo, isFalse);
    });

    test('rejects audio track VISUAL_TRACK_REQUIRED, locked track FIELD_LOCKED, omitted muted/solo TOOL_SCHEMA_INVALID, and ambiguous prompts', () async {
      final session = _newSession();
      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);
      final doc = port.current;

      final audioTrack = session.tracks.firstWhere(
        (t) => session.professional.trackKindFor(t.id) == 'audio',
      );
      final videoTrack = session.tracks.firstWhere(
        (t) => session.professional.trackKindFor(t.id) == 'video',
      );

      // 1. Omitted muted and solo -> TOOL_SCHEMA_INVALID
      final missingArgsPlan = TimelineEditPlan(
        planId: 'plan-missing-args',
        expectedRevision: port.revision,
        mode: TimelinePlanMode.dryRun,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.track.setVisualMuteSolo',
            args: {'trackId': videoTrack.id},
          ),
        ],
      );
      final missingRes = await harness.previewTimelinePlan(missingArgsPlan);
      expect(missingRes.ok, isFalse);
      expect(missingRes.error?.code, toolSchemaInvalid);

      // 2. Audio track via catalog -> VISUAL_TRACK_REQUIRED
      final audioPlan = TimelineEditPlan(
        planId: 'plan-audio-visual',
        expectedRevision: port.revision,
        mode: TimelinePlanMode.dryRun,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.track.setVisualMuteSolo',
            args: {'trackId': audioTrack.id, 'muted': true},
          ),
        ],
      );
      final audioRes = await harness.previewTimelinePlan(audioPlan);
      expect(audioRes.ok, isFalse);
      expect(audioRes.error?.code, 'VISUAL_TRACK_REQUIRED');

      // 2b. Audio track directly via WorkbenchTimelineEditPort.commit -> VISUAL_TRACK_REQUIRED before setTrackMuteSolo
      await expectLater(
        () => port.commit(
          SetVisualTrackMuteSolo(audioTrack.id, muted: true, solo: false),
          expectedRevision: port.revision,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'VISUAL_TRACK_REQUIRED')),
      );
      expect(session.tracks.firstWhere((t) => t.id == audioTrack.id).muted, isFalse);

      // 3. Locked video track -> FIELD_LOCKED
      final lockOutcome = session.professional.applyDocumentEditOperation(
        SetTrackState(videoTrack.id, locked: true),
        okMessage: 'lock',
      );
      expect(lockOutcome.ok, isTrue);
      expect(session.tracks.firstWhere((t) => t.id == videoTrack.id).locked, isTrue);
      final lockedPlan = TimelineEditPlan(
        planId: 'plan-locked-visual',
        expectedRevision: port.revision,
        mode: TimelinePlanMode.dryRun,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.track.setVisualMuteSolo',
            args: {'trackId': videoTrack.id, 'muted': true},
          ),
        ],
      );
      final lockedRes = await harness.previewTimelinePlan(lockedPlan);
      expect(lockedRes.ok, isFalse);
      expect(lockedRes.error?.code, 'FIELD_LOCKED');

      // 4. Conflicting / ambiguous prompt -> unrecognized
      final conflictPlan = buildAgentTimelinePlanFromIntent(
        prompt: '主视频轨静音又取消静音',
        document: doc,
      );
      expect(_firstCap(conflictPlan), 'timeline.intent.unrecognized');
    });
  });

  group('T9.3 Dual-port PANEL_SESSION_ACTIVE and external port WORKBENCH_PORT_REQUIRED', () {
    test('WorkbenchTimelineEditPort blocks commit, undo, redo when hasActivePanelSession is true', () async {
      final session = _newSession();
      final port = WorkbenchTimelineEditPort(session);
      final revBefore = port.revision;

      session.beginPanelSession(label: 'color');
      expect(session.hasActivePanelSession, isTrue);

      await expectLater(
        () => port.commit(
          const RenameProject('Should Fail'),
          expectedRevision: port.revision,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE')),
      );
      await expectLater(
        () => port.undo(expectedRevision: port.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE')),
      );
      await expectLater(
        () => port.redo(expectedRevision: port.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE')),
      );
      expect(port.revision, revBefore);
    });

    test('CommandPortTimelineEditPort blocks PANEL_SESSION_ACTIVE first, then rejects PasteClips and CommitNestedWriteback (single & compound) with WORKBENCH_PORT_REQUIRED', () async {
      final session = _newSession();
      final memPort = MemoryProjectCommandPort(WorkbenchTimelineEditPort(session).current);
      var panelActive = true;
      final cmdPort = CommandPortTimelineEditPort(
        memPort,
        isPanelSessionActive: () => panelActive,
      );
      final revBefore = cmdPort.revision;

      final firstClipId = session.clips.first.id;
      final dummyPayload = buildClipboard(memPort.current, [firstClipId]);
      final pasteOp = PasteClips(dummyPayload, at: Q.of(0));
      final nestOp = CommitNestedWriteback(
        entryPath: const [NestPathStep(nestClipId: 'clip-nest-1', pinnedVersion: '1')],
        editedChildSequence: const {'id': 'seq-child-1'},
        layerPolicies: const [NestLayerPolicy(nestClipId: 'clip-nest-1')],
      );

      // PANEL_SESSION_ACTIVE checked FIRST even for PasteClips / CommitNestedWriteback
      await expectLater(
        () => cmdPort.commit(pasteOp, expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE')),
      );
      await expectLater(
        () => cmdPort.commit(nestOp, expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE')),
      );
      await expectLater(
        () => cmdPort.undo(expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE')),
      );
      await expectLater(
        () => cmdPort.redo(expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE')),
      );
      expect(cmdPort.revision, revBefore);

      // Once panel session is inactive, WORKBENCH_PORT_REQUIRED rejects single & compound PasteClips / CommitNestedWriteback
      panelActive = false;
      await expectLater(
        () => cmdPort.commit(pasteOp, expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'WORKBENCH_PORT_REQUIRED')),
      );
      await expectLater(
        () => cmdPort.commit(nestOp, expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'WORKBENCH_PORT_REQUIRED')),
      );

      final compoundPaste = CompoundEditOperation([
        const RenameProject('Prefix Op Should Not Commit'),
        pasteOp,
      ]);
      await expectLater(
        () => cmdPort.commit(compoundPaste, expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'WORKBENCH_PORT_REQUIRED')),
      );

      final compoundNest = CompoundEditOperation([
        const RenameProject('Prefix Op Should Not Commit'),
        nestOp,
      ]);
      await expectLater(
        () => cmdPort.commit(compoundNest, expectedRevision: cmdPort.revision),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'WORKBENCH_PORT_REQUIRED')),
      );

      // External project completely untouched
      expect(cmdPort.revision, revBefore);
      expect(memPort.canUndo, isFalse);

      // Non-workbench ops still succeed
      final renamed = await cmdPort.commit(
        const RenameProject('Allowed External Rename'),
        expectedRevision: cmdPort.revision,
      );
      expect(renamed.title, 'Allowed External Rename');
    });
  });

  group('T9.4 Controlled-import exemptions, closed explicitSourceCrop, and unwired appendAsset', () {
    test('exempt capabilities stay CONTROLLED_IMPORT_REQUIRED and appendAsset stays unwired', () async {
      final session = _newSession();
      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);

      for (final capId in const [
        'timeline.asset.appendVideo',
        'timeline.asset.attachPreviewProxies',
        'timeline.asset.discardPreviewProxies',
      ]) {
        final res = await harness.previewTimelinePlan(
          TimelineEditPlan(
            planId: 'plan-$capId',
            expectedRevision: port.revision,
            mode: TimelinePlanMode.dryRun,
            steps: [
              TimelinePlanStep(stepId: 's1', capabilityId: capId, args: const {}),
            ],
          ),
        );
        expect(res.ok, isFalse);
        expect(res.error?.code, 'CONTROLLED_IMPORT_REQUIRED');
      }

      // Conversation prompt for audio appendAsset without host context still refuses safely
      final audioAppendPlan = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材到时间线',
        document: port.current,
      );
      expect(_firstCap(audioAppendPlan), isNot('timeline.audio.appendAsset'));
      expect(audioAppendPlan.label, contains('WORKBENCH_PORT_REQUIRED'));

      // explicitSourceCrop stays closed in conversation
      final cropPlan = buildAgentTimelinePlanFromIntent(
        prompt: '设置字幕显式源裁剪 explicitSourceCrop',
        document: port.current,
      );
      expect(_firstCap(cropPlan), isNot('timeline.caption.explicitSourceCrop'));
    });
  });
}
