import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';

ProjectDocument _buildAg5Fixture({
  int fpsN = 30,
  int fpsD = 1,
  bool gapBeforeV3 = false,
  bool lockVideoTrack = false,
}) {
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q1 = Q.of(1).toJson();
  Q frames(int count) => Q(BigInt.from(count * fpsD), BigInt.from(fpsN));

  final f60 = frames(60); // 2s at 30fps
  final f120 = frames(120); // 4s
  final f240 = frames(240); // 8s
  final f270 = frames(270); // 9s
  final f360 = frames(360); // 12s
  final f390 = frames(390); // 13s
  final f600 = frames(600); // 20s asset duration

  final v3Start = gapBeforeV3 ? f270 : f240;
  final seqDur = gapBeforeV3 ? f390 : f360;

  Map<String, Object?> makeClip({
    required String id,
    required String name,
    required Q start,
    required Q duration,
  }) => {
    'id': id,
    'version': '1',
    'trackId': 'track-video-main',
    'name': name,
    'source': {
      'kind': 'asset',
      'id': 'asset-v1',
      'version': '1',
      'streamId': 'stream-v1',
    },
    'timelineRange': {'start': start.toJson(), 'duration': duration.toJson()},
    'sourceRange': {'start': f60.toJson(), 'duration': duration.toJson()},
    'timeMap': {'kind': 'linear', 'rate': q1},
    'enabled': true,
    'lockedFields': <Object?>[],
    'linkGroupId': null,
    'selectionGroupId': null,
    'effectIds': <Object?>[],
    'shotId': null,
    'candidateId': null,
    'provenanceId': null,
  };

  final videoItems = <Map<String, Object?>>[
    makeClip(id: 'clip-v1', name: '镜头1', start: Q.of(0), duration: f120),
    makeClip(id: 'clip-v2', name: '镜头2', start: f120, duration: f120),
    if (gapBeforeV3)
      {
        'id': 'pro-gap-v2',
        'trackId': 'track-video-main',
        'timelineRange': {'start': f240.toJson(), 'duration': frames(30).toJson()},
      },
    makeClip(id: 'clip-v3', name: '镜头3', start: v3Start, duration: f120),
  ];

  final ns = Namespace('studio', 't1', 'w1');
  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-ag5-move-slip-slide-roll',
    'namespace': ns.toJson(),
    'revision': '10',
    'title': 'AG5 Agent 移动/滑移/滑动/滚动/波纹修剪路由测试工程',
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
        'duration': seqDur.toJson(),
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
            'duration': f600.toJson(),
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
  bool gapBeforeV3 = false,
  bool lockVideoTrack = false,
}) {
  final port = MemoryTimelineEditPort(
    _buildAg5Fixture(
      fpsN: fpsN,
      fpsD: fpsD,
      gapBeforeV3: gapBeforeV3,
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

Map<String, dynamic> _findClip(ProjectDocument doc, String clipId) {
  final seq = (doc.toJson()['sequences'] as List).first as Map;
  for (final track in (seq['tracks'] as List).cast<Map>()) {
    for (final item in (track['items'] as List).cast<Map>()) {
      if (item['id'] == clipId) {
        return Map<String, dynamic>.from(item);
      }
    }
  }
  throw StateError('clip not found: $clipId');
}

Q _clipTimelineStart(ProjectDocument doc, String clipId) {
  final c = _findClip(doc, clipId);
  return Q.fromJson(
    Map<String, dynamic>.from((c['timelineRange'] as Map)['start'] as Map),
  );
}

Q _clipTimelineDuration(ProjectDocument doc, String clipId) {
  final c = _findClip(doc, clipId);
  return Q.fromJson(
    Map<String, dynamic>.from((c['timelineRange'] as Map)['duration'] as Map),
  );
}

Q _clipSourceStart(ProjectDocument doc, String clipId) {
  final c = _findClip(doc, clipId);
  return Q.fromJson(
    Map<String, dynamic>.from((c['sourceRange'] as Map)['start'] as Map),
  );
}

Q _sequenceDuration(ProjectDocument doc) {
  final seq = (doc.toJson()['sequences'] as List).first as Map;
  return Q.fromJson(Map<String, dynamic>.from(seq['duration'] as Map));
}

Future<TimelinePlanResult> _applyViaRouter(
  TimelineCapabilityRouter router,
  TimelineEditPlan dryPlan,
) async {
  final preview = await router.execute(dryPlan);
  expect(preview.ok, isTrue, reason: 'dry-run failed: ${preview.error}');
  final token = router.approvalTokenFor(dryPlan);
  final applied = await router.execute(
    TimelineEditPlan(
      planId: '${dryPlan.planId}-apply',
      expectedRevision: dryPlan.expectedRevision,
      mode: TimelinePlanMode.apply,
      label: dryPlan.label,
      approvalToken: token,
      steps: dryPlan.steps,
    ),
  );
  expect(applied.ok, isTrue, reason: 'apply failed: ${applied.error}');
  return applied;
}

void main() {
  group('AG5 T1: single clip move + frame quantization + fail-closed', () {
    test('selected-clip priority routes 向右移动 1 秒 -> timeline.clip.move and 1-step Undo/Redo', () async {
      final env = _createRouter();
      final docBefore = env.port.current;
      final startBefore = _clipTimelineStart(docBefore, 'clip-v3');

      // Playhead is on clip-v1 (1s), but clip-v3 is selected -> clip-v3 wins.
      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '把当前片段向右移动 1 秒',
        document: docBefore,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v3'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.move');
      expect(plan.steps.single.args['clipId'], 'clip-v3');
      expect(
        Q.fromJson(Map<String, dynamic>.from(plan.steps.single.args['delta'] as Map)),
        Q.of(1),
      );

      await _applyViaRouter(env.router, plan);
      expect(_clipTimelineStart(env.port.current, 'clip-v3'), startBefore + Q.of(1));

      // 1-step undo & redo
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_clipTimelineStart(env.port.current, 'clip-v3'), startBefore);

      await env.port.redo(expectedRevision: env.port.revision);
      expect(_clipTimelineStart(env.port.current, 'clip-v3'), startBefore + Q.of(1));
    });

    test('左移 2 帧 at 29.97fps (30000/1001) uses fps.frameTime(-2) without double rounding', () async {
      final env = _createRouter(fpsN: 30000, fpsD: 1001, gapBeforeV3: true);
      final fps = FrameRate(30000, 1001);
      final expectedDelta = fps.frameTime(BigInt.from(-2));

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '左移 2 帧',
        document: env.port.current,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v3'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.move');
      expect(plan.steps.single.args['clipId'], 'clip-v3');
      expect(
        Q.fromJson(Map<String, dynamic>.from(plan.steps.single.args['delta'] as Map)),
        expectedDelta,
      );

      final startBefore = _clipTimelineStart(env.port.current, 'clip-v3');
      await _applyViaRouter(env.router, plan);
      expect(_clipTimelineStart(env.port.current, 'clip-v3'), startBefore + expectedDelta);
    });

    test('seconds/ms at 29.97fps quantize with FrameRate.quantize(..., tiesToEven)', () {
      final env = _createRouter(fpsN: 30000, fpsD: 1001);
      final fps = FrameRate(30000, 1001);
      final expectedHalfSec = fps.quantize(Q(BigInt.one, BigInt.two), Rounding.tiesToEven);

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '后移 500ms',
        document: env.port.current,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v3'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.move');
      expect(
        Q.fromJson(Map<String, dynamic>.from(plan.steps.single.args['delta'] as Map)),
        expectedHalfSec,
      );
    });

    test('missing direction, missing amount, or quantized zero fail-closed', () {
      final doc = _buildAg5Fixture();
      for (final prompt in const [
        '移动 1 秒',
        '向右移动',
        '向右移动 1ms',
        '前移 0 帧',
        'move clip',
      ]) {
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: prompt,
          document: doc,
          playhead: Q.of(1),
          selectedClipIds: const ['clip-v3'],
        );
        expect(
          plan.steps.single.capabilityId,
          'timeline.intent.unrecognized',
          reason: 'Expected fail-closed for "$prompt"',
        );
      }
    });

    test('locked track rejection from document layer stays intact', () async {
      final env = _createRouter(lockVideoTrack: true);
      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '向右移动 1 秒',
        document: env.port.current,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v3'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.move');
      final preview = await env.router.execute(plan);
      expect(preview.ok, isFalse);
    });
  });

  group('AG5 T2: multi-select moveMany + collision modes', () {
    test('2+ selected valid clips -> timeline.clip.moveMany preserving order, default mode=reject, includeLinks=true', () async {
      final env = _createRouter();
      final v2Before = _clipTimelineStart(env.port.current, 'clip-v2');
      final v3Before = _clipTimelineStart(env.port.current, 'clip-v3');

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '向右移动 1 秒',
        document: env.port.current,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v3', 'clip-v2'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.moveMany');
      expect(plan.steps.single.args['clipIds'], ['clip-v3', 'clip-v2']);
      expect(plan.steps.single.args['mode'], 'reject');
      expect(plan.steps.single.args['includeLinks'], isTrue);

      await _applyViaRouter(env.router, plan);
      expect(_clipTimelineStart(env.port.current, 'clip-v2'), v2Before + Q.of(1));
      expect(_clipTimelineStart(env.port.current, 'clip-v3'), v3Before + Q.of(1));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_clipTimelineStart(env.port.current, 'clip-v2'), v2Before);
      expect(_clipTimelineStart(env.port.current, 'clip-v3'), v3Before);
    });

    test('explicit 覆盖 => overwrite, explicit 插入 => insert, both together => fail-closed', () {
      final doc = _buildAg5Fixture();

      final overwritePlan = buildAgentTimelinePlanFromIntent(
        prompt: '向左移动 1 秒并覆盖',
        document: doc,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v2', 'clip-v3'],
      );
      expect(overwritePlan.steps.single.capabilityId, 'timeline.clip.moveMany');
      expect(overwritePlan.steps.single.args['mode'], 'overwrite');

      final insertPlan = buildAgentTimelinePlanFromIntent(
        prompt: '向左移动 1 秒采用插入模式',
        document: doc,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v2', 'clip-v3'],
      );
      expect(insertPlan.steps.single.capabilityId, 'timeline.clip.moveMany');
      expect(insertPlan.steps.single.args['mode'], 'insert');

      final conflictPlan = buildAgentTimelinePlanFromIntent(
        prompt: '向左移动 1 秒覆盖并插入',
        document: doc,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v2', 'clip-v3'],
      );
      expect(conflictPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
    });
  });

  group('AG5 T3: slip routing', () {
    test('滑移 writes signed sourceDelta, not misclassified as slide, timeline position/duration unchanged, 1-step Undo', () async {
      final env = _createRouter();
      final docBefore = env.port.current;
      final tlStartBefore = _clipTimelineStart(docBefore, 'clip-v2');
      final tlDurBefore = _clipTimelineDuration(docBefore, 'clip-v2');
      final srcStartBefore = _clipSourceStart(docBefore, 'clip-v2');

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '向右滑移 1 秒',
        document: docBefore,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v2'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.slip');
      expect(plan.steps.single.args['clipId'], 'clip-v2');
      expect(
        Q.fromJson(Map<String, dynamic>.from(plan.steps.single.args['sourceDelta'] as Map)),
        Q.of(1),
      );

      await _applyViaRouter(env.router, plan);
      expect(_clipTimelineStart(env.port.current, 'clip-v2'), tlStartBefore);
      expect(_clipTimelineDuration(env.port.current, 'clip-v2'), tlDurBefore);
      expect(_clipSourceStart(env.port.current, 'clip-v2'), srcStartBefore + Q.of(1));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_clipSourceStart(env.port.current, 'clip-v2'), srcStartBefore);
    });

    test('slip multi-select >1 or missing direction/amount fails closed', () {
      final doc = _buildAg5Fixture();
      final multi = buildAgentTimelinePlanFromIntent(
        prompt: '向左滑移 500ms',
        document: doc,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v1', 'clip-v2'],
      );
      expect(multi.steps.single.capabilityId, 'timeline.intent.unrecognized');

      final noDir = buildAgentTimelinePlanFromIntent(
        prompt: '滑移 1 秒',
        document: doc,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v2'],
      );
      expect(noDir.steps.single.capabilityId, 'timeline.intent.unrecognized');
    });
  });

  group('AG5 T4: slide and roll routing', () {
    test('slide middle clip with touching left & right neighbors succeeds and 1-step Undo', () async {
      final env = _createRouter();
      final v2StartBefore = _clipTimelineStart(env.port.current, 'clip-v2');
      final totalBefore = _sequenceDuration(env.port.current);

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '向右滑动 1 秒',
        document: env.port.current,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v2'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.slide');
      expect(plan.steps.single.args['leftClipId'], 'clip-v1');
      expect(plan.steps.single.args['clipId'], 'clip-v2');
      expect(plan.steps.single.args['rightClipId'], 'clip-v3');

      await _applyViaRouter(env.router, plan);
      expect(_clipTimelineStart(env.port.current, 'clip-v2'), v2StartBefore + Q.of(1));
      expect(_sequenceDuration(env.port.current), totalBefore);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_clipTimelineStart(env.port.current, 'clip-v2'), v2StartBefore);
    });

    test('slide fails closed when missing left or right touching neighbor', () {
      final doc = _buildAg5Fixture(gapBeforeV3: true);
      // clip-v2 has left neighbor clip-v1, but gap before clip-v3 -> fail-closed
      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '向右滑动 1 秒',
        document: doc,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v2'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.intent.unrecognized');

      // clip-v1 has no left neighbor -> fail-closed
      final edgePlan = buildAgentTimelinePlanFromIntent(
        prompt: '向右滑动 1 秒',
        document: doc,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v1'],
      );
      expect(edgePlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
    });

    test('roll with 2 adjacent selected clips preserves total sequence duration and 1-step Undo', () async {
      final env = _createRouter();
      final totalBefore = _sequenceDuration(env.port.current);
      final v1DurBefore = _clipTimelineDuration(env.port.current, 'clip-v1');

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '滚动剪辑向右 1 秒',
        document: env.port.current,
        playhead: Q.of(9),
        selectedClipIds: const ['clip-v2', 'clip-v1'],
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.roll');
      expect(plan.steps.single.args['leftClipId'], 'clip-v1');
      expect(plan.steps.single.args['rightClipId'], 'clip-v2');

      await _applyViaRouter(env.router, plan);
      expect(_sequenceDuration(env.port.current), totalBefore);
      expect(_clipTimelineDuration(env.port.current, 'clip-v1'), v1DurBefore + Q.of(1));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_clipTimelineDuration(env.port.current, 'clip-v1'), v1DurBefore);
    });

    test('roll with 1 selected clip uses cut nearer playhead; both sides adjacent + null playhead fails closed', () {
      final doc = _buildAg5Fixture();
      // clip-v2 is [4, 8]; playhead at 7s is nearer cut 8s (clip-v2, clip-v3)
      final nearRight = buildAgentTimelinePlanFromIntent(
        prompt: '滚动编辑向左 500ms',
        document: doc,
        playhead: Q.of(7),
        selectedClipIds: const ['clip-v2'],
      );
      expect(nearRight.steps.single.capabilityId, 'timeline.clip.roll');
      expect(nearRight.steps.single.args['leftClipId'], 'clip-v2');
      expect(nearRight.steps.single.args['rightClipId'], 'clip-v3');

      // playhead == null with both sides adjacent -> fail-closed
      final noPlayhead = buildAgentTimelinePlanFromIntent(
        prompt: '滚动编辑向左 500ms',
        document: doc,
        playhead: null,
        selectedClipIds: const ['clip-v2'],
      );
      expect(noPlayhead.steps.single.capabilityId, 'timeline.intent.unrecognized');

      // playhead at exact midpoint 6s (equidistant from 4s and 8s) -> fail-closed
      final tie = buildAgentTimelinePlanFromIntent(
        prompt: '滚动编辑向左 500ms',
        document: doc,
        playhead: Q.of(6),
        selectedClipIds: const ['clip-v2'],
      );
      expect(tie.steps.single.capabilityId, 'timeline.intent.unrecognized');
    });

    test('roll unselected uses nearest cut to playhead; no adjacent pair fails closed', () {
      final doc = _buildAg5Fixture();
      // Cuts are at 4s and 8s; playhead at 3.5s -> nearer 4s (clip-v1, clip-v2)
      final plan = buildAgentTimelinePlanFromIntent(
        prompt: 'roll right 500ms',
        document: doc,
        playhead: Q(BigInt.from(7), BigInt.two),
      );
      expect(plan.steps.single.capabilityId, 'timeline.clip.roll');
      expect(plan.steps.single.args['leftClipId'], 'clip-v1');
      expect(plan.steps.single.args['rightClipId'], 'clip-v2');

      // Selected 2 non-adjacent clips -> fail-closed
      final nonAdj = buildAgentTimelinePlanFromIntent(
        prompt: '滚动剪辑向右 1 秒',
        document: doc,
        playhead: Q.of(4),
        selectedClipIds: const ['clip-v1', 'clip-v3'],
      );
      expect(nonAdj.steps.single.capabilityId, 'timeline.intent.unrecognized');
    });
  });

  group('AG5 T5: rippleTrim + zero regression on rippleDelete/trim/delete', () {
    test('波纹修剪开头/结尾 routes to timeline.clip.rippleTrim and 1-step Undo', () async {
      final env = _createRouter();
      final v1DurBefore = _clipTimelineDuration(env.port.current, 'clip-v1');
      final v2StartBefore = _clipTimelineStart(env.port.current, 'clip-v2');

      final planOut = buildAgentTimelinePlanFromIntent(
        prompt: '波纹修剪结尾向左 1 秒',
        document: env.port.current,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v1'],
      );
      expect(planOut.steps.single.capabilityId, 'timeline.clip.rippleTrim');
      expect(planOut.steps.single.args['clipId'], 'clip-v1');
      expect(planOut.steps.single.args['edge'], 'out');
      expect(
        Q.fromJson(Map<String, dynamic>.from(planOut.steps.single.args['delta'] as Map)),
        Q.of(-1),
      );

      await _applyViaRouter(env.router, planOut);
      expect(_clipTimelineDuration(env.port.current, 'clip-v1'), v1DurBefore - Q.of(1));
      expect(_clipTimelineStart(env.port.current, 'clip-v2'), v2StartBefore - Q.of(1));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_clipTimelineDuration(env.port.current, 'clip-v1'), v1DurBefore);
      expect(_clipTimelineStart(env.port.current, 'clip-v2'), v2StartBefore);

      // Edge in with 开头/入点/左侧
      final planIn = buildAgentTimelinePlanFromIntent(
        prompt: '波纹修剪入点向右 15 帧',
        document: env.port.current,
        playhead: Q.of(5),
        selectedClipIds: const ['clip-v2'],
      );
      expect(planIn.steps.single.capabilityId, 'timeline.clip.rippleTrim');
      expect(planIn.steps.single.args['edge'], 'in');
    });

    test('rippleTrim missing edge, missing direction, or multi-select >1 fails closed', () {
      final doc = _buildAg5Fixture();
      for (final prompt in const [
        '波纹修剪向右 1 秒',
        '波纹修剪右侧 1 秒',
        '波纹修剪开头结尾向右 1 秒',
      ]) {
        final p = buildAgentTimelinePlanFromIntent(
          prompt: prompt,
          document: doc,
          playhead: Q.of(1),
          selectedClipIds: const ['clip-v1'],
        );
        expect(
          p.steps.single.capabilityId,
          'timeline.intent.unrecognized',
          reason: 'Expected fail-closed for "$prompt"',
        );
      }

      final multi = buildAgentTimelinePlanFromIntent(
        prompt: '波纹修剪结尾向左 1 秒',
        document: doc,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v1', 'clip-v2'],
      );
      expect(multi.steps.single.capabilityId, 'timeline.intent.unrecognized');
    });

    test('波纹删除 still routes to timeline.clip.rippleDelete and remove clip still routes to timeline.clip.delete', () {
      final doc = _buildAg5Fixture();
      final rd = buildAgentTimelinePlanFromIntent(
        prompt: '波纹删除当前片段',
        document: doc,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v1'],
      );
      expect(rd.steps.single.capabilityId, 'timeline.clip.rippleDelete');

      final rm = buildAgentTimelinePlanFromIntent(
        prompt: 'remove current clip',
        document: doc,
        playhead: Q.of(1),
        selectedClipIds: const ['clip-v1'],
      );
      expect(rm.steps.single.capabilityId, 'timeline.clip.delete');
    });
  });

  group('AG5 T6: static web-safe check', () {
    test('agent_approval_diff_card.dart remains 100% Web-safe with no forbidden imports', () {
      final source = File('lib/agent_approval_diff_card.dart').readAsStringSync();
      final codeLines = source
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      expect(codeLines.contains("dart:io"), isFalse);
      expect(codeLines.contains("dart:ffi"), isFalse);
      expect(codeLines.contains("package:flutter/material.dart"), isFalse);
    });
  });
}
