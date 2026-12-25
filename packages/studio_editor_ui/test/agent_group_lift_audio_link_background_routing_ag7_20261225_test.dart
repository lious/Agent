import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';

ProjectDocument _buildAg7Fixture({
  int fpsN = 30,
  int fpsD = 1,
  bool gapBeforeV3 = false,
  bool lockVideoTrack = false,
  bool audioMuted = false,
  bool audioSolo = false,
  int videoAudioStreams = 0,
  bool secondAudioClip = false,
  bool withCaption = false,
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

          {
            'id': 'track-video-pip',
            'sequenceId': 'sequence-main',
            'name': '画中画轨道',
            'kind': 'video',
            'order': 1,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': false,
            'busId': null,
            'items': [
              {
                'id': 'clip-pip1',
                'version': '1',
                'trackId': 'track-video-pip',
                'name': '画中画1',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': Q.of(0).toJson(), 'duration': f120.toJson()},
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
            ],
          },
          {
            'id': 'track-audio-1',
            'sequenceId': 'sequence-main',
            'name': '音频轨一',
            'kind': 'audio',
            'order': 2,
            'locked': false,
            'muted': audioMuted,
            'solo': audioSolo,
            'syncLock': false,
            'targeted': true,
            'busId': 'bus-master',
            'items': [
              {
                'id': 'clip-a1',
                'version': '1',
                'trackId': 'track-audio-1',
                'name': '人声一',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-a1',
                  'version': '1',
                  'streamId': 'stream-a1',
                },
                'timelineRange': {'start': Q.of(0).toJson(), 'duration': f120.toJson()},
                'sourceRange': {'start': Q.of(0).toJson(), 'duration': f120.toJson()},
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
              if (secondAudioClip)
              {
                'id': 'pro-gap-a1',
                'trackId': 'track-audio-1',
                'timelineRange': {'start': f120.toJson(), 'duration': f120.toJson()},
              },
              if (secondAudioClip)
              {
                'id': 'clip-a2',
                'version': '1',
                'trackId': 'track-audio-1',
                'name': '人声二',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-a1',
                  'version': '1',
                  'streamId': 'stream-a1',
                },
                'timelineRange': {'start': f240.toJson(), 'duration': f120.toJson()},
                'sourceRange': {'start': Q.of(0).toJson(), 'duration': f120.toJson()},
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
          {
            'id': 'track-caption-main',
            'sequenceId': 'sequence-main',
            'name': '字幕轨',
            'kind': 'caption',
            'order': 3,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': false,
            'busId': null,
            'items': <Object?>[],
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
        'assetIds': ['asset-v1', 'asset-a1'],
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
          if (videoAudioStreams >= 1)
          {
            'channelLayout': 'stereo',
            'channels': 2,
            'codec': 'pcm_s16le',
            'color': null,
            'duration': f600.toJson(),
            'height': null,
            'id': 'stream-v1-audio',
            'nominalFrameRate': null,
            'pixelFormat': null,
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': 48000,
            'startPTS': '0',
            'timeBase': {'d': 48000, 'n': '1'},
            'type': 'audio',
            'variableFrameRate': false,
            'width': null,
          },
          if (videoAudioStreams >= 2)
          {
            'channelLayout': 'stereo',
            'channels': 2,
            'codec': 'pcm_s16le',
            'color': null,
            'duration': f600.toJson(),
            'height': null,
            'id': 'stream-v1-audio-2',
            'nominalFrameRate': null,
            'pixelFormat': null,
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': 48000,
            'startPTS': '0',
            'timeBase': {'d': 48000, 'n': '1'},
            'type': 'audio',
            'variableFrameRate': false,
            'width': null,
          },
        ],
      },

      {
        'contentFingerprint': blobHash,
        'externalLocator': null,
        'id': 'asset-a1',
        'kind': 'audio',
        'name': 'voice.wav',
        'originalBlobHash': blobHash,
        'proxyRefs': <Object?>[],
        'rightsId': 'rights-1',
        'status': 'ready',
        'version': '1',
        'streams': [
          {
            'channelLayout': 'stereo',
            'channels': 2,
            'codec': 'pcm_s16le',
            'color': null,
            'duration': f600.toJson(),
            'height': null,
            'id': 'stream-a1',
            'nominalFrameRate': null,
            'pixelFormat': null,
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': 48000,
            'startPTS': '0',
            'timeBase': {'d': 48000, 'n': '1'},
            'type': 'audio',
            'variableFrameRate': false,
            'width': null,
          },
        ],
      },
    ],
    'effects': <Object?>[],
    'transitions': <Object?>[],
    'captions': <Object?>[
      if (withCaption)
        {
          'id': 'cap-1',
          'version': '1',
          'trackId': 'track-caption-main',
          'timelineRange': {'start': Q.of(0).toJson(), 'duration': f60.toJson()},
          'text': '字幕一',
          'language': 'zh',
          'styleEffectId': null,
          'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
          'manualFields': <Object?>[],
          'words': <Object?>[],
          'speakerId': null,
        },
    ],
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg7Router({
  int fpsN = 30,
  int fpsD = 1,
  bool gapBeforeV3 = false,
  bool lockVideoTrack = false,
  bool audioMuted = false,
  bool audioSolo = false,
  int videoAudioStreams = 0,
  bool secondAudioClip = false,
  bool noAudioTrack = false,
  bool withCaption = false,
}) {
  var fixtureDoc = _buildAg7Fixture(
      fpsN: fpsN,
      fpsD: fpsD,
      gapBeforeV3: gapBeforeV3,
      lockVideoTrack: lockVideoTrack,
      audioMuted: audioMuted,
      audioSolo: audioSolo,
    videoAudioStreams: videoAudioStreams,
    secondAudioClip: secondAudioClip,
    withCaption: withCaption,
  );
  if (noAudioTrack) {
    final d = fixtureDoc.toJson();
    final seq = (d['sequences'] as List).first as Map;
    (seq['tracks'] as List).removeWhere((t) => (t as Map)['kind'] == 'audio');
    fixtureDoc = ProjectDocument.fromJson(d);
  }
  final port = MemoryTimelineEditPort(
    fixtureDoc,
    supportsCompound: true,
  );
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  return (port: port, router: router);
}

String _cap(TimelineEditPlan plan) => plan.steps.single.capabilityId;
Map<String, Object?> _args(TimelineEditPlan plan) => plan.steps.single.args;

Map<String, dynamic> _json(ProjectDocument doc) => doc.toJson();

List<Map> _tracks(ProjectDocument doc) =>
    (((_json(doc)['sequences'] as List).first as Map)['tracks'] as List).cast<Map>();

Map? _clip(ProjectDocument doc, String id) {
  for (final t in _tracks(doc)) {
    for (final item in (t['items'] as List).cast<Map>()) {
      if (item['id'] == id) return item;
    }
  }
  return null;
}

List<Map> _selectionGroups(ProjectDocument doc) =>
    (_json(doc)['selectionGroups'] as List).cast<Map>();
List<Map> _linkGroups(ProjectDocument doc) => (_json(doc)['linkGroups'] as List).cast<Map>();

List<Object?> _background(ProjectDocument doc) =>
    (((_json(doc)['sequences'] as List).first as Map)['backgroundRGBA'] as List).cast<Object?>();

Object? _duration(ProjectDocument doc) =>
    ((_json(doc)['sequences'] as List).first as Map)['duration'];

Future<TimelinePlanResult> _applyViaRouter(
  TimelineCapabilityRouter router,
  TimelineEditPlan dryPlan,
) async {
  final preview = await router.execute(dryPlan);
  expect(preview.ok, isTrue, reason: 'dry-run failed: ${preview.error}');
  final token = router.approvalTokenFor(dryPlan);
  final applied = await router.execute(
    TimelineEditPlan(
      planId: dryPlan.planId,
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

Future<void> _applyPrompt(
  ({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) env,
  String prompt, {
  List<String>? selected,
}) async {
  final plan = buildAgentTimelinePlanFromIntent(
    prompt: prompt,
    document: env.port.current,
    selectedClipIds: selected,
  );
  await _applyViaRouter(env.router, plan);
}

TimelineEditPlan _plan(
  ProjectDocument doc,
  String prompt, {
  List<String>? selected,
  Q? playhead,
}) =>
    buildAgentTimelinePlanFromIntent(
      prompt: prompt,
      document: doc,
      selectedClipIds: selected,
      playhead: playhead,
    );

void main() {
  group('AG7 T1 group', () {
    test('group selected clips, fail closed cases, compound not taken, undo/redo', () async {
      final env = _createAg7Router();
      final before = env.port.current;

      final plan = _plan(before, '编组选中片段', selected: ['clip-v1', 'clip-v2']);
      expect(_cap(plan), 'timeline.clip.group');
      expect(_args(plan)['clipIds'], ['clip-v1', 'clip-v2']);
      expect(plan.mode, TimelinePlanMode.dryRun);

      final plan2 = _plan(before, '组合这两个片段', selected: ['clip-v2', 'clip-pip1']);
      expect(_cap(plan2), 'timeline.clip.group');
      expect(_args(plan2)['clipIds'], ['clip-v2', 'clip-pip1']);

      final mixed = _plan(before, 'group selected clips', selected: ['clip-v1', 'clip-a1']);
      expect(_cap(mixed), 'timeline.clip.group');
      expect(_args(mixed)['clipIds'], ['clip-v1', 'clip-a1']);

      expect(_cap(_plan(before, '编组选中片段', selected: ['clip-v1'])), 'timeline.intent.unrecognized');
      expect(_cap(_plan(before, '编组选中片段')), 'timeline.intent.unrecognized');
      expect(
        _cap(_plan(before, '编组选中片段', selected: ['clip-v1'], playhead: Q.of(1))),
        'timeline.intent.unrecognized',
      );

      final capEnv = _createAg7Router(withCaption: true);
      expect(
        _cap(_plan(capEnv.port.current, '编组选中片段', selected: ['clip-v1', 'cap-1'])),
        'timeline.intent.unrecognized',
      );

      expect(
        _cap(_plan(before, '创建复合片段', selected: ['clip-v1', 'clip-v2'])),
        isNot('timeline.clip.group'),
      );

      await _applyViaRouter(env.router, plan);
      final groups = _selectionGroups(env.port.current);
      expect(groups.length, 1);
      final gid = groups.single['id'];
      expect(_clip(env.port.current, 'clip-v1')!['selectionGroupId'], gid);
      expect(_clip(env.port.current, 'clip-v2')!['selectionGroupId'], gid);
      expect(_clip(env.port.current, 'clip-a1')!['selectionGroupId'], isNull);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_selectionGroups(env.port.current), isEmpty);
      expect(_clip(env.port.current, 'clip-v1')!['selectionGroupId'], isNull);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_selectionGroups(env.port.current).length, 1);
    });
  });

  group('AG7 T2 ungroup', () {
    test('ungroup selected grouped clips, across groups, ungrouped fails closed', () async {
      final env = _createAg7Router();
      await _applyPrompt(env, '编组选中片段', selected: ['clip-v1', 'clip-v2']);
      final gid = _selectionGroups(env.port.current).single['id'] as String;
      final doc = env.port.current;

      for (final prompt in ['取消组合', '取消编组', '解除组合', 'ungroup', '删除组合']) {
        final plan = _plan(doc, prompt, selected: ['clip-v1']);
        expect(_cap(plan), 'timeline.clip.ungroup', reason: prompt);
        expect(_args(plan)['groupIds'], [gid], reason: prompt);
      }

      expect(_cap(_plan(doc, '取消组合', selected: ['clip-v3'])), 'timeline.intent.unrecognized');
      expect(_cap(_plan(doc, '取消组合')), 'timeline.intent.unrecognized');

      await _applyPrompt(env, '取消组合', selected: ['clip-v2', 'clip-v3']);
      expect(_selectionGroups(env.port.current), isEmpty);
      expect(_clip(env.port.current, 'clip-v1')!['selectionGroupId'], isNull);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_selectionGroups(env.port.current).length, 1);

      final env2 = _createAg7Router();
      await _applyPrompt(env2, '编组选中片段', selected: ['clip-v1', 'clip-v2']);
      await _applyPrompt(env2, '编组选中片段', selected: ['clip-v3', 'clip-pip1']);
      final ids = [for (final g in _selectionGroups(env2.port.current)) g['id'] as String]..sort();
      expect(ids.length, 2);
      final two = _plan(env2.port.current, '解除编组', selected: ['clip-pip1', 'clip-v1']);
      expect(_cap(two), 'timeline.clip.ungroup');
      expect(_args(two)['groupIds'], ids);
      await _applyViaRouter(env2.router, two);
      expect(_selectionGroups(env2.port.current), isEmpty);
    });
  });

  group('AG7 T3 lift', () {
    test('lift keeps gap, plain delete and ripple delete unchanged, approval, linked closure', () async {
      final env = _createAg7Router(videoAudioStreams: 1);
      final before = env.port.current;

      for (final prompt in ['删除并保留空隙', '留空删除', '删除并留下空隙', '留下空隙删除', '提取删除', 'lift']) {
        final plan = _plan(before, prompt, selected: ['clip-v2']);
        expect(_cap(plan), 'timeline.clip.lift', reason: prompt);
        expect(_args(plan)['clipIds'], ['clip-v2'], reason: prompt);
      }
      final multi = _plan(before, '删除并保留空隙', selected: ['clip-v1', 'clip-v2']);
      expect(_cap(multi), 'timeline.clip.lift');
      expect(_args(multi)['clipIds'], ['clip-v1', 'clip-v2']);

      expect(_cap(_plan(before, '删除当前片段', selected: ['clip-v2'])), 'timeline.clip.delete');
      expect(_cap(_plan(before, '删除', selected: ['clip-v2'])), 'timeline.clip.delete');
      expect(_cap(_plan(before, 'delete clip', selected: ['clip-v2'])), 'timeline.clip.delete');
      expect(_cap(_plan(before, '波纹删除', selected: ['clip-v2'])), 'timeline.clip.rippleDelete');
      expect(_cap(_plan(before, '波纹删除并保留空隙', selected: ['clip-v2'])), isNot('timeline.clip.lift'));
      expect(_cap(_plan(before, '删除并保留空隙')), 'timeline.intent.unrecognized');

      final lift = _plan(before, '删除并保留空隙', selected: ['clip-v2']);
      final preview = await env.router.execute(lift);
      expect(preview.ok, isTrue, reason: '${preview.error}');
      expect(preview.approvalRequired, isTrue);
      final noToken = await env.router.execute(
        TimelineEditPlan(
          planId: 'lift-apply-no-token',
          expectedRevision: lift.expectedRevision,
          mode: TimelinePlanMode.apply,
          label: lift.label,
          steps: lift.steps,
        ),
      );
      expect(noToken.ok, isFalse);
      expect(noToken.error?.code, 'APPROVAL_REQUIRED');

      final durationBefore = _duration(before);
      await _applyViaRouter(env.router, lift);
      expect(_clip(env.port.current, 'clip-v2'), isNull);
      expect(_clip(env.port.current, 'clip-v3'), isNotNull);
      expect(_duration(env.port.current), durationBefore);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_clip(env.port.current, 'clip-v2'), isNotNull);

      // Linked closure: lifting a linked video also removes its linked audio
      // (existing LiftClips behavior, asserted as-is).
      final linked = _createAg7Router(videoAudioStreams: 1);
      await _applyPrompt(linked, '链接视频和音频', selected: ['clip-v1', 'clip-a1']);
      expect(_linkGroups(linked.port.current).length, 1);
      final liftLinked = _plan(linked.port.current, '删除并保留空隙', selected: ['clip-v1']);
      expect(_cap(liftLinked), 'timeline.clip.lift');
      expect(_args(liftLinked)['clipIds'], ['clip-v1']);
      await _applyViaRouter(linked.router, liftLinked);
      expect(_clip(linked.port.current, 'clip-v1'), isNull);
      expect(_clip(linked.port.current, 'clip-a1'), isNull);
    });
  });

  group('AG7 T4 extract audio', () {
    test('extract audio from one selected video clip', () async {
      final env = _createAg7Router(videoAudioStreams: 1);
      final before = env.port.current;

      final plan = _plan(before, '提取音频', selected: ['clip-v2']);
      expect(_cap(plan), 'timeline.audio.extract');
      expect(_args(plan)['videoClipId'], 'clip-v2');
      expect(_args(plan)['audioStreamId'], 'stream-v1-audio');
      expect(_args(plan).containsKey('syncLock'), isFalse);

      final en = _plan(before, 'extract audio', selected: ['clip-v2']);
      expect(_cap(en), 'timeline.audio.extract');
      expect(_cap(_plan(before, '分离音频', selected: ['clip-v2', 'clip-a1'])), 'timeline.audio.extract');

      expect(
        _cap(_plan(before, '提取音频', selected: ['clip-v2', 'clip-v3'])),
        'timeline.intent.unrecognized',
      );
      expect(_cap(_plan(before, '提取音频')), 'timeline.intent.unrecognized');
      expect(_cap(_plan(before, '提取音频', selected: ['clip-a1'])), 'timeline.intent.unrecognized');

      await _applyViaRouter(env.router, plan);
      final audioTracks = [for (final t in _tracks(env.port.current)) if (t['kind'] == 'audio') t];
      expect(audioTracks.length, 1);
      expect((audioTracks.single['items'] as List).length, 2);
      expect(_linkGroups(env.port.current).length, 1);
      expect(_clip(env.port.current, 'clip-v2')!['linkGroupId'], isNotNull);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_linkGroups(env.port.current), isEmpty);

      final multi = _createAg7Router(videoAudioStreams: 2);
      expect(
        _cap(_plan(multi.port.current, '提取音频', selected: ['clip-v2'])),
        'timeline.intent.unrecognized',
      );
      final named = _plan(multi.port.current, '提取音频 stream-v1-audio-2', selected: ['clip-v2']);
      expect(_cap(named), 'timeline.audio.extract');
      expect(_args(named)['audioStreamId'], 'stream-v1-audio-2');

      final none = _createAg7Router();
      final nonePlan = _plan(none.port.current, '提取音频', selected: ['clip-v2']);
      expect(_cap(nonePlan), 'timeline.audio.extract');
      expect(_args(nonePlan)['audioStreamId'], 'stream-v1');
      final hashBefore = jsonEncode(none.port.current.toJson());
      final failed = await none.router.execute(nonePlan);
      expect(failed.ok, isFalse);
      expect(failed.error?.code, 'AUDIO_STREAM_REQUIRED');
      expect(jsonEncode(none.port.current.toJson()), hashBefore);
    });

    test('existing document behavior: extract with no audio track creates one with syncLock true', () async {
      final env = _createAg7Router(videoAudioStreams: 1, noAudioTrack: true);
      expect([for (final t in _tracks(env.port.current)) if (t['kind'] == 'audio') t], isEmpty);
      final plan = _plan(env.port.current, '提取音频', selected: ['clip-v1']);
      expect(_cap(plan), 'timeline.audio.extract');
      expect(_args(plan).containsKey('syncLock'), isFalse);
      await _applyViaRouter(env.router, plan);
      final audioTracks = [for (final t in _tracks(env.port.current)) if (t['kind'] == 'audio') t];
      expect(audioTracks.length, 1);
      // Pre-existing studio_document behavior, not something AG7 enables.
      expect(audioTracks.single['syncLock'], isTrue);
    });
  });

  group('AG7 T5 link and unlink', () {
    test('link one video and one audio, unlink by link group', () async {
      final env = _createAg7Router(secondAudioClip: true);
      final before = env.port.current;

      final link = _plan(before, '链接视频和音频', selected: ['clip-v1', 'clip-a1']);
      expect(_cap(link), 'timeline.audio.link');
      expect(_args(link)['videoClipId'], 'clip-v1');
      expect(_args(link)['audioClipId'], 'clip-a1');
      final link2 = _plan(before, 'link video and audio', selected: ['clip-a1', 'clip-v1']);
      expect(_cap(link2), 'timeline.audio.link');
      expect(_args(link2)['videoClipId'], 'clip-v1');
      expect(_args(link2)['audioClipId'], 'clip-a1');

      expect(
        _cap(_plan(before, '链接视频和音频', selected: ['clip-v1', 'clip-v2'])),
        'timeline.intent.unrecognized',
      );
      expect(_cap(_plan(before, '链接视频和音频', selected: ['clip-v1'])), 'timeline.intent.unrecognized');
      expect(_cap(_plan(before, '链接视频和音频')), 'timeline.intent.unrecognized');
      final capEnv = _createAg7Router(withCaption: true);
      expect(
        _cap(_plan(capEnv.port.current, '链接视频和音频', selected: ['clip-v1', 'clip-a1', 'cap-1'])),
        'timeline.intent.unrecognized',
      );

      await _applyViaRouter(env.router, link);
      final lg = _linkGroups(env.port.current).single['id'] as String;
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_linkGroups(env.port.current), isEmpty);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_linkGroups(env.port.current).length, 1);

      final doc = env.port.current;
      for (final prompt in ['取消链接', '解除链接', '断开链接', 'unlink audio', 'unlink']) {
        final plan = _plan(doc, prompt, selected: ['clip-a1']);
        expect(_cap(plan), 'timeline.audio.unlink', reason: prompt);
        expect(_args(plan)['groupId'], lg, reason: prompt);
      }
      expect(_cap(_plan(doc, '取消链接', selected: ['clip-v2'])), 'timeline.intent.unrecognized');
      expect(_cap(_plan(doc, '取消链接')), 'timeline.intent.unrecognized');

      await _applyPrompt(env, '链接视频和音频', selected: ['clip-v3', 'clip-a2']);
      expect(_linkGroups(env.port.current).length, 2);
      expect(
        _cap(_plan(env.port.current, '取消链接', selected: ['clip-v1', 'clip-a2'])),
        'timeline.intent.unrecognized',
      );
      final unlink = _plan(env.port.current, '取消链接', selected: ['clip-v1', 'clip-a1']);
      expect(_cap(unlink), 'timeline.audio.unlink');
      expect(_args(unlink)['groupId'], lg);
      await _applyViaRouter(env.router, unlink);
      expect(_linkGroups(env.port.current).length, 1);
      expect(_clip(env.port.current, 'clip-v1'), isNotNull);
      expect(_clip(env.port.current, 'clip-a1'), isNotNull);
      expect(_clip(env.port.current, 'clip-a1')!['linkGroupId'], isNull);
    });
  });

  group('AG7 T6 background and zero regression', () {
    test('canvas background color routing', () async {
      final env = _createAg7Router();
      final before = env.port.current;

      final red = _plan(before, '背景色设为红色');
      expect(_cap(red), 'timeline.project.setBackgroundRgba');
      expect(_args(red)['rgba'], [1, 0, 0, 1]);
      expect(_args(red).containsKey('sequenceId'), isFalse);

      final hex = _plan(before, '画布背景 #336699');
      expect(_cap(hex), 'timeline.project.setBackgroundRgba');
      final rgba = (_args(hex)['rgba'] as List).cast<num>();
      expect(rgba[0], closeTo(0x33 / 255, 1e-9));
      expect(rgba[1], closeTo(0x66 / 255, 1e-9));
      expect(rgba[2], closeTo(0x99 / 255, 1e-9));
      expect(rgba[3], 1);

      final short = _plan(before, '背景颜色 #fff');
      expect(_cap(short), 'timeline.project.setBackgroundRgba');
      expect(_args(short)['rgba'], [1, 1, 1, 1]);

      expect(_args(_plan(before, 'background color blue'))['rgba'], [0, 0, 1, 1]);
      expect(_args(_plan(before, '画布颜色设为灰色'))['rgba'], [0.5, 0.5, 0.5, 1]);

      expect(_cap(_plan(before, '背景色设为红色和蓝色')), 'timeline.intent.unrecognized');
      expect(_cap(_plan(before, '换个背景')), 'timeline.intent.unrecognized');
      expect(_cap(_plan(before, '背景色')), 'timeline.intent.unrecognized');

      final transparent = _plan(before, '背景色设为透明');
      expect(_cap(transparent), 'timeline.project.setBackgroundRgba');
      expect(_args(transparent)['rgba'], [0, 0, 0, 0]);
      final hashBefore = jsonEncode(env.port.current.toJson());
      final rejected = await env.router.execute(transparent);
      expect(rejected.ok, isFalse);
      expect(rejected.error?.code, 'TIMELINE_BACKGROUND_UNSUPPORTED');
      expect(jsonEncode(env.port.current.toJson()), hashBefore);

      final hexAlpha = _plan(before, '背景色 #33669980');
      expect(_cap(hexAlpha), 'timeline.project.setBackgroundRgba');
      expect(((_args(hexAlpha)['rgba'] as List)[3] as num), closeTo(0x80 / 255, 1e-9));
      final rejectedAlpha = await env.router.execute(hexAlpha);
      expect(rejectedAlpha.ok, isFalse);
      expect(rejectedAlpha.error?.code, 'TIMELINE_BACKGROUND_UNSUPPORTED');

      // Caption wording is not taken over: current behavior preserved.
      final capBg = _plan(before, '字幕背景色设为黑色');
      expect(_cap(capBg), isNot('timeline.project.setBackgroundRgba'));

      final rename = _plan(before, '把工程改名为背景');
      expect(_cap(rename), 'timeline.project.rename');
      final caption = _plan(before, '添加字幕：你好世界');
      expect(_cap(caption), 'timeline.caption.set');

      await _applyViaRouter(env.router, red);
      expect(_background(env.port.current), [1, 0, 0, 1]);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_background(env.port.current), [0, 0, 0, 1]);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_background(env.port.current), [1, 0, 0, 1]);
    });

    test('paste is not fabricated and plain intents keep AG6 routing', () {
      final env = _createAg7Router();
      final doc = env.port.current;
      expect(_cap(_plan(doc, '粘贴', selected: ['clip-v1'])), isNot('timeline.clip.paste'));
      expect(_cap(_plan(doc, '降低音量 4dB')), 'timeline.audio.setClipGain');
    });
  });

  group('AG7 T7 static guard', () {
    test('agent_approval_diff_card.dart remains 100% Web-safe with no forbidden imports', () {
      final source = File('lib/agent_approval_diff_card.dart').readAsStringSync();
      final stripped = source
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      for (final forbidden in [
        'dart:io',
        'dart:ffi',
        'dart:html',
        'dart:isolate',
        'package:flutter/material.dart',
        'Color(0x',
      ]) {
        expect(stripped.contains(forbidden), isFalse, reason: forbidden);
      }
      final imports = source
          .split('\n')
          .where((line) => line.trimLeft().startsWith('import '))
          .map((line) => line.trim())
          .toList();
      expect(imports, [
        "import 'package:material_ui/material_ui.dart';",
        "import 'package:studio_agent/studio_agent.dart';",
        "import 'package:studio_contracts/studio_contracts.dart';",
        "import 'package:studio_document/studio_document.dart';",
        "import 'professional_nle_adapter.dart';",
        "import 'workbench_session.dart';",
        "import 'workbench_editing_bay_theme.dart';",
      ]);
    });
  });
}
