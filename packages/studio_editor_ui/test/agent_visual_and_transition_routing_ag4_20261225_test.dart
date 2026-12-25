import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';

ProjectDocument _buildAg4Fixture({
  int fpsN = 30,
  int fpsD = 1,
  bool withGapBetweenVideoClips = false,
  bool lockVideoTrack = false,
}) {
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q0 = Q.of(0).toJson();
  final q1 = Q.of(1).toJson();
  Q frames(int count) => Q(BigInt.from(count * fpsD), BigInt.from(fpsN));

  final f60 = frames(60); // ~2s
  final f120 = frames(120); // ~4s
  final f150 = frames(150); // ~5s
  final f240 = frames(240); // ~8s
  final f270 = frames(270); // ~9s
  final f360 = frames(360); // ~12s

  final videoItems = <Map<String, Object?>>[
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
      'timelineRange': {'start': q0, 'duration': f120.toJson()},
      'sourceRange': {'start': f60.toJson(), 'duration': f120.toJson()},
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
    if (withGapBetweenVideoClips)
      {
        'id': 'pro-gap-v1',
        'trackId': 'track-video-main',
        'timelineRange': {'start': f120.toJson(), 'duration': frames(30).toJson()},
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
      'timelineRange': {
        'start': (withGapBetweenVideoClips ? f150 : f120).toJson(),
        'duration': f120.toJson(),
      },
      'sourceRange': {'start': f60.toJson(), 'duration': f120.toJson()},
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
  ];

  final ns = Namespace('studio', 't1', 'w1');
  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-ag4-visual-transition',
    'namespace': ns.toJson(),
    'revision': '10',
    'title': 'AG4 Agent 画面与转场路由测试工程',
    'rootSequenceId': 'sequence-main',
    'sequences': [
      {
        'id': 'sequence-main',
        'name': '主时间线',
        'version': '1',
        'canvas': {'width': 1080, 'height': 1920, 'pixelAspect': q1},
        'frameRate': {'n': fpsN, 'd': fpsD},
        'sampleRate': 48000,
        'workingColor': 'linear-rec709',
        'outputColor': 'rec709',
        'backgroundRGBA': [0, 0, 0, 1],
        'duration': (withGapBetweenVideoClips ? f270 : f240).toJson(),
        'markerIds': <Object?>[],
        'masterBusId': 'bus-master',
        'tracks': [
          {
            'id': 'track-video-main',
            'sequenceId': 'sequence-main',
            'name': '主视频轨',
            'kind': 'video',
            'order': 0,
            'locked': lockVideoTrack,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': true,
            'busId': null,
            'items': videoItems,
          },
        ],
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
            'duration': f360.toJson(),
            'height': 1920,
            'id': 'stream-v1',
            'nominalFrameRate': {'d': fpsD, 'n': fpsN},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': fpsN, 'n': fpsD.toString()},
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
    'markers': <Object?>[],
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createRouter({
  int fpsN = 30,
  int fpsD = 1,
  bool withGapBetweenVideoClips = false,
  bool lockVideoTrack = false,
}) {
  final port = MemoryTimelineEditPort(
    _buildAg4Fixture(
      fpsN: fpsN,
      fpsD: fpsD,
      withGapBetweenVideoClips: withGapBetweenVideoClips,
      lockVideoTrack: lockVideoTrack,
    ),
    supportsCompound: true,
  );
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  return (port: port, router: router);
}

String _hash(ProjectDocument doc) => documentContentHashWithoutClocks(doc);

Future<dynamic> _apply(
  TimelineCapabilityRouter router,
  TimelineEditPlan plan,
) {
  return router.execute(
    TimelineEditPlan(
      planId: plan.planId,
      expectedRevision: plan.expectedRevision,
      mode: TimelinePlanMode.apply,
      label: plan.label,
      steps: plan.steps,
      approvalToken: router.approvalTokenFor(plan),
    ),
  );
}

void main() {
  group('Slice AG4: Agent opacity, transform & dissolve routing', () {
    test(
      'T1: opacity routing (selected priority, % & decimal, router dryRun/apply + 1-step undo/redo, fail-closed)',
      () async {
        final env = _createRouter();
        final hash0 = _hash(env.port.current);

        // Playhead is on clip-v1 (1s), but clip-v2 is selected -> targets clip-v2.
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '把不透明度调到 50%',
          document: env.port.current,
          sequence: 1,
          playhead: Q.of(1),
          selectedClipIds: const ['clip-v2'],
        );
        expect(plan.steps.single.capabilityId, 'timeline.clip.setOpacity');
        expect(plan.steps.single.args['clipId'], 'clip-v2');
        expect(plan.steps.single.args['value'], closeTo(0.5, 1e-9));

        final dry = await env.router.execute(plan);
        expect(dry.ok, isTrue, reason: dry.error?.message);
        expect(dry.noDocumentChange, isFalse);
        expect(_hash(env.port.current), hash0);

        final applied = await _apply(env.router, plan);
        expect(applied.ok, isTrue, reason: applied.error?.message);
        final effects = (env.port.current.toJson()['effects'] as List).cast<Map>();
        final opEffect = effects.singleWhere((e) => e['type'] == 'opacity');
        expect((opEffect['owner'] as Map)['id'], 'clip-v2');
        expect((opEffect['parameters'] as Map)['value'], closeTo(0.5, 1e-9));

        // 1-step Undo restores exact hash0; Redo restores 0.5.
        await env.port.undo(expectedRevision: env.port.revision);
        expect(_hash(env.port.current), hash0);
        await env.port.redo(expectedRevision: env.port.revision);
        expect(
          ((env.port.current.toJson()['effects'] as List).cast<Map>())
              .singleWhere((e) => e['type'] == 'opacity')['parameters'],
          containsPair('value', closeTo(0.5, 1e-9)),
        );

        // Decimal syntax on playhead clip when unselected.
        final decPlan = buildAgentTimelinePlanFromIntent(
          prompt: 'opacity 0.75',
          document: env.port.current,
          sequence: 2,
          playhead: Q.of(1),
        );
        expect(decPlan.steps.single.capabilityId, 'timeline.clip.setOpacity');
        expect(decPlan.steps.single.args['clipId'], 'clip-v1');
        expect(decPlan.steps.single.args['value'], closeTo(0.75, 1e-9));

        // Fail-closed: missing value, out of range (>100% / <0%), multi-selected clips.
        for (final badPrompt in const ['调整不透明度', '不透明度设为 120%', '不透明度 -10%']) {
          final bad = buildAgentTimelinePlanFromIntent(
            prompt: badPrompt,
            document: env.port.current,
            playhead: Q.of(1),
          );
          expect(bad.steps.single.capabilityId, 'timeline.intent.unrecognized', reason: badPrompt);
        }
        final multi = buildAgentTimelinePlanFromIntent(
          prompt: '不透明度 50%',
          document: env.port.current,
          playhead: Q.of(1),
          selectedClipIds: const ['clip-v1', 'clip-v2'],
        );
        expect(multi.steps.single.capabilityId, 'timeline.intent.unrecognized');
      },
    );

    test(
      'T2: transform routing (scale, rotation preserving scale, reset to identity, undo, fail-closed)',
      () async {
        final env = _createRouter();

        // 1. Scale 150% on selected clip-v2.
        final scalePlan = buildAgentTimelinePlanFromIntent(
          prompt: '把画面放大到 150%',
          document: env.port.current,
          sequence: 1,
          playhead: Q.of(1),
          selectedClipIds: const ['clip-v2'],
        );
        expect(scalePlan.steps.single.capabilityId, 'timeline.clip.setTransform');
        expect(scalePlan.steps.single.args['clipId'], 'clip-v2');
        expect(scalePlan.steps.single.args['scaleX'], closeTo(1.5, 1e-9));
        expect(scalePlan.steps.single.args['scaleY'], closeTo(1.5, 1e-9));
        expect((await _apply(env.router, scalePlan)).ok, isTrue);

        // 2. Rotate -90 deg on clip-v2 -> preserves scaleX/scaleY = 1.5!
        final rotPlan = buildAgentTimelinePlanFromIntent(
          prompt: '顺时针旋转 -90 度',
          document: env.port.current,
          sequence: 2,
          playhead: Q.of(5),
          selectedClipIds: const ['clip-v2'],
        );
        expect(rotPlan.steps.single.capabilityId, 'timeline.clip.setTransform');
        expect(rotPlan.steps.single.args['rotationDeg'], closeTo(-90.0, 1e-9));
        expect((await _apply(env.router, rotPlan)).ok, isTrue);
        final hashAfterRot = _hash(env.port.current);
        final tf2 = ((env.port.current.toJson()['effects'] as List).cast<Map>())
            .singleWhere((e) => e['type'] == 'transform2d')['parameters'] as Map;
        expect(tf2['scaleX'], closeTo(1.5, 1e-9));
        expect(tf2['rotationDeg'], closeTo(-90.0, 1e-9));

        // 3. Reset transform -> back to identity, 1-step Undo restores hashAfterRot.
        final resetPlan = buildAgentTimelinePlanFromIntent(
          prompt: '重置变换',
          document: env.port.current,
          sequence: 3,
          playhead: Q.of(5),
          selectedClipIds: const ['clip-v2'],
        );
        expect(resetPlan.steps.single.capabilityId, 'timeline.clip.setTransform');
        expect((await _apply(env.router, resetPlan)).ok, isTrue);
        final tf3 = ((env.port.current.toJson()['effects'] as List).cast<Map>())
            .singleWhere((e) => e['type'] == 'transform2d')['parameters'] as Map;
        expect(tf3['scaleX'], closeTo(1.0, 1e-9));
        expect(tf3['rotationDeg'], closeTo(0.0, 1e-9));

        await env.port.undo(expectedRevision: env.port.revision);
        expect(_hash(env.port.current), hashAfterRot);

        // Fail-closed: 0% scale or multi-select.
        final zeroScale = buildAgentTimelinePlanFromIntent(
          prompt: '缩放到 0%',
          document: env.port.current,
          playhead: Q.of(1),
        );
        expect(zeroScale.steps.single.capabilityId, 'timeline.intent.unrecognized');
        final multiSel = buildAgentTimelinePlanFromIntent(
          prompt: '放大到 150%',
          document: env.port.current,
          playhead: Q.of(1),
          selectedClipIds: const ['clip-v1', 'clip-v2'],
        );
        expect(multiSel.steps.single.capabilityId, 'timeline.intent.unrecognized');
      },
    );

    test(
      'T3: dissolve add routing on 30fps & 29.97fps frame grid, router apply + undo, fail-closed on gap',
      () async {
        // 30fps default 0.5s dissolve on adjacent pair via selected clips.
        final env30 = _createRouter(fpsN: 30, fpsD: 1);
        final hash30 = _hash(env30.port.current);
        final plan30 = buildAgentTimelinePlanFromIntent(
          prompt: '在两个片段之间添加叠化转场',
          document: env30.port.current,
          sequence: 1,
          playhead: Q.of(4),
          selectedClipIds: const ['clip-v1', 'clip-v2'],
        );
        expect(plan30.steps.single.capabilityId, 'timeline.transition.setDissolve');
        expect(plan30.steps.single.args['leftClipId'], 'clip-v1');
        expect(plan30.steps.single.args['rightClipId'], 'clip-v2');
        final res30 = await _apply(env30.router, plan30);
        expect(res30.ok, isTrue, reason: res30.error?.message);
        expect((env30.port.current.toJson()['transitions'] as List).length, 1);
        await env30.port.undo(expectedRevision: env30.port.revision);
        expect(_hash(env30.port.current), hash30);

        // 29.97fps (30000/1001) explicit 1秒 dissolve quantized onto exact frame grid!
        final env2997 = _createRouter(fpsN: 30000, fpsD: 1001);
        final cut2997 = Q(BigInt.from(120 * 1001), BigInt.from(30000));
        final plan2997 = buildAgentTimelinePlanFromIntent(
          prompt: '加一个 1秒 叠化转场',
          document: env2997.port.current,
          sequence: 2,
          playhead: cut2997,
        );
        expect(plan2997.steps.single.capabilityId, 'timeline.transition.setDissolve');
        final beforeQ = Q.fromJson(
          Map<String, dynamic>.from(plan2997.steps.single.args['before'] as Map),
        );
        final afterQ = Q.fromJson(
          Map<String, dynamic>.from(plan2997.steps.single.args['after'] as Map),
        );
        final fps2997 = FrameRate(30000, 1001);
        expect(fps2997.quantize(beforeQ, Rounding.tiesToEven), beforeQ);
        expect(fps2997.quantize(afterQ, Rounding.tiesToEven), afterQ);
        final res2997 = await _apply(env2997.router, plan2997);
        expect(res2997.ok, isTrue, reason: res2997.error?.message);

        // Fail-closed when clips are separated by a gap (no adjacent pair).
        final envGap = _createRouter(withGapBetweenVideoClips: true);
        final gapPlan = buildAgentTimelinePlanFromIntent(
          prompt: '添加叠化转场',
          document: envGap.port.current,
          playhead: Q.of(4),
        );
        expect(gapPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      },
    );

    test(
      'T4: dissolve remove routing takes priority over clip.delete and supports 1-step Undo',
      () async {
        final env = _createRouter();
        final addPlan = buildAgentTimelinePlanFromIntent(
          prompt: '添加 500ms 叠化转场',
          document: env.port.current,
          sequence: 1,
          playhead: Q.of(4),
        );
        expect((await _apply(env.router, addPlan)).ok, isTrue);
        final hashWithDissolve = _hash(env.port.current);
        expect((env.port.current.toJson()['transitions'] as List).length, 1);

        // Must hit removeDissolve, NOT clip.delete!
        final rmPlan = buildAgentTimelinePlanFromIntent(
          prompt: '删除叠化转场',
          document: env.port.current,
          sequence: 2,
          playhead: Q.of(4),
        );
        expect(rmPlan.steps.single.capabilityId, 'timeline.transition.removeDissolve');
        final resRm = await _apply(env.router, rmPlan);
        expect(resRm.ok, isTrue, reason: resRm.error?.message);
        expect((env.port.current.toJson()['transitions'] as List), isEmpty);

        // 1-step Undo restores the dissolve.
        await env.port.undo(expectedRevision: env.port.revision);
        expect(_hash(env.port.current), hashWithDissolve);

        // Fail-closed when no dissolve exists.
        final envEmpty = _createRouter();
        final noDissolvePlan = buildAgentTimelinePlanFromIntent(
          prompt: '移除叠化转场',
          document: envEmpty.port.current,
          playhead: Q.of(4),
        );
        expect(noDissolvePlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      },
    );

    testWidgets(
      'T5: StudioDesktopShellApp stages AG4 opacity prompt into AgentApprovalDiffCard, applies & undoes cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        DesktopWorkbenchSession? boundSession;
        await tester.pumpWidget(
          StudioDesktopShellApp(
            onWorkbenchSessionBound: (s) => boundSession = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(boundSession, isNotNull);
        final session = boundSession!;
        session.selectClip('clip-v1');
        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('agent-input')),
          '把不透明度调到 60%',
        );
        final stage = find.byKey(const Key('shell-agent-stage-demo'));
        await tester.ensureVisible(stage);
        await tester.tap(stage);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.textContaining('clip-v1'), findsWidgets);
        
        final approve = find.byKey(const Key('agent-diff-confirm'));
        await tester.ensureVisible(approve);
        await tester.tap(approve);
        await tester.pumpAndSettle();

        expect(find.text('已应用'), findsWidgets);
        final undoBtn = find.byKey(const Key('agent-diff-undo'));
        await tester.ensureVisible(undoBtn);
        await tester.tap(undoBtn);
        await tester.pumpAndSettle();
        expect(find.text('已撤销'), findsWidgets);
      },
    );

    test('T6: static Web-safe and zero-new-import redline guard on agent_approval_diff_card.dart', () {
      final src = File('lib/agent_approval_diff_card.dart').readAsStringSync();
      final nonComment = src
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      for (final forbidden in const [
        "import 'dart:io'",
        "import 'dart:ffi'",
        "import 'dart:isolate'",
        "import 'dart:html'",
        'package:flutter/material.dart',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'syncLock',
      ]) {
        expect(nonComment.contains(forbidden), isFalse, reason: 'Forbidden: $forbidden');
      }
    });
  });
}
