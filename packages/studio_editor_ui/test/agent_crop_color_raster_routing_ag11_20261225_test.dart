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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg11Router({
  bool lockVideoTrack = false,
}) {
  final port = MemoryTimelineEditPort(
    _buildAg8Fixture(lockVideoTrack: lockVideoTrack),
    supportsCompound: true,
  );
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  return (port: port, router: router);
}

String _cap(TimelineEditPlan plan) =>
    plan.steps.length == 1 ? plan.steps.single.capabilityId : 'multi';
Map<String, Object?> _args(TimelineEditPlan plan) => plan.steps.single.args;

Map<String, dynamic> _json(ProjectDocument doc) => doc.toJson();

Future<TimelinePlanResult> _executeViaRouter(
  TimelineCapabilityRouter router,
  TimelineEditPlan dryPlan,
) async {
  final preview = await router.execute(dryPlan);
  if (!preview.ok) return preview;
  final token = router.approvalTokenFor(dryPlan);
  return router.execute(
    TimelineEditPlan(
      planId: dryPlan.planId,
      expectedRevision: dryPlan.expectedRevision,
      mode: TimelinePlanMode.apply,
      label: dryPlan.label,
      approvalToken: token,
      steps: dryPlan.steps,
    ),
  );
}

Future<TimelinePlanResult> _applyViaRouter(
  TimelineCapabilityRouter router,
  TimelineEditPlan dryPlan,
) async {
  final applied = await _executeViaRouter(router, dryPlan);
  expect(applied.ok, isTrue,
      reason: 'apply failed: ${applied.error?.code} ${applied.error?.message}');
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

List<Map> _fx(ProjectDocument doc, String type) => [
      for (final e in (_json(doc)['effects'] as List? ?? const []).cast<Map>())
        if (e['type'] == type) e,
    ];

Map _params(ProjectDocument doc, String type) =>
    _fx(doc, type).single['parameters'] as Map;

void _expectNum(Object? actual, num expected, String reason) {
  expect(actual, isA<num>(), reason: reason);
  expect((actual as num).toDouble(), closeTo(expected.toDouble(), 1e-9), reason: reason);
}

void _expectUnrecognized(ProjectDocument doc, String prompt,
    {List<String>? selected, Q? playhead}) {
  final plan = _plan(doc, prompt, selected: selected, playhead: playhead);
  expect(_cap(plan), _unrec, reason: '$prompt -> ${_cap(plan)}');
}

const _unrec = 'timeline.intent.unrecognized';
const _v1 = ['clip-v1'];
final _ph = Q.of(1);

void main() {
  group('AG11 T1 static crop', () {
    test('crop edges, percent and normalized values, reset, apply, 1-step undo and redo', () async {
      final env = _createAg11Router();
      final doc = env.port.current;
      final beforeContent = _content(doc);

      final plan = _plan(doc, '画面裁剪左边 10%', selected: _v1, playhead: _ph);
      expect(_cap(plan), 'timeline.effect.setCrop');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);
      expect(_args(plan)['clipId'], 'clip-v1');
      _expectNum(_args(plan)['left'], 0.1, 'left');
      for (final k in ['top', 'right', 'bottom', 'syncLock']) {
        expect(_args(plan).containsKey(k), isFalse, reason: k);
      }

      final norm = _plan(doc, '裁剪左边 0.1', selected: _v1);
      expect(_cap(norm), 'timeline.effect.setCrop');
      _expectNum(_args(norm)['left'], 0.1, 'normalized left');

      final en = _plan(doc, 'crop left 10% right 90%', selected: _v1);
      expect(_cap(en), 'timeline.effect.setCrop');
      _expectNum(_args(en)['left'], 0.1, 'en left');
      _expectNum(_args(en)['right'], 0.9, 'en right');
      expect(_args(en).containsKey('top'), isFalse);
      expect(_args(en).containsKey('bottom'), isFalse);

      final tb = _plan(doc, '裁剪上边 12% 下边 88%', selected: _v1);
      expect(_cap(tb), 'timeline.effect.setCrop');
      _expectNum(_args(tb)['top'], 0.12, 'top');
      _expectNum(_args(tb)['bottom'], 0.88, 'bottom');
      expect(_args(tb).containsKey('left'), isFalse);

      final sep = _plan(doc, '裁剪左侧：20%，右侧=80%', selected: _v1);
      expect(_cap(sep), 'timeline.effect.setCrop');
      _expectNum(_args(sep)['left'], 0.2, 'sep left');
      _expectNum(_args(sep)['right'], 0.8, 'sep right');

      for (final prompt in ['无裁剪', '重置裁剪', '恢复裁剪']) {
        final reset = _plan(doc, prompt, selected: _v1);
        expect(_cap(reset), 'timeline.effect.setCrop', reason: prompt);
        _expectNum(_args(reset)['left'], 0, prompt);
        _expectNum(_args(reset)['top'], 0, prompt);
        _expectNum(_args(reset)['right'], 1, prompt);
        _expectNum(_args(reset)['bottom'], 1, prompt);
      }

      await _applyViaRouter(env.router, plan);
      final crops = _fx(env.port.current, 'crop');
      expect(crops.length, 1);
      final p = _params(env.port.current, 'crop');
      _expectNum(p['left'], 0.1, 'applied left');
      _expectNum(p['right'], 1, 'merged right');
      final afterContent = _content(env.port.current);
      expect(afterContent, isNot(beforeContent));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), beforeContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);

      // Second static crop only writes the given edge; the other edges keep
      // their current values through the compiler merge.
      final second = _plan(env.port.current, '裁剪右边 90%', selected: _v1);
      expect(_cap(second), 'timeline.effect.setCrop');
      await _applyViaRouter(env.router, second);
      final p2 = _params(env.port.current, 'crop');
      _expectNum(p2['left'], 0.1, 'kept left');
      _expectNum(p2['right'], 0.9, 'new right');
    });
  });

  group('AG11 T2 static basic color', () {
    test('exposure, contrast, saturation, reset, percent exposure fails closed', () async {
      final env = _createAg11Router();
      final doc = env.port.current;
      final beforeContent = _content(doc);

      final plan = _plan(doc, '曝光 +1', selected: _v1, playhead: _ph);
      expect(_cap(plan), 'timeline.effect.setColorBasic');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);
      expect(_args(plan)['clipId'], 'clip-v1');
      _expectNum(_args(plan)['exposureStops'], 1, 'exposure');
      expect(_args(plan).containsKey('contrast'), isFalse);
      expect(_args(plan).containsKey('saturation'), isFalse);

      final stops = _plan(doc, '曝光 -0.5 档', selected: _v1);
      expect(_cap(stops), 'timeline.effect.setColorBasic');
      _expectNum(_args(stops)['exposureStops'], -0.5, 'negative stops');

      final ev = _plan(doc, 'exposure +1.5 EV', selected: _v1);
      expect(_cap(ev), 'timeline.effect.setColorBasic');
      _expectNum(_args(ev)['exposureStops'], 1.5, 'EV');

      final contrast = _plan(doc, '对比度 120%', selected: _v1);
      expect(_cap(contrast), 'timeline.effect.setColorBasic');
      _expectNum(_args(contrast)['contrast'], 1.2, 'contrast pct');
      expect(_args(contrast).containsKey('exposureStops'), isFalse);

      final sat = _plan(doc, '饱和度 0.8', selected: _v1);
      expect(_cap(sat), 'timeline.effect.setColorBasic');
      _expectNum(_args(sat)['saturation'], 0.8, 'saturation');

      final combo = _plan(doc, '调色 曝光 1 对比度 1.1 饱和度 90%', selected: _v1);
      expect(_cap(combo), 'timeline.effect.setColorBasic');
      _expectNum(_args(combo)['exposureStops'], 1, 'combo exposure');
      _expectNum(_args(combo)['contrast'], 1.1, 'combo contrast');
      _expectNum(_args(combo)['saturation'], 0.9, 'combo saturation');

      for (final prompt in ['重置调色', '恢复默认调色']) {
        final reset = _plan(doc, prompt, selected: _v1);
        expect(_cap(reset), 'timeline.effect.setColorBasic', reason: prompt);
        _expectNum(_args(reset)['exposureStops'], 0, prompt);
        _expectNum(_args(reset)['contrast'], 1, prompt);
        _expectNum(_args(reset)['saturation'], 1, prompt);
      }

      _expectUnrecognized(doc, '曝光 20%', selected: _v1);
      _expectUnrecognized(doc, '对比度 -0.5', selected: _v1);
      _expectUnrecognized(doc, '调色', selected: _v1);
      _expectUnrecognized(doc, '重置调色 曝光 1', selected: _v1);

      await _applyViaRouter(env.router, plan);
      final p = _params(env.port.current, 'colorBasic');
      _expectNum(p['exposureStops'], 1, 'applied exposure');
      _expectNum(p['contrast'], 1, 'default contrast');
      _expectNum(p['saturation'], 1, 'default saturation');
      final afterContent = _content(env.port.current);
      expect(afterContent, isNot(beforeContent));
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), beforeContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);
    });
  });

  group('AG11 T3 crop raster keyframes', () {
    test('add at playhead, hold with explicit local time, remove, missing edge and ease fail closed', () async {
      final env = _createAg11Router();
      final doc = env.port.current;
      final beforeContent = _content(doc);

      final plan = _plan(doc, '在播放头添加裁剪左边关键帧 10%', selected: _v1, playhead: _ph);
      expect(_cap(plan), 'timeline.keyframe.setRasterEffect');
      expect(plan.steps.length, 1);
      expect(_args(plan)['clipId'], 'clip-v1');
      expect(_args(plan)['effectType'], 'crop');
      expect(_args(plan)['param'], 'left');
      _expectNum(_args(plan)['value'], 0.1, 'kf value');
      expect(_q(_args(plan)['localTime']), Q.of(1));
      expect(_args(plan).containsKey('interpolation'), isFalse);

      final hold = _plan(doc, '保持 片段内 2 秒 裁剪右边关键帧 90%', selected: _v1, playhead: _ph);
      expect(_cap(hold), 'timeline.keyframe.setRasterEffect');
      expect(_args(hold)['param'], 'right');
      _expectNum(_args(hold)['value'], 0.9, 'hold value');
      expect(_q(_args(hold)['localTime']), Q.of(2));
      expect(_args(hold)['interpolation'], 'hold');

      final linear = _plan(doc, '线性 裁剪上边关键帧 0.2', selected: ['clip-v2'], playhead: Q.of(5));
      expect(_cap(linear), 'timeline.keyframe.setRasterEffect');
      expect(_args(linear)['clipId'], 'clip-v2');
      expect(_args(linear)['param'], 'top');
      _expectNum(_args(linear)['value'], 0.2, 'linear value');
      expect(_q(_args(linear)['localTime']), Q.of(1));
      expect(_args(linear).containsKey('interpolation'), isFalse);

      final remove = _plan(doc, '删除裁剪左边关键帧', selected: _v1, playhead: _ph);
      expect(_cap(remove), 'timeline.keyframe.removeRasterEffect');
      expect(_args(remove)['effectType'], 'crop');
      expect(_args(remove)['param'], 'left');
      expect(_q(_args(remove)['localTime']), Q.of(1));
      expect(_args(remove).containsKey('value'), isFalse);

      _expectUnrecognized(doc, '裁剪关键帧 10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '缓动 裁剪左边关键帧 10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '保持 线性 裁剪左边关键帧 10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '裁剪左边 右边关键帧 10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '在播放头添加裁剪左边关键帧', selected: _v1, playhead: _ph);

      await _applyViaRouter(env.router, plan);
      final crops = _fx(env.port.current, 'crop');
      expect(crops.length, 1);
      expect((crops.single['keyframes'] as List).length, 1);
      final afterContent = _content(env.port.current);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), beforeContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);

      final rm = _plan(env.port.current, '删除裁剪左边关键帧', selected: _v1, playhead: _ph);
      expect(_cap(rm), 'timeline.keyframe.removeRasterEffect');
      await _applyViaRouter(env.router, rm);
      final removedContent = _content(env.port.current);
      expect(removedContent, isNot(afterContent));
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), removedContent);
    });
  });

  group('AG11 T4 color raster keyframes', () {
    test('exposure and contrast keyframes, remove saturation, unmarked time and null playhead fail closed', () async {
      final env = _createAg11Router();
      final doc = env.port.current;

      final plan = _plan(doc, '在播放头添加曝光关键帧 +1', selected: _v1, playhead: _ph);
      expect(_cap(plan), 'timeline.keyframe.setRasterEffect');
      expect(_args(plan)['clipId'], 'clip-v1');
      expect(_args(plan)['effectType'], 'colorBasic');
      expect(_args(plan)['param'], 'exposureStops');
      _expectNum(_args(plan)['value'], 1, 'exposure kf');
      expect(_q(_args(plan)['localTime']), Q.of(1));
      expect(_args(plan).containsKey('interpolation'), isFalse);

      final contrast = _plan(doc, '对比度关键帧 120%', selected: _v1, playhead: _ph);
      expect(_cap(contrast), 'timeline.keyframe.setRasterEffect');
      expect(_args(contrast)['effectType'], 'colorBasic');
      expect(_args(contrast)['param'], 'contrast');
      _expectNum(_args(contrast)['value'], 1.2, 'contrast kf');

      final satKf = _plan(doc, '调色饱和度关键帧 80% 片段内 30 帧', selected: _v1);
      expect(_cap(satKf), 'timeline.keyframe.setRasterEffect');
      expect(_args(satKf)['param'], 'saturation');
      _expectNum(_args(satKf)['value'], 0.8, 'saturation kf');
      expect(_q(_args(satKf)['localTime']), Q.of(1));

      final remove = _plan(doc, '删除饱和度关键帧', selected: _v1, playhead: _ph);
      expect(_cap(remove), 'timeline.keyframe.removeRasterEffect');
      expect(_args(remove)['effectType'], 'colorBasic');
      expect(_args(remove)['param'], 'saturation');

      _expectUnrecognized(doc, '2 秒 曝光关键帧 +1', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '在播放头添加曝光关键帧 +1', selected: _v1);
      _expectUnrecognized(doc, '曝光关键帧 20%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '调色关键帧 1', selected: _v1, playhead: _ph);

      await _applyViaRouter(env.router, plan);
      expect((_fx(env.port.current, 'colorBasic').single['keyframes'] as List).length, 1);
    });
  });

  group('AG11 T5 target and parameter fail closed', () {
    test('selection, missing values, duplicates, reset conflicts and static deletes', () {
      final doc = _createAg11Router().port.current;
      _expectUnrecognized(doc, '画面裁剪左边 10%', playhead: _ph);
      _expectUnrecognized(doc, '画面裁剪左边 10%', selected: const [], playhead: _ph);
      _expectUnrecognized(doc, '画面裁剪左边 10%', selected: ['clip-v1', 'clip-v2'], playhead: _ph);
      _expectUnrecognized(doc, '画面裁剪左边 10%', selected: ['clip-a1'], playhead: _ph);
      _expectUnrecognized(doc, '曝光 +1', selected: ['clip-a1'], playhead: _ph);
      _expectUnrecognized(doc, '在播放头添加裁剪左边关键帧 10%', selected: ['clip-pip1', 'clip-v1'], playhead: _ph);

      _expectUnrecognized(doc, '画面裁剪', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '裁剪左边', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '裁剪左边 10', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '裁剪左边 10% 左边 20%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '裁剪左边 -10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '无裁剪 左边 10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '曝光 1 曝光 2', selected: _v1, playhead: _ph);

      for (final prompt in ['删除裁剪', '去掉调色', '移除裁剪']) {
        _expectUnrecognized(doc, prompt, selected: _v1, playhead: _ph);
      }
    });
  });

  group('AG11 T6 type conflicts fail closed', () {
    test('crop plus color, LUT, mask and speed curve wording', () {
      final doc = _createAg11Router().port.current;
      _expectUnrecognized(doc, '裁剪并调色 左边 10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '裁剪左边关键帧 加 LUT', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '蒙版裁剪左边 10%', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '滤镜 曝光 +1', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '曲线变速 裁剪左边 10%', selected: _v1, playhead: _ph);
    });
  });

  group('AG11 T7 approval diff preview and document rejections', () {
    testWidgets('single-step dryRun shown inline without dialogs, apply reuses planId',
        (tester) async {
      final env = _createAg11Router();
      final plan = _plan(env.port.current, '画面裁剪左边 10%', selected: _v1, playhead: _ph);
      expect(_cap(plan), 'timeline.effect.setCrop');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);

      final preview = await env.router.execute(plan);
      expect(preview.ok, isTrue, reason: 'dry-run failed: ${preview.error?.code}');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AgentTimelinePlanApprovalCard(plan: plan, result: preview),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
      expect(find.textContaining('画面裁剪左边 10%'), findsWidgets);
      expect(find.text('1 步'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);

      final token = env.router.approvalTokenFor(plan);
      final applied = await env.router.execute(
        TimelineEditPlan(
          planId: plan.planId,
          expectedRevision: plan.expectedRevision,
          mode: TimelinePlanMode.apply,
          label: plan.label,
          approvalToken: token,
          steps: plan.steps,
        ),
      );
      expect(applied.ok, isTrue, reason: 'apply failed');
      expect(_fx(env.port.current, 'crop').length, 1);
    });

    test('document layer rejections leave the document unchanged', () async {
      final env = _createAg11Router();
      final before = _content(env.port.current);

      final cropRange = _plan(env.port.current, '裁剪左边 90% 右边 10%', selected: _v1);
      expect(_cap(cropRange), 'timeline.effect.setCrop');
      final cropRefused = await _executeViaRouter(env.router, cropRange);
      expect(cropRefused.ok, isFalse);
      expect(cropRefused.error?.code, 'CROP_RANGE');
      expect(_content(env.port.current), before);

      final colorRange = _plan(env.port.current, '曝光 9', selected: _v1);
      expect(_cap(colorRange), 'timeline.effect.setColorBasic');
      final colorRefused = await _executeViaRouter(env.router, colorRange);
      expect(colorRefused.ok, isFalse);
      expect(colorRefused.error?.code, 'COLOR_BASIC_RANGE');
      expect(_content(env.port.current), before);

      final missing = _plan(env.port.current, '删除裁剪左边关键帧', selected: _v1, playhead: _ph);
      expect(_cap(missing), 'timeline.keyframe.removeRasterEffect');
      final missingRefused = await _executeViaRouter(env.router, missing);
      expect(missingRefused.ok, isFalse);
      expect(missingRefused.error?.code, 'KEYFRAME_NOT_FOUND');
      expect(_content(env.port.current), before);

      final locked = _createAg11Router(lockVideoTrack: true);
      final lockedBefore = _content(locked.port.current);
      final lockedPlan = _plan(locked.port.current, '画面裁剪左边 10%', selected: _v1);
      expect(_cap(lockedPlan), 'timeline.effect.setCrop');
      final lockedRefused = await _executeViaRouter(locked.router, lockedPlan);
      expect(lockedRefused.ok, isFalse);
      expect(lockedRefused.error?.code, 'FIELD_LOCKED');
      expect(_content(locked.port.current), lockedBefore);
    });
  });

  group('AG11 T8 existing intents zero regression', () {
    test('trim phrases, marker, caption, AG8 keyframes, visual, wipes and delete keep routing', () {
      final doc = _createAg11Router().port.current;

      final trimIn = _cap(_plan(doc, '裁掉开头到播放头', selected: _v1, playhead: Q.of(2)));
      final trimOut = _cap(_plan(doc, '裁掉播放头到结尾', selected: _v1, playhead: Q.of(2)));
      expect(trimIn, 'timeline.clip.trim', reason: 'trim in -> $trimIn');
      expect(trimOut, 'timeline.clip.trim', reason: 'trim out -> $trimOut');

      expect(_cap(_plan(doc, '添加标记 裁剪', playhead: _ph)), 'timeline.marker.set');
      expect(_cap(_plan(doc, '添加字幕：画面裁剪左边 10%', selected: _v1, playhead: _ph)),
          'timeline.caption.set');
      expect(_cap(_plan(doc, '在播放头添加不透明度关键帧 20%', selected: _v1, playhead: _ph)),
          'timeline.keyframe.setOpacity');
      expect(_cap(_plan(doc, '在播放头添加水平缩放关键帧 120%', selected: _v1, playhead: _ph)),
          'timeline.keyframe.setTransform');
      _expectUnrecognized(doc, '裁剪关键帧 10%', selected: _v1, playhead: _ph);
      expect(_cap(_plan(doc, '缩放 120%', selected: _v1, playhead: _ph)), 'timeline.clip.setTransform');
      expect(_cap(_plan(doc, '不透明度 50%', selected: _v1, playhead: _ph)), 'timeline.clip.setOpacity');
      expect(_cap(_plan(doc, '添加光圈擦除转场 1 秒', selected: ['clip-v1', 'clip-v2'])),
          'timeline.transition.setIrisWipe');
      expect(_cap(_plan(doc, '添加推入转场 1 秒', selected: ['clip-v1', 'clip-v2'])),
          'timeline.transition.setPush');
      expect(_cap(_plan(doc, '删除', selected: _v1, playhead: _ph)), 'timeline.clip.delete');
      // Bare edge words without a crop word do not take over N1.
      expect(_cap(_plan(doc, '左边 10%', selected: _v1, playhead: _ph)), isNot('timeline.effect.setCrop'));
    });
  });

  group('AG11 T9 static guard', () {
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
        'showModalBottomSheet',
        'Color(0x',
        'DateTime.now',
        'Timer.',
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
      // N1 (AG11) sits after the caption branch and before K1 (AG8).
      final caption = source.indexOf('capabilityId: \'timeline.caption.set\'');
      final n1 = source.indexOf('// N1 (AG11)');
      final k1 = source.indexOf('// K1 (AG8)');
      if (n1 >= 0) {
        expect(caption < n1 && n1 < k1, isTrue);
      }
    });
  });
}
