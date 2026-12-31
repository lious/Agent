import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/workbench_session.dart';

ProjectDocument _buildMarkerFixture({
  List<Map<String, Object?>> markers = const [],
  BigInt? revision,
}) {
  final rev = (revision ?? BigInt.from(10)).toString();
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q0 = Q.of(0).toJson();
  final q1 = Q.of(1).toJson();
  final q4 = Q.of(4).toJson();
  final q8 = Q.of(8).toJson();
  final q12 = Q.of(12).toJson();
  final ns = Namespace('studio', 't1', 'w1');
  final markerIds = <String>[
    for (final m in markers)
      if (m['id'] is String) m['id']! as String,
  ];

  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-group-a2-marker-editing',
    'namespace': ns.toJson(),
    'revision': rev,
    'title': '组 A #2 Agent 时间线标记编辑测试工程',
    'rootSequenceId': 'sequence-main',
    'sequences': [
      {
        'id': 'sequence-main',
        'name': '主时间线',
        'version': '1',
        'canvas': {'width': 1080, 'height': 1920, 'pixelAspect': q1},
        'frameRate': {'n': 30, 'd': 1},
        'sampleRate': 48000,
        'workingColor': 'linear-rec709',
        'outputColor': 'rec709',
        'backgroundRGBA': [0, 0, 0, 1],
        'duration': q12,
        'tracks': [
          {
            'id': 'track-video-main',
            'sequenceId': 'sequence-main',
            'name': '主视频轨',
            'kind': 'video',
            'order': 0,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': true,
            'busId': null,
            'items': [
              {
                'id': 'clip-v1',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '开场镜头',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q0, 'duration': q4},
                'sourceRange': {'start': q0, 'duration': q4},
                'timeMap': {'kind': 'linear', 'rate': q1},
                'enabled': true,
                'lockedFields': <Object?>[],
                'linkGroupId': null,
                'selectionGroupId': null,
                'effectIds': <Object?>[],
                'shotId': null,
                'candidateId': null,
                'provenanceId': null,
              },
              {
                'id': 'clip-v2',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '中段镜头',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q4, 'duration': q8},
                'sourceRange': {'start': q4, 'duration': q8},
                'timeMap': {'kind': 'linear', 'rate': q1},
                'enabled': true,
                'lockedFields': <Object?>[],
                'linkGroupId': null,
                'selectionGroupId': null,
                'effectIds': <Object?>[],
                'shotId': null,
                'candidateId': null,
                'provenanceId': null,
              },
            ],
          },
        ],
        'markerIds': markerIds,
        'masterBusId': 'bus-master',
      },
    ],
    'audioBuses': [
      {
        'id': 'bus-master',
        'name': 'Master',
        'inputBusIds': <Object?>[],
        'gainDb': 0,
        'pan': 0,
        'effectIds': <Object?>[],
        'muted': false,
        'solo': false,
        'outputBusId': null,
      },
    ],
    'blobs': [
      {
        'bytes': '91961',
        'hash': blobHash,
        'mime': 'application/octet-stream',
        'packagePath':
            'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'role': 'original',
      },
    ],
    'rightsRecords': [
      {
        'allowedUses': <Object?>[],
        'assetIds': ['asset-v1'],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'owner',
        'id': 'rights-1',
        'kind': 'license',
        'providerTermsRef': null,
        'statement': 'Test fixture',
        'territories': <Object?>[],
        'verified': false,
      },
    ],
    'assets': [
      {
        'contentFingerprint': blobHash,
        'externalLocator': null,
        'id': 'asset-v1',
        'kind': 'video',
        'name': 'sample.mp4',
        'originalBlobHash': blobHash,
        'proxyRefs': <Object?>[],
        'rightsId': 'rights-1',
        'status': 'ready',
        'version': '1',
        'streams': [
          {
            'channelLayout': null,
            'channels': null,
            'codec': 'h264',
            'color': {
              'alpha': 'none',
              'bitDepth': 8,
              'matrix': 'bt709',
              'primaries': 'bt709',
              'range': 'limited',
              'transfer': 'bt709',
            },
            'duration': q12,
            'height': 1920,
            'id': 'stream-v1',
            'nominalFrameRate': {'d': 1, 'n': 30},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 1080,
          },
        ],
      },
    ],
    'effects': <Object?>[],
    'transitions': <Object?>[],
    'captions': <Object?>[],
    'markers': markers,
    'linkGroups': <Object?>[],
    'selectionGroups': <Object?>[],
    'imageDocuments': <Object?>[],
    'briefs': <Object?>[],
    'scripts': <Object?>[],
    'scenes': <Object?>[],
    'characters': <Object?>[],
    'shots': <Object?>[],
    'generationRecords': <Object?>[],
    'fontRefs': <Object?>[],
    'modelRefs': <Object?>[],
    'retainedSources': <Object?>[],
    'defaultFontRef': null,
    'requiredFeatures': <Object?>[],
    'extensions': <String, Object?>{},
  });
}

