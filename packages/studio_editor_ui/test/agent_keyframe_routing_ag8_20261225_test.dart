import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';

ProjectDocument _buildAg8Fixture({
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg8Router({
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
  var fixtureDoc = _buildAg8Fixture(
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


Q _q(Object? raw) => Q.fromJson(Map<String, dynamic>.from(raw as Map));

String _content(ProjectDocument doc) {
  final j = doc.toJson()..remove('revision');
  return jsonEncode(j);
}

List<Map> _effectsOfType(ProjectDocument doc, String clipId, String type) {
  final clip = _clip(doc, clipId);
  if (clip == null) return const [];
  final ids = List<Object?>.from(clip['effectIds'] as List? ?? const []);
  return [
    for (final e in (_json(doc)['effects'] as List).cast<Map>())
      if (ids.contains(e['id']) && e['type'] == type) e,
  ];
}

List<Map> _keyframes(ProjectDocument doc, String clipId, String type) {
  final effects = _effectsOfType(doc, clipId, type);
  if (effects.isEmpty) return const [];
  return (effects.single['keyframes'] as List? ?? const []).cast<Map>();
}

Future<TimelinePlanResult> _applyPromptAt(
  ({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) env,
  String prompt, {
  List<String>? selected,
  Q? playhead,
}) async {
  final plan = _plan(env.port.current, prompt, selected: selected, playhead: playhead);
  return _applyViaRouter(env.router, plan);
}

const _unrec = 'timeline.intent.unrecognized';

void main() {
  group('AG8 T1 opacity keyframe set', () {
    test('opacity keyframe at playhead, apply, 1-step undo and redo', () async {
      final env = _createAg8Router();
      final before = env.port.current;
      final beforeContent = _content(before);

      final plan = _plan(before, '在播放头添加不透明度关键帧 50%',
          selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(plan), 'timeline.keyframe.setOpacity');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);
      expect(_args(plan)['clipId'], 'clip-v1');
      expect(_args(plan)['value'], 0.5);
      expect(_q(_args(plan)['localTime']), Q.of(1));
      expect(_args(plan).containsKey('interpolation'), isFalse);
      expect(_args(plan).containsKey('syncLock'), isFalse);

      final en = _plan(before, 'opacity keyframe 0.3',
          selected: ['clip-v1'], playhead: Q.of(2));
      expect(_cap(en), 'timeline.keyframe.setOpacity');
      expect(_args(en)['value'], 0.3);
      expect(_q(_args(en)['localTime']), Q.of(2));

      // clip-v2 starts at 4s: playhead 5s -> local 1s.
      final v2 = _plan(before, '在播放头打透明度关键帧 25%',
          selected: ['clip-v2'], playhead: Q.of(5));
      expect(_cap(v2), 'timeline.keyframe.setOpacity');
      expect(_args(v2)['clipId'], 'clip-v2');
      expect(_args(v2)['value'], 0.25);
      expect(_q(_args(v2)['localTime']), Q.of(1));

      await _applyViaRouter(env.router, plan);
      final kfs = _keyframes(env.port.current, 'clip-v1', 'opacity');
      expect(kfs.length, 1);
      final afterContent = _content(env.port.current);
      expect(afterContent, isNot(beforeContent));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), beforeContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);
    });
  });

  group('AG8 T2 opacity keyframe remove and zero regression', () {
    test('remove opacity keyframe, missing keyframe, marker wording, static opacity', () async {
      final env = _createAg8Router();
      await _applyPromptAt(env, '在播放头添加不透明度关键帧 50%',
          selected: ['clip-v1'], playhead: Q.of(1));
      expect(_keyframes(env.port.current, 'clip-v1', 'opacity').length, 1);
      final withKf = _content(env.port.current);

      final rm = _plan(env.port.current, '删除不透明度关键帧',
          selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(rm), 'timeline.keyframe.removeOpacity');
      expect(_args(rm)['clipId'], 'clip-v1');
      expect(_q(_args(rm)['localTime']), Q.of(1));
      expect(_args(rm).containsKey('value'), isFalse);

      for (final p in ['删掉不透明度关键帧', '移除透明度关键帧', 'remove opacity keyframe']) {
        expect(
          _cap(_plan(env.port.current, p, selected: ['clip-v1'], playhead: Q.of(1))),
          'timeline.keyframe.removeOpacity',
          reason: p,
        );
      }

      // No keyframe at 2s -> document layer KEYFRAME_NOT_FOUND, document unchanged.
      final missing = _plan(env.port.current, '删除不透明度关键帧',
          selected: ['clip-v1'], playhead: Q.of(2));
      expect(_cap(missing), 'timeline.keyframe.removeOpacity');
      final rejected = await env.router.execute(missing);
      expect(rejected.ok, isFalse);
      expect(rejected.error?.code, 'KEYFRAME_NOT_FOUND');
      expect(_content(env.port.current), withKf);

      final markerWording = _plan(env.port.current, '关键帧打点 不透明度 40%',
          selected: ['clip-v1'], playhead: Q.of(2));
      expect(_cap(markerWording), 'timeline.keyframe.setOpacity');
      expect(_args(markerWording)['value'], 0.4);

      // Without the keyframe word, static opacity routing is unchanged.
      final still = _plan(env.port.current, '不透明度 50%',
          selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(still), 'timeline.clip.setOpacity');

      await _applyViaRouter(env.router, rm);
      expect(_keyframes(env.port.current, 'clip-v1', 'opacity'), isEmpty);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), withKf);
    });
  });

  group('AG8 T3 transform keyframes', () {
    test('single-channel transform keyframes, bare scale fails closed', () async {
      final env = _createAg8Router();
      final doc = env.port.current;

      final rot = _plan(doc, '旋转关键帧 30 度', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(rot), 'timeline.keyframe.setTransform');
      expect(_args(rot)['clipId'], 'clip-v1');
      expect(_args(rot)['param'], 'rotationDeg');
      expect(_args(rot)['value'], 30);
      expect(_q(_args(rot)['localTime']), Q.of(1));

      final sx = _plan(doc, '水平缩放关键帧 120%', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(sx), 'timeline.keyframe.setTransform');
      expect(_args(sx)['param'], 'scaleX');
      expect(_args(sx)['value'], 1.2);

      final sy = _plan(doc, '垂直缩放关键帧 0.8 倍', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(sy), 'timeline.keyframe.setTransform');
      expect(_args(sy)['param'], 'scaleY');
      expect(_args(sy)['value'], 0.8);

      final tx = _plan(doc, '水平位置关键帧 -40', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(tx), 'timeline.keyframe.setTransform');
      expect(_args(tx)['param'], 'translateX');
      expect(_args(tx)['value'], -40);

      final ay = _plan(doc, '垂直锚点关键帧 0.25', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(ay), 'timeline.keyframe.setTransform');
      expect(_args(ay)['param'], 'anchorY');
      expect(_args(ay)['value'], 0.25);

      final rm = _plan(doc, '删除旋转关键帧', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(rm), 'timeline.keyframe.removeTransform');
      expect(_args(rm)['param'], 'rotationDeg');
      expect(_args(rm).containsKey('value'), isFalse);

      for (final p in ['缩放关键帧 120%', '位置关键帧 10', '锚点关键帧 0.5', 'scale keyframe 1.2']) {
        expect(_cap(_plan(doc, p, selected: ['clip-v1'], playhead: Q.of(1))), _unrec, reason: p);
      }
      // Two transform channels in one request -> fail closed (single step only).
      expect(
        _cap(_plan(doc, '水平缩放和垂直缩放关键帧 120%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      // Transform without a value -> fail closed.
      expect(_cap(_plan(doc, '旋转关键帧', selected: ['clip-v1'], playhead: Q.of(1))), _unrec);

      final still = _plan(doc, '旋转 30 度', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(still), 'timeline.clip.setTransform');

      await _applyViaRouter(env.router, rot);
      final kfs = _keyframes(env.port.current, 'clip-v1', 'transform2d');
      expect(kfs.length, 1);
      await _applyViaRouter(env.router, _plan(env.port.current, '删除旋转关键帧',
          selected: ['clip-v1'], playhead: Q.of(1)));
      expect(_keyframes(env.port.current, 'clip-v1', 'transform2d'), isEmpty);
    });
  });

  group('AG8 T4 gain keyframes', () {
    test('gain keyframes need explicit dB, plain gain keeps setClipGain', () async {
      final env = _createAg8Router();
      final doc = env.port.current;

      final g = _plan(doc, '音量关键帧 -6dB', selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(g), 'timeline.keyframe.setGain');
      expect(_args(g)['clipId'], 'clip-a1');
      expect(_args(g)['gainDb'], -6);
      expect(_q(_args(g)['localTime']), Q.of(1));

      final down = _plan(doc, '降低音量关键帧 3 分贝', selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(down), 'timeline.keyframe.setGain');
      expect(_args(down)['gainDb'], -3);

      final up = _plan(doc, '提高增益关键帧 2dB', selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(up), 'timeline.keyframe.setGain');
      expect(_args(up)['gainDb'], 2);

      final noDb = _plan(doc, 'gain keyframe', selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(noDb), _unrec);
      expect(_cap(_plan(doc, '音量关键帧', selected: ['clip-a1'], playhead: Q.of(1))), _unrec);
      expect(_cap(_plan(doc, '音量关键帧 3', selected: ['clip-a1'], playhead: Q.of(1))), _unrec);

      final rm = _plan(doc, '删除音量关键帧', selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(rm), 'timeline.keyframe.removeGain');
      expect(_args(rm)['clipId'], 'clip-a1');

      // Out of [-96, 12] still routes; document layer returns AUDIO_PARAMETER_RANGE.
      final outOfRange = _plan(doc, '音量关键帧 20dB', selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(outOfRange), 'timeline.keyframe.setGain');
      final rangeRejected = await env.router.execute(outOfRange);
      expect(rangeRejected.ok, isFalse);
      expect(rangeRejected.error?.code, 'AUDIO_PARAMETER_RANGE');

      final still = _plan(doc, '音量 -6dB', selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(still), 'timeline.audio.setClipGain');

      await _applyViaRouter(env.router, g);
      expect(_keyframes(env.port.current, 'clip-a1', 'gain').length, 1);
      await _applyViaRouter(env.router, _plan(env.port.current, '删除音量关键帧',
          selected: ['clip-a1'], playhead: Q.of(1)));
      expect(_keyframes(env.port.current, 'clip-a1', 'gain'), isEmpty);
    });
  });

  group('AG8 T5 target and time fail-closed', () {
    test('selection, playhead, ambiguous time, channel and value fail closed', () {
      final env = _createAg8Router();
      final doc = env.port.current;
      const p = '在播放头添加不透明度关键帧 50%';

      expect(_cap(_plan(doc, p, playhead: Q.of(1))), _unrec);
      expect(_cap(_plan(doc, p, selected: [], playhead: Q.of(1))), _unrec);
      expect(_cap(_plan(doc, p, selected: ['clip-v1', 'clip-v2'], playhead: Q.of(1))), _unrec);
      expect(_cap(_plan(doc, p, selected: ['no-such-clip'], playhead: Q.of(1))), _unrec);

      expect(_cap(_plan(doc, p, selected: ['clip-v1'])), _unrec);
      // Playhead outside the selected clip (clip-v1 spans [0, 4]).
      expect(_cap(_plan(doc, p, selected: ['clip-v1'], playhead: Q.of(5))), _unrec);

      expect(
        _cap(_plan(doc, '在 2 秒处添加不透明度关键帧 50%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      expect(
        _cap(_plan(doc, '在第 30 帧添加不透明度关键帧 50%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      expect(_cap(_plan(doc, '在播放头添加关键帧', selected: ['clip-v1'], playhead: Q.of(1))), _unrec);
      expect(_cap(_plan(doc, '关键帧打点', selected: ['clip-v1'], playhead: Q.of(1))), _unrec);
      expect(_cap(_plan(doc, '添加不透明度关键帧', selected: ['clip-v1'], playhead: Q.of(1))), _unrec);
      expect(
        _cap(_plan(doc, '缓动 添加不透明度关键帧 20%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      expect(
        _cap(_plan(doc, '保持 线性 添加不透明度关键帧 20%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      // Opacity and gain channels together -> fail closed.
      expect(
        _cap(_plan(doc, '不透明度 音量关键帧 50%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      // Raster (crop) keyframes are left to a later slice.
      expect(
        _cap(_plan(doc, '裁剪关键帧 10%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      // Out-of-range opacity fails closed at routing.
      expect(
        _cap(_plan(doc, '不透明度关键帧 150%', selected: ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
    });
  });

  group('AG8 T6 explicit local time and document-layer rejection', () {
    test('explicit local time, clip end, unsupported clip kind, off-grid time', () async {
      final env = _createAg8Router();
      final doc = env.port.current;

      final f15 = _plan(doc, '在片段内第 15 帧添加不透明度关键帧 0.4', selected: ['clip-v1']);
      expect(_cap(f15), 'timeline.keyframe.setOpacity');
      expect(_args(f15)['value'], 0.4);
      expect(_q(_args(f15)['localTime']), Q(BigInt.from(15), BigInt.from(30)));

      final sec = _plan(doc, '在片段内 1.5 秒添加不透明度关键帧 60%',
          selected: ['clip-v1'], playhead: Q.of(9));
      expect(_cap(sec), 'timeline.keyframe.setOpacity');
      expect(_q(_args(sec)['localTime']), Q(BigInt.from(3), BigInt.from(2)));

      final local = _plan(doc, 'local 500 ms opacity keyframe 0.2', selected: ['clip-v1']);
      expect(_cap(local), 'timeline.keyframe.setOpacity');
      expect(_q(_args(local)['localTime']), Q(BigInt.from(1), BigInt.from(2)));

      // Two explicit local times -> fail closed.
      expect(
        _cap(_plan(doc, '片段内 1 秒 和 局部 2 秒 添加不透明度关键帧 50%', selected: ['clip-v1'])),
        _unrec,
      );

      // Playhead exactly at clip end (4s) is allowed: localTime = duration.
      final end = _plan(doc, '在播放头添加不透明度关键帧 50%', selected: ['clip-v1'], playhead: Q.of(4));
      expect(_cap(end), 'timeline.keyframe.setOpacity');
      expect(_q(_args(end)['localTime']), Q.of(4));

      // Audio clip + opacity keyframe routes as-is; document rejects.
      final audioOpacity = _plan(doc, '在播放头添加不透明度关键帧 50%',
          selected: ['clip-a1'], playhead: Q.of(1));
      expect(_cap(audioOpacity), 'timeline.keyframe.setOpacity');
      final beforeContent = _content(doc);
      final unsupported = await env.router.execute(audioOpacity);
      expect(unsupported.ok, isFalse);
      expect(unsupported.error?.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(_content(env.port.current), beforeContent);

      // Video clip + gain keyframe likewise surfaces UNSUPPORTED_EDIT_TECHNIQUE.
      final videoGain = _plan(doc, '音量关键帧 -6dB', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(videoGain), 'timeline.keyframe.setGain');
      final unsupportedGain = await env.router.execute(videoGain);
      expect(unsupportedGain.ok, isFalse);
      expect(unsupportedGain.error?.code, 'UNSUPPORTED_EDIT_TECHNIQUE');

      // Off frame grid: never silently quantized.
      final offGrid = _plan(doc, '在片段内 0.01 秒添加不透明度关键帧 50%', selected: ['clip-v1']);
      expect(_cap(offGrid), 'timeline.keyframe.setOpacity');
      expect(_q(_args(offGrid)['localTime']), Q(BigInt.from(1), BigInt.from(100)));
      final offGridRejected = await env.router.execute(offGrid);
      expect(offGridRejected.ok, isFalse);
      expect(offGridRejected.error?.code, 'KEYFRAME_NOT_ON_FRAME');
      expect(_content(env.port.current), beforeContent);

      // Off 48000 Hz sample grid for gain keyframes.
      final offSample = _plan(doc, '局部 0.00001 秒 音量关键帧 -6dB', selected: ['clip-a1']);
      expect(_cap(offSample), 'timeline.keyframe.setGain');
      expect(_q(_args(offSample)['localTime']), Q(BigInt.from(1), BigInt.from(100000)));
      final offSampleRejected = await env.router.execute(offSample);
      expect(offSampleRejected.ok, isFalse);
      expect(offSampleRejected.error?.code, 'KEYFRAME_NOT_ON_SAMPLE');
      expect(_content(env.port.current), beforeContent);
    });
  });

  group('AG8 T7 approval diff preview and interpolation', () {
    testWidgets('hold interpolation, single-step dryRun shown inline, apply reuses planId',
        (tester) async {
      final env = _createAg8Router();
      final doc = env.port.current;

      final hold = _plan(doc, '保持插值 添加不透明度关键帧 20%',
          selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(hold), 'timeline.keyframe.setOpacity');
      expect(_args(hold)['interpolation'], 'hold');
      expect(_args(hold)['value'], 0.2);

      final linear = _plan(doc, '线性插值 添加不透明度关键帧 20%',
          selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(linear), 'timeline.keyframe.setOpacity');
      expect(_args(linear).containsKey('interpolation'), isFalse);

      final holdRot = _plan(doc, 'hold 旋转关键帧 -15 度',
          selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(holdRot), 'timeline.keyframe.setTransform');
      expect(_args(holdRot)['interpolation'], 'hold');
      expect(_args(holdRot)['value'], -15);

      expect(hold.mode, TimelinePlanMode.dryRun);
      expect(hold.steps.length, 1);

      final preview = await env.router.execute(hold);
      expect(preview.ok, isTrue, reason: 'dry-run failed: PREVIEW');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AgentTimelinePlanApprovalCard(plan: hold, result: preview),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
      expect(find.textContaining('保持插值 添加不透明度关键帧 20%'), findsWidgets);
      expect(find.text('1 步'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);

      final token = env.router.approvalTokenFor(hold);
      final applied = await env.router.execute(
        TimelineEditPlan(
          planId: hold.planId,
          expectedRevision: hold.expectedRevision,
          mode: TimelinePlanMode.apply,
          label: hold.label,
          approvalToken: token,
          steps: hold.steps,
        ),
      );
      expect(applied.ok, isTrue, reason: 'apply failed');
      final kfs = _keyframes(env.port.current, 'clip-v1', 'opacity');
      expect(kfs.length, 1);
      expect(kfs.single['interpolation'], 'hold');
    });
  });

  group('AG8 T8 existing intents zero regression', () {
    test('caption, marker, delete, group, background keep existing routing', () {
      final env = _createAg8Router();
      final doc = env.port.current;
      expect(_cap(_plan(doc, '添加字幕：你好世界')), 'timeline.caption.set');
      expect(_cap(_plan(doc, '添加字幕：关键帧')), 'timeline.caption.set');
      expect(_cap(_plan(doc, '添加标记', playhead: Q.of(1))), 'timeline.marker.set');
      expect(_cap(_plan(doc, '删除当前片段', selected: ['clip-v1'], playhead: Q.of(1))),
          'timeline.clip.delete');
      expect(_cap(_plan(doc, '编组选中片段', selected: ['clip-v1', 'clip-v2'])),
          'timeline.clip.group');
      expect(_cap(_plan(doc, '背景色设为红色')), 'timeline.project.setBackgroundRgba');
    });
  });

  group('AG8 T9 static guard', () {
    test('agent_approval_diff_card.dart remains 100% Web-safe with no new imports', () {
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
        'showDialog',
        'AlertDialog',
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
