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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg10Router({
  bool rightHeadHandleMissing = false,
}) {
  var fixtureDoc = _buildAg8Fixture();
  if (rightHeadHandleMissing) {
    final d = fixtureDoc.toJson();
    final seq = (d['sequences'] as List).first as Map;
    for (final t in (seq['tracks'] as List).cast<Map>()) {
      for (final item in (t['items'] as List).cast<Map>()) {
        if (item['id'] == 'clip-v2') {
          (item['sourceRange'] as Map)['start'] = Q.of(0).toJson();
        }
      }
    }
    fixtureDoc = ProjectDocument.fromJson(d);
  }
  final port = MemoryTimelineEditPort(fixtureDoc, supportsCompound: true);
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

const _unrec = 'timeline.intent.unrecognized';
const _pair = ['clip-v1', 'clip-v2'];
const _iris = 'studio.fx/irisWipeTransition';
const _clock = 'studio.fx/clockWipeTransition';
const _luma = 'studio.fx/lumaWipe';

void _expectUnrecognized(ProjectDocument doc, String prompt, {List<String>? selected, Q? playhead}) {
  final plan = _plan(doc, prompt, selected: selected, playhead: playhead);
  expect(_cap(plan), _unrec, reason: '$prompt -> ${_cap(plan)}');
}

void main() {
  group('AG10 T1 iris wipe add', () {
    test('iris add, close / open mode, conflicting modes, apply, 1-step undo and redo', () async {
      final env = _createAg10Router();
      final before = env.port.current;
      final beforeContent = _content(before);

      final plan = _plan(before, '添加光圈擦除转场 1 秒', selected: _pair);
      expect(_cap(plan), 'timeline.transition.setIrisWipe');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);
      expect(_args(plan)['leftClipId'], 'clip-v1');
      expect(_args(plan)['rightClipId'], 'clip-v2');
      expect(_q(_args(plan)['before']) + _q(_args(plan)['after']), Q.of(1));
      expect(_q(_args(plan)['before']), Q(BigInt.one, BigInt.two));
      expect(_args(plan).containsKey('mode'), isFalse);
      expect(_args(plan).containsKey('syncLock'), isFalse);

      for (final prompt in ['iris wipe transition 1 s', 'add iris transition 1 s', '添加圆形擦除转场 1 秒']) {
        final en = _plan(before, prompt, selected: _pair);
        expect(_cap(en), 'timeline.transition.setIrisWipe', reason: prompt);
        expect(_q(_args(en)['before']) + _q(_args(en)['after']), Q.of(1), reason: prompt);
      }

      final close = _plan(before, '收合光圈擦除转场 12 帧', selected: _pair);
      expect(_cap(close), 'timeline.transition.setIrisWipe');
      expect(_args(close)['mode'], 'close');
      expect(_q(_args(close)['before']) + _q(_args(close)['after']),
          Q(BigInt.from(12), BigInt.from(30)));

      // 「关闭」 is an iris mode word, not a delete verb.
      final closed = _plan(before, '关闭光圈擦除转场 1 秒', selected: _pair);
      expect(_cap(closed), 'timeline.transition.setIrisWipe');
      expect(_args(closed)['mode'], 'close');

      final closeEn = _plan(before, 'iris close transition 1 s', selected: _pair);
      expect(_cap(closeEn), 'timeline.transition.setIrisWipe');
      expect(_args(closeEn)['mode'], 'close');

      final open = _plan(before, '中心展开圆形虹膜擦除 1 秒', selected: _pair);
      expect(_cap(open), 'timeline.transition.setIrisWipe');
      expect(_args(open)['mode'], 'open');

      _expectUnrecognized(before, '展开并收合光圈擦除转场 1 秒', selected: _pair);

      await _applyViaRouter(env.router, plan);
      final irises = _fx(env.port.current, _iris);
      expect(irises.length, 1);
      expect((irises.single['parameters'] as Map)['mode'], 'open');
      final afterContent = _content(env.port.current);
      expect(afterContent, isNot(beforeContent));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), beforeContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);

      final closeEnv = _createAg10Router();
      await _applyViaRouter(closeEnv.router, _plan(closeEnv.port.current, '收合光圈擦除转场 12 帧', selected: _pair));
      expect((_fx(closeEnv.port.current, _iris).single['parameters'] as Map)['mode'], 'close');
    });
  });

  group('AG10 T2 clock wipe add', () {
    test('clock add, counter-clockwise parsing, conflicting and linear directions', () async {
      final env = _createAg10Router();
      final doc = env.port.current;

      final plan = _plan(doc, '添加时钟擦除转场 1 秒', selected: _pair);
      expect(_cap(plan), 'timeline.transition.setClockWipe');
      expect(plan.steps.length, 1);
      expect(_args(plan)['leftClipId'], 'clip-v1');
      expect(_args(plan)['rightClipId'], 'clip-v2');
      expect(_q(_args(plan)['before']) + _q(_args(plan)['after']), Q.of(1));
      expect(_args(plan).containsKey('direction'), isFalse);

      for (final prompt in ['时钟划像转场 1 秒', '时钟转场 1 秒', 'clock wipe transition 1 s']) {
        expect(_cap(_plan(doc, prompt, selected: _pair)), 'timeline.transition.setClockWipe',
            reason: prompt);
      }

      final ccw = _plan(doc, '逆时针时钟擦除转场 1 秒', selected: _pair);
      expect(_cap(ccw), 'timeline.transition.setClockWipe');
      expect(_args(ccw)['direction'], 'counterClockwise');

      for (final prompt in [
        'counterclockwise clock wipe transition 1 s',
        'counter-clockwise clock wipe transition 1 s',
        'counter clockwise clock wipe transition 1 s',
      ]) {
        final p = _plan(doc, prompt, selected: _pair);
        expect(_cap(p), 'timeline.transition.setClockWipe', reason: prompt);
        expect(_args(p)['direction'], 'counterClockwise', reason: prompt);
      }

      final cw = _plan(doc, '顺时针时钟擦除转场 1 秒', selected: _pair);
      expect(_cap(cw), 'timeline.transition.setClockWipe');
      expect(_args(cw)['direction'], 'clockwise');
      final cwEn = _plan(doc, 'clockwise clock wipe transition 1 s', selected: _pair);
      expect(_cap(cwEn), 'timeline.transition.setClockWipe');
      expect(_args(cwEn)['direction'], 'clockwise');

      _expectUnrecognized(doc, '顺时针逆时针时钟擦除转场 1 秒', selected: _pair);
      for (final prompt in ['向左时钟擦除转场 1 秒', '向右时钟擦除转场 1 秒', '向上时钟擦除转场 1 秒', '向下时钟擦除转场 1 秒']) {
        _expectUnrecognized(doc, prompt, selected: _pair);
      }

      await _applyViaRouter(env.router, ccw);
      final clocks = _fx(env.port.current, _clock);
      expect(clocks.length, 1);
      expect((clocks.single['parameters'] as Map)['direction'], 'counterClockwise');
      final afterContent = _content(env.port.current);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), _content(doc));
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);
    });
  });

  group('AG10 T3 luma wipe requires explicit softness', () {
    test('explicit softness routes; missing, unlabelled, out-of-range or malformed softness fails closed', () async {
      final env = _createAg10Router();
      final doc = env.port.current;

      final plan = _plan(doc, '亮度擦除转场 1 秒 柔化 0.2', selected: _pair);
      expect(_cap(plan), 'timeline.transition.setLumaWipe');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);
      expect(_args(plan)['leftClipId'], 'clip-v1');
      expect(_args(plan)['rightClipId'], 'clip-v2');
      expect(_q(_args(plan)['before']) + _q(_args(plan)['after']), Q.of(1));
      expect(_args(plan)['softness'], 0.2);
      expect(_args(plan).containsKey('invert'), isFalse);

      for (final c in <(String, double)>[
        ('亮度擦除转场 1 秒 柔边 0.001', 0.001),
        ('亮度擦除转场 1 秒 柔化 0.5', 0.5),
        ('亮度划像转场 1 秒 羽化 0.3', 0.3),
        ('亮度转场 1 秒 softness: 0.25', 0.25),
        ('luma wipe transition 1 s softness = 0.1', 0.1),
        ('亮度擦除转场 1 秒 柔化为 0.4', 0.4),
      ]) {
        final p = _plan(doc, c.$1, selected: _pair);
        expect(_cap(p), 'timeline.transition.setLumaWipe', reason: c.$1);
        expect(_args(p)['softness'], c.$2, reason: c.$1);
      }

      final invert = _plan(doc, '反转亮度擦除转场 1 秒 柔化 0.2', selected: _pair);
      expect(_cap(invert), 'timeline.transition.setLumaWipe');
      expect(_args(invert)['invert'], isTrue);
      final invertEn = _plan(doc, 'invert luma wipe transition 1 s softness 0.2', selected: _pair);
      expect(_cap(invertEn), 'timeline.transition.setLumaWipe');
      expect(_args(invertEn)['invert'], isTrue);
      final noInvert = _plan(doc, '不反转亮度擦除转场 1 秒 柔化 0.2', selected: _pair);
      expect(_cap(noInvert), 'timeline.transition.setLumaWipe');
      expect(_args(noInvert)['invert'], isFalse);

      for (final prompt in [
        '亮度擦除转场 1 秒',
        'luma wipe transition 1 s',
        '亮度擦除转场 1 秒 0.2',
        '亮度擦除转场 1 秒 柔化',
        '亮度擦除转场 1 秒 柔化 0',
        '亮度擦除转场 1 秒 柔化 0.0005',
        '亮度擦除转场 1 秒 柔化 0.6',
        '亮度擦除转场 1 秒 柔化 1',
        '亮度擦除转场 1 秒 柔化 20%',
        '亮度擦除转场 柔化 2 帧',
        '亮度擦除转场 1 秒 柔化 0.2 柔边 0.3',
        '亮度擦除转场 1 秒 柔化 0.2 0.3',
      ]) {
        _expectUnrecognized(doc, prompt, selected: _pair);
      }

      await _applyViaRouter(env.router, plan);
      final lumas = _fx(env.port.current, _luma);
      expect(lumas.length, 1);
      expect((lumas.single['parameters'] as Map)['softness'], 0.2);
      final afterContent = _content(env.port.current);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), _content(doc));
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);
    });
  });

  group('AG10 T4 remove three wipe kinds', () {
    test('remove iris, clock and luma by effectId; missing type fails closed', () async {
      final cases = <(String, String, String, String)>[
        ('添加光圈擦除转场 1 秒', '删除光圈擦除转场', 'timeline.transition.removeIrisWipe', _iris),
        ('添加时钟擦除转场 1 秒', '移除时钟擦除转场', 'timeline.transition.removeClockWipe', _clock),
        ('亮度擦除转场 1 秒 柔化 0.2', '去掉亮度擦除转场', 'timeline.transition.removeLumaWipe', _luma),
      ];
      for (final c in cases) {
        final fresh = _createAg10Router();
        final empty = fresh.port.current;
        final missing = _plan(empty, c.$2, selected: _pair);
        expect(_cap(missing), _unrec, reason: c.$2);
        expect(_content(fresh.port.current), _content(empty));

        await _applyViaRouter(fresh.router, _plan(empty, c.$1, selected: _pair));
        final withFx = fresh.port.current;
        final fx = _fx(withFx, c.$4);
        expect(fx.length, 1, reason: c.$4);
        final remove = _plan(withFx, c.$2, selected: _pair);
        expect(_cap(remove), c.$3, reason: c.$2);
        expect(remove.steps.length, 1);
        expect(_args(remove)['effectId'], fx.single['id']);
        expect(_args(remove).keys.toList(), ['effectId']);

        final byPlayhead = _plan(withFx, c.$2, playhead: Q.of(4));
        expect(_cap(byPlayhead), c.$3, reason: c.$2);

        final withContent = _content(withFx);
        await _applyViaRouter(fresh.router, remove);
        expect(_fx(fresh.port.current, c.$4), isEmpty, reason: c.$4);
        await fresh.port.undo(expectedRevision: fresh.port.revision);
        expect(_content(fresh.port.current), withContent);
      }

      // English delete verb.
      final en = _createAg10Router();
      await _applyViaRouter(en.router, _plan(en.port.current, '添加光圈擦除转场 1 秒', selected: _pair));
      expect(_cap(_plan(en.port.current, 'remove iris wipe transition', selected: _pair)),
          'timeline.transition.removeIrisWipe');
    });
  });

  group('AG10 T5 duration and cut fail closed', () {
    test('missing duration, ambiguous cuts, non-adjacent or too many selections', () {
      final env = _createAg10Router();
      final doc = env.port.current;

      for (final prompt in [
        '添加光圈擦除转场',
        '添加光圈擦除转场 0 秒',
        '添加光圈擦除转场 0 帧',
        '添加时钟擦除转场',
        '亮度擦除转场 柔化 0.2',
      ]) {
        _expectUnrecognized(doc, prompt, selected: _pair);
      }

      // Two adjacent cuts (4s, 8s); no selection and playhead not on a cut.
      for (final prompt in ['添加光圈擦除转场 1 秒', '添加时钟擦除转场 1 秒', '亮度擦除转场 1 秒 柔化 0.2']) {
        _expectUnrecognized(doc, prompt, playhead: Q.of(1));
        _expectUnrecognized(doc, prompt);
      }

      // Playhead exactly on the unique cut at 4s resolves the pair.
      final atCut = _plan(doc, '添加光圈擦除转场 1 秒', playhead: Q.of(4));
      expect(_cap(atCut), 'timeline.transition.setIrisWipe');
      expect(_args(atCut)['leftClipId'], 'clip-v1');
      expect(_args(atCut)['rightClipId'], 'clip-v2');

      _expectUnrecognized(doc, '添加光圈擦除转场 1 秒', selected: ['clip-v1', 'clip-v3']);
      _expectUnrecognized(doc, '添加光圈擦除转场 1 秒',
          selected: ['clip-v1', 'clip-v2', 'clip-v3'], playhead: Q.of(4));

      final selNull = _plan(doc, '添加光圈擦除转场 1 秒', selected: ['clip-v2', 'clip-v3']);
      expect(_cap(selNull), 'timeline.transition.setIrisWipe');
      expect(_args(selNull)['leftClipId'], 'clip-v2');
      expect(_args(selNull)['rightClipId'], 'clip-v3');

      // Taken over but incomplete: never falls through to marker.set.
      _expectUnrecognized(doc, '添加光圈擦除转场标记', selected: _pair, playhead: Q.of(4));
    });
  });

  group('AG10 T6 type conflicts fail closed', () {
    test('mixed remaining-wipe, AG9 and dissolve wording never rewrites the transition', () {
      final env = _createAg10Router();
      final doc = env.port.current;
      for (final prompt in [
        '光圈推入转场 1 秒',
        '时钟擦除和光圈擦除 1 秒',
        '亮度擦除叠化 1 秒 柔化 0.2',
        '缩放转场光圈 1 秒',
        'iris wipe push transition 1 s',
        '闪白光圈擦除转场 1 秒',
        '时钟擦除 dissolve 1 秒',
      ]) {
        _expectUnrecognized(doc, prompt, selected: _pair);
      }
    });
  });

  group('AG10 T7 approval diff preview and document rejections', () {
    testWidgets('single-step dryRun shown inline without dialogs, apply reuses planId',
        (tester) async {
      final env = _createAg10Router();
      final plan = _plan(env.port.current, '添加光圈擦除转场 1 秒', selected: _pair);
      expect(_cap(plan), 'timeline.transition.setIrisWipe');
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
      expect(find.textContaining('添加光圈擦除转场 1 秒'), findsWidgets);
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
      expect(_fx(env.port.current, _iris).length, 1);
    });

    test('existing dissolve on the same pair and missing handles are refused inline', () async {
      final env = _createAg10Router();
      final dissolve = _plan(env.port.current, '添加叠化转场 1 秒', selected: _pair, playhead: Q.of(4));
      expect(_cap(dissolve), 'timeline.transition.setDissolve');
      await _applyViaRouter(env.router, dissolve);
      final withDissolve = _content(env.port.current);

      final iris = _plan(env.port.current, '添加光圈擦除转场 1 秒', selected: _pair);
      expect(_cap(iris), 'timeline.transition.setIrisWipe');
      final refused = await _executeViaRouter(env.router, iris);
      expect(refused.ok, isFalse);
      expect(refused.error?.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(_content(env.port.current), withDissolve);

      final noHandle = _createAg10Router(rightHeadHandleMissing: true);
      final handleBefore = _content(noHandle.port.current);
      final handlePlan = _plan(noHandle.port.current, '添加光圈擦除转场 1 秒', selected: _pair);
      expect(_cap(handlePlan), 'timeline.transition.setIrisWipe');
      final handleRefused = await _executeViaRouter(noHandle.router, handlePlan);
      expect(handleRefused.ok, isFalse);
      expect(handleRefused.error?.code, 'HANDLE_UNAVAILABLE');
      expect(_content(noHandle.port.current), handleBefore);
    });
  });

  group('AG10 T8 existing intents zero regression', () {
    test('AG9 transitions, wipe, dissolve, slide, scale, keyframe, caption, marker keep routing', () async {
      final env = _createAg10Router();
      final doc = env.port.current;

      expect(_cap(_plan(doc, '添加推入转场 1 秒', selected: _pair)), 'timeline.transition.setPush');
      expect(_cap(_plan(doc, '添加滑动转场 1 秒', selected: _pair)), 'timeline.transition.setSlide');
      expect(_cap(_plan(doc, '添加闪黑转场 1 秒', selected: _pair)), 'timeline.transition.setDipToColor');
      expect(_cap(_plan(doc, '添加缩放转场 1 秒', selected: _pair)), 'timeline.transition.setZoom');
      expect(_cap(_plan(doc, '擦除转场 1 秒', selected: _pair)), 'timeline.transition.setWipe');
      expect(_cap(_plan(doc, '添加叠化转场 1 秒', selected: _pair, playhead: Q.of(4))),
          'timeline.transition.setDissolve');
      expect(_cap(_plan(doc, '向右滑动 10 帧', selected: ['clip-v2'], playhead: Q.of(5))),
          'timeline.clip.slide');
      expect(_cap(_plan(doc, '缩放 120%', selected: ['clip-v1'], playhead: Q.of(1))),
          'timeline.clip.setTransform');
      expect(_cap(_plan(doc, '在播放头添加水平缩放关键帧 120%', selected: ['clip-v1'], playhead: Q.of(1))),
          'timeline.keyframe.setTransform');
      expect(_cap(_plan(doc, '添加字幕：光圈擦除转场', playhead: Q.of(1))), 'timeline.caption.set');
      expect(_cap(_plan(doc, '添加标记', playhead: Q.of(1))), 'timeline.marker.set');
      expect(_cap(_plan(doc, '时钟标记', playhead: Q.of(1))), 'timeline.marker.set');
      expect(_cap(_plan(doc, '亮度标记', playhead: Q.of(1))), 'timeline.marker.set');

      // 「删除擦除转场」 stays G1 removeWipe once a plain wipe exists.
      final wipeEnv = _createAg10Router();
      await _applyViaRouter(wipeEnv.router, _plan(wipeEnv.port.current, '擦除转场 1 秒', selected: _pair));
      expect(_cap(_plan(wipeEnv.port.current, '删除擦除转场', selected: _pair)),
          'timeline.transition.removeWipe');
    });
  });

  group('AG10 T9 static guard', () {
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
    });
  });
}