Map<String, Object?> _markerJson({
  required String id,
  required String label,
  required Q time,
  Q? duration,
  List<num> colorRGBA = const [1, 0.8, 0.2, 1],
  String anchorKind = 'absolute',
  String? anchorClipId,
  bool ripple = false,
}) {
  return {
    'id': id,
    'sequenceId': 'sequence-main',
    'label': label,
    'colorRGBA': colorRGBA,
    'anchor': {
      'kind': anchorKind,
      'clipId': anchorKind == 'clipLocal' ? anchorClipId : null,
    },
    'time': time.toJson(),
    'duration': (duration ?? Q.of(0)).toJson(),
    'ripple': ripple,
  };
}

List<Map<String, dynamic>> _docMarkers(ProjectDocument doc) =>
    (doc.toJson()['markers'] as List).cast<Map<String, dynamic>>();

TimelineEditPlan _asApply(
  TimelineCapabilityRouter router,
  TimelineEditPlan plan,
  BigInt expectedRevision,
) {
  final base = TimelineEditPlan(
    planId: plan.planId,
    expectedRevision: expectedRevision,
    mode: TimelinePlanMode.apply,
    label: plan.label,
    steps: plan.steps,
  );
  return TimelineEditPlan(
    planId: base.planId,
    expectedRevision: base.expectedRevision,
    mode: TimelinePlanMode.apply,
    label: base.label,
    steps: base.steps,
    approvalToken: router.approvalTokenFor(base),
  );
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(body: child),
  );
}

void main() {
  group('Group A #2: Agent timeline marker editing (T1-T6)', () {
    test('T1: deleting a marker removes it instead of adding a new marker', () async {
      final doc = _buildMarkerFixture(
        markers: [
          _markerJson(
            id: 'm-1',
            label: '开场点',
            time: Q.of(2),
            colorRGBA: const [0.2, 0.5, 1, 1],
          ),
          _markerJson(
            id: 'm-2',
            label: '高潮点',
            time: Q.of(6),
            colorRGBA: const [1, 0, 0, 1],
          ),
        ],
      );
      final port = MemoryTimelineEditPort(doc, supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '删除标记',
        document: port.current,
        playhead: Q.of(2),
      );
      expect(plan.steps, hasLength(1));
      expect(plan.steps.first.capabilityId, 'timeline.marker.set');
      final argMarkers = (plan.steps.first.args['markers'] as List).cast<Map>();
      expect(argMarkers, hasLength(1));
      expect(argMarkers.single['id'], 'm-2');

      final preview = await router.execute(plan);
      expect(preview.ok, isTrue);
      expect(preview.diff!.removed.map((e) => e.entityId), contains('m-1'));

      final applied = await router.execute(
        _asApply(router, plan, port.revision),
      );
      expect(applied.ok, isTrue);
      final after = _docMarkers(port.current);
      expect(after, hasLength(1));
      expect(after.single['id'], 'm-2');
      expect(after.single['colorRGBA'], const [1, 0, 0, 1]);

      // Delete by unique label after colon.
      final byLabelPlan = buildAgentTimelinePlanFromIntent(
        prompt: '移除标记：高潮点',
        document: port.current,
        playhead: Q.of(0),
      );
      expect(byLabelPlan.steps.first.capabilityId, 'timeline.marker.set');
      final applied2 = await router.execute(
        _asApply(router, byLabelPlan, port.revision),
      );
      expect(applied2.ok, isTrue);
      expect(_docMarkers(port.current), isEmpty);
    });

    test(
      'T2: adding a marker preserves existing colorRGBA and clipLocal anchor; nested anchor schema accepted and conflict rejected',
      () async {
        final doc = _buildMarkerFixture(
          markers: [
            _markerJson(
              id: 'm-color',
              label: '蓝点',
              time: Q.of(2),
              colorRGBA: const [0.2, 0.5, 1, 1],
            ),
            _markerJson(
              id: 'm-local',
              label: '片段锚点',
              time: Q.of(1),
              colorRGBA: const [0, 0.7, 0.2, 1],
              anchorKind: 'clipLocal',
              anchorClipId: 'clip-v1',
            ),
          ],
        );
        final port = MemoryTimelineEditPort(doc, supportsCompound: true);
        final router = TimelineCapabilityRouter(
          catalog: TimelineCapabilityCatalog.defaults(),
          port: port,
        );

        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '添加标记：新点',
          document: port.current,
          playhead: Q.of(5),
        );
        expect(plan.steps.first.capabilityId, 'timeline.marker.set');
        final applied = await router.execute(
          _asApply(router, plan, port.revision),
        );
        expect(applied.ok, isTrue);

        final after = _docMarkers(port.current);
        expect(after, hasLength(3));
        final keptColor = after.firstWhere((m) => m['id'] == 'm-color');
        expect(keptColor['colorRGBA'], const [0.2, 0.5, 1, 1]);
        final keptLocal = after.firstWhere((m) => m['id'] == 'm-local');
        expect(keptLocal['colorRGBA'], const [0, 0.7, 0.2, 1]);
        final keptAnchor = keptLocal['anchor'] as Map;
        expect(keptAnchor['kind'], 'clipLocal');
        expect(keptAnchor['clipId'], 'clip-v1');

        final added = after.firstWhere((m) => m['label'] == '新点');
        expect(Q.fromJson(Map<String, dynamic>.from(added['duration'] as Map)), Q.of(0));

        // Direct capability call with document-shaped nested anchor succeeds.
        final nestedPlan = TimelineEditPlan(
          planId: 'plan-nested-anchor',
          expectedRevision: port.revision,
          mode: TimelinePlanMode.dryRun,
          label: 'nested anchor',
          steps: [
            TimelinePlanStep(
              stepId: 's1-marker',
              capabilityId: 'timeline.marker.set',
              args: {
                'markers': [
                  {
                    'id': 'm-nested',
                    'label': '嵌套锚点',
                    'time': Q.of(1).toJson(),
                    'anchor': {'kind': 'clipLocal', 'clipId': 'clip-v1'},
                  },
                ],
              },
            ),
          ],
        );
        final nestedRes = await router.execute(
          _asApply(router, nestedPlan, port.revision),
        );
        expect(nestedRes.ok, isTrue);
        final nestedDocMarker = _docMarkers(port.current).single;
        expect((nestedDocMarker['anchor'] as Map)['kind'], 'clipLocal');
        expect((nestedDocMarker['anchor'] as Map)['clipId'], 'clip-v1');

        // Conflicting flat anchorKind and nested anchor fails with MARKER_ANCHOR_CONFLICT.
        final conflictPlan = TimelineEditPlan(
          planId: 'plan-anchor-conflict',
          expectedRevision: port.revision,
          mode: TimelinePlanMode.dryRun,
          label: 'conflict anchor',
          steps: [
            TimelinePlanStep(
              stepId: 's1-marker',
              capabilityId: 'timeline.marker.set',
              args: {
                'markers': [
                  {
                    'id': 'm-bad',
                    'label': '冲突锚点',
                    'time': Q.of(1).toJson(),
                    'anchorKind': 'absolute',
                    'anchor': {'kind': 'clipLocal', 'clipId': 'clip-v1'},
                  },
                ],
              },
            ),
          ],
        );
        final conflictRes = await router.execute(conflictPlan);
        expect(conflictRes.ok, isFalse);
        expect(conflictRes.error!.code, 'MARKER_ANCHOR_CONFLICT');
      },
    );

    test('T3: rename and move only mutate target field while keeping color and anchor', () async {
      final doc = _buildMarkerFixture(
        markers: [
          _markerJson(
            id: 'm-local',
            label: '旧名字',
            time: Q.of(1),
            colorRGBA: const [0.6, 0.3, 0.9, 1],
            anchorKind: 'clipLocal',
            anchorClipId: 'clip-v1',
          ),
          _markerJson(
            id: 'm-other',
            label: '旁观者',
            time: Q.of(6),
            colorRGBA: const [1, 0.5, 0, 1],
          ),
        ],
      );
      final port = MemoryTimelineEditPort(doc, supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      // Rename by playhead.
      final renamePlan = buildAgentTimelinePlanFromIntent(
        prompt: '重命名标记：终场高潮',
        document: port.current,
        playhead: Q.of(1),
      );
      expect(renamePlan.steps.first.capabilityId, 'timeline.marker.set');
      final renameApplied = await router.execute(
        _asApply(router, renamePlan, port.revision),
      );
      expect(renameApplied.ok, isTrue);

      var mLocal = _docMarkers(port.current).firstWhere((m) => m['id'] == 'm-local');
      expect(mLocal['label'], '终场高潮');
      expect(Q.fromJson(Map<String, dynamic>.from(mLocal['time'] as Map)), Q.of(1));
      expect(mLocal['colorRGBA'], const [0.6, 0.3, 0.9, 1]);
      expect((mLocal['anchor'] as Map)['kind'], 'clipLocal');
      expect((mLocal['anchor'] as Map)['clipId'], 'clip-v1');

      // Move by id to seconds (within clip-v1 [0..4]).
      final movePlan = buildAgentTimelinePlanFromIntent(
        prompt: '移动标记 m-local 到 3秒',
        document: port.current,
        playhead: Q.of(0),
      );
      expect(movePlan.steps.first.capabilityId, 'timeline.marker.set');
      final moveApplied = await router.execute(
        _asApply(router, movePlan, port.revision),
      );
      expect(moveApplied.ok, isTrue);

      mLocal = _docMarkers(port.current).firstWhere((m) => m['id'] == 'm-local');
      expect(mLocal['label'], '终场高潮');
      expect(Q.fromJson(Map<String, dynamic>.from(mLocal['time'] as Map)), Q.of(3));
      expect(mLocal['colorRGBA'], const [0.6, 0.3, 0.9, 1]);
      expect((mLocal['anchor'] as Map)['kind'], 'clipLocal');
      expect((mLocal['anchor'] as Map)['clipId'], 'clip-v1');

      // Move m-other using frames (90 frames at 30fps == 3s).
      final frameMovePlan = buildAgentTimelinePlanFromIntent(
        prompt: '把标记 m-other 移到 90帧',
        document: port.current,
        playhead: Q.of(0),
      );
      expect(frameMovePlan.steps.first.capabilityId, 'timeline.marker.set');
      final frameApplied = await router.execute(
        _asApply(router, frameMovePlan, port.revision),
      );
      expect(frameApplied.ok, isTrue);
      final mOther = _docMarkers(port.current).firstWhere((m) => m['id'] == 'm-other');
      expect(Q.fromJson(Map<String, dynamic>.from(mOther['time'] as Map)), Q.of(3));
      expect(mOther['colorRGBA'], const [1, 0.5, 0, 1]);
    });

    test('T4: recolor, edit range duration, and add range vs point marker', () async {
      final doc = _buildMarkerFixture(
        markers: [
          _markerJson(
            id: 'm-1',
            label: '节点一',
            time: Q.of(2),
            colorRGBA: const [1, 0.8, 0.2, 1],
          ),
        ],
      );
      final port = MemoryTimelineEditPort(doc, supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      // Recolor.
      final colorPlan = buildAgentTimelinePlanFromIntent(
        prompt: '把标记 m-1 改色为红色',
        document: port.current,
        playhead: Q.of(0),
      );
      expect(colorPlan.steps.first.capabilityId, 'timeline.marker.set');
      expect(
        (await router.execute(_asApply(router, colorPlan, port.revision))).ok,
        isTrue,
      );
      expect(_docMarkers(port.current).single['colorRGBA'], const [1, 0, 0, 1]);

      // Edit duration to 2s (> 0).
      final durPlan = buildAgentTimelinePlanFromIntent(
        prompt: '把标记 m-1 区间时长设为 2秒',
        document: port.current,
        playhead: Q.of(0),
      );
      expect(durPlan.steps.first.capabilityId, 'timeline.marker.set');
      expect(
        (await router.execute(_asApply(router, durPlan, port.revision))).ok,
        isTrue,
      );
      expect(
        Q.fromJson(Map<String, dynamic>.from(_docMarkers(port.current).single['duration'] as Map)),
        Q.of(2),
      );

      // Edit duration back to 0s (point marker).
      final zeroDurPlan = buildAgentTimelinePlanFromIntent(
        prompt: '把标记 m-1 时长设为 0秒',
        document: port.current,
        playhead: Q.of(0),
      );
      expect(zeroDurPlan.steps.first.capabilityId, 'timeline.marker.set');
      expect(
        (await router.execute(_asApply(router, zeroDurPlan, port.revision))).ok,
        isTrue,
      );
      expect(
        Q.fromJson(Map<String, dynamic>.from(_docMarkers(port.current).single['duration'] as Map)),
        Q.of(0),
      );

      // Add a new range marker (contains 添加 + 区间 + duration).
      final addRangePlan = buildAgentTimelinePlanFromIntent(
        prompt: '添加区间标记 1.5秒：高潮段',
        document: port.current,
        playhead: Q.of(5),
      );
      expect(addRangePlan.steps.first.capabilityId, 'timeline.marker.set');
      expect(
        (await router.execute(_asApply(router, addRangePlan, port.revision))).ok,
        isTrue,
      );
      final rangeMarker = _docMarkers(port.current).firstWhere((m) => m['label'] == '高潮段');
      expect(
        Q.fromJson(Map<String, dynamic>.from(rangeMarker['duration'] as Map)),
        Q(BigInt.from(3), BigInt.from(2)),
      );

      // Ordinary add marker remains duration 0.
      final addPointPlan = buildAgentTimelinePlanFromIntent(
        prompt: '添加标记：普通点',
        document: port.current,
        playhead: Q.of(7),
        sequence: 2,
      );
      expect(addPointPlan.steps.first.capabilityId, 'timeline.marker.set');
      expect(
        (await router.execute(_asApply(router, addPointPlan, port.revision))).ok,
        isTrue,
      );
      final pointMarker = _docMarkers(port.current).firstWhere((m) => m['label'] == '普通点');
      expect(
        Q.fromJson(Map<String, dynamic>.from(pointMarker['duration'] as Map)),
        Q.of(0),
      );
    });

    testWidgets(
      'T5: diff card renders marker before/after and 1-step undo restores full marker table including color and anchor',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final session = DesktopWorkbenchSession();
        final port = WorkbenchTimelineEditPort(session);
        final harness = createWorkbenchAgentHarness(port: port);

        // Seed two markers (one with custom color, one with clipLocal anchor) via SetMarkers.
        final initialDoc = port.current;
        final seqId =
            ((initialDoc.toJson()['sequences'] as List).first as Map)['id'] as String;
        final firstClipId = session.clips.first.id;
        final seedOp = SetMarkers(
          MarkerStore([
            TimelineMarker(
              'm-edit',
              sequenceId: seqId,
              label: '旧标题',
              time: Q.of(1),
              duration: Q.of(0),
              anchorKind: 'clipLocal',
              anchorClipId: firstClipId,
              colorRGBA: const [0.2, 0.5, 1, 1],
            ),
            TimelineMarker(
              'm-keep',
              sequenceId: seqId,
              label: '保留点',
              time: Q.of(2),
              duration: Q.of(0),
              colorRGBA: const [0, 0.7, 0.2, 1],
            ),
          ]),
        );
        await port.commit(seedOp, expectedRevision: port.revision);

        final preEditMarkers = _docMarkers(port.current);
        final undoCountBefore = session.undoDepth;

        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '重命名标记：新标题',
          document: port.current,
          playhead: Q.of(1),
        );
        expect(plan.steps.first.capabilityId, 'timeline.marker.set');

        // Dry-run preview must not mutate undo count.
        final preview = await harness.previewTimelinePlan(plan);
        expect(preview.ok, isTrue);
        expect(session.undoDepth, undoCountBefore);

        await tester.pumpWidget(
          _wrapApp(
            AgentConversationPage(
              harness: harness,
              onBack: () {},
              onOpenWorkbench: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.textContaining('之前：'), findsWidgets);
        expect(find.textContaining('之后：'), findsWidgets);
        expect(find.textContaining('旧标题'), findsWidgets);
        expect(find.textContaining('新标题'), findsWidgets);

        // Approve & apply adds exactly one undo step.
        await tester.tap(find.byKey(const Key('agent-diff-confirm')));
        await tester.pumpAndSettle();
        expect(session.undoDepth, undoCountBefore + 1);
        final afterEdit = _docMarkers(port.current);
        expect(
          afterEdit.firstWhere((m) => m['id'] == 'm-edit')['label'],
          '新标题',
        );

        // 1-step undo restores full marker table including colorRGBA and clipLocal anchor.
        await tester.tap(find.byKey(const Key('agent-diff-undo')));
        await tester.pumpAndSettle();
        expect(session.undoDepth, undoCountBefore);
        final afterUndo = _docMarkers(port.current);
        expect(afterUndo, preEditMarkers);
      },
    );

    test(
      'T6: fail-closed on ambiguous/missing/invalid inputs, existing add prompts intact, and PANEL_SESSION_ACTIVE enforced',
      () async {
        final doc = _buildMarkerFixture(
          markers: [
            _markerJson(id: 'm-a', label: '重复点', time: Q.of(2)),
            _markerJson(id: 'm-b', label: '重复点', time: Q.of(2)),
            _markerJson(id: 'm-c', label: '唯一点', time: Q.of(5)),
          ],
        );

        // 1. Multiple edit verbs in one prompt -> unrecognized.
        final multiVerb = buildAgentTimelinePlanFromIntent(
          prompt: '删除并重命名标记：新名',
          document: doc,
          playhead: Q.of(5),
        );
        expect(multiVerb.steps.first.capabilityId, 'timeline.intent.unrecognized');

        // 2. Missing target at playhead -> unrecognized with clear message.
        final missing = buildAgentTimelinePlanFromIntent(
          prompt: '删除标记',
          document: doc,
          playhead: Q.of(9),
        );
        expect(missing.steps.first.capabilityId, 'timeline.intent.unrecognized');
        expect(missing.label, contains('未找到唯一的目标标记'));

        // 3. Ambiguous target at playhead (2 markers at t=2) -> unrecognized.
        final ambiguousPlayhead = buildAgentTimelinePlanFromIntent(
          prompt: '删除标记',
          document: doc,
          playhead: Q.of(2),
        );
        expect(ambiguousPlayhead.steps.first.capabilityId, 'timeline.intent.unrecognized');
        expect(ambiguousPlayhead.label, contains('目标标记不唯一'));

        // 4. Ambiguous target by label -> unrecognized.
        final ambiguousLabel = buildAgentTimelinePlanFromIntent(
          prompt: '删除标记：重复点',
          document: doc,
          playhead: Q.of(0),
        );
        expect(ambiguousLabel.steps.first.capabilityId, 'timeline.intent.unrecognized');
        expect(ambiguousLabel.label, contains('目标标记不唯一'));

        // 5. Rename without new label -> unrecognized.
        final emptyRename = buildAgentTimelinePlanFromIntent(
          prompt: '重命名标记',
          document: doc,
          playhead: Q.of(5),
        );
        expect(emptyRename.steps.first.capabilityId, 'timeline.intent.unrecognized');

        // 6. Unknown color -> unrecognized.
        final unknownColor = buildAgentTimelinePlanFromIntent(
          prompt: '把标记 m-c 改色为青色',
          document: doc,
          playhead: Q.of(5),
        );
        expect(unknownColor.steps.first.capabilityId, 'timeline.intent.unrecognized');

        // 7. Existing add prompts still route to timeline.marker.set and add +1 marker.
        for (final prompt in const ['添加标记', '时钟标记', '亮度标记']) {
          final addPlan = buildAgentTimelinePlanFromIntent(
            prompt: prompt,
            document: doc,
            playhead: Q.of(7),
          );
          expect(addPlan.steps.first.capabilityId, 'timeline.marker.set');
          final list = (addPlan.steps.first.args['markers'] as List).cast<Map>();
          expect(list, hasLength(4), reason: 'prompt="$prompt" should append');
        }

        // 8. PANEL_SESSION_ACTIVE still blocks commit on WorkbenchTimelineEditPort.
        final session = DesktopWorkbenchSession();
        final wbPort = WorkbenchTimelineEditPort(session);
        final seqId =
            ((wbPort.current.toJson()['sequences'] as List).first as Map)['id']
                as String;
        session.beginPanelSession(label: 'color');
        await expectLater(
          () => wbPort.commit(
            SetMarkers(
              MarkerStore([
                TimelineMarker(
                  'm-blocked',
                  sequenceId: seqId,
                  label: '不可提交',
                  time: Q.of(1),
                ),
              ]),
            ),
            expectedRevision: wbPort.revision,
          ),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE'),
          ),
        );
      },
    );
  });
}
