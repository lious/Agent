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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg9Router({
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
const _ag9Caps = {
  'timeline.transition.setPush',
  'timeline.transition.removePush',
  'timeline.transition.setSlide',
  'timeline.transition.removeSlide',
  'timeline.transition.setDipToColor',
  'timeline.transition.removeDipToColor',
  'timeline.transition.setZoom',
  'timeline.transition.removeZoom',
};
void main() {
  group('AG9 T1 push transition add', () {
    test('push add, direction, ambiguous direction, apply, 1-step undo and redo', () async {
      final env = _createAg9Router();
      final before = env.port.current;
      final beforeContent = _content(before);

      final plan = _plan(before, '添加推入转场 1 秒', selected: _pair);
      expect(_cap(plan), 'timeline.transition.setPush');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);
      expect(_args(plan)['leftClipId'], 'clip-v1');
      expect(_args(plan)['rightClipId'], 'clip-v2');
      expect(_q(_args(plan)['before']) + _q(_args(plan)['after']), Q.of(1));
      expect(_args(plan).containsKey('direction'), isFalse);
      expect(_args(plan).containsKey('syncLock'), isFalse);

      final en = _plan(before, 'add push transition 1 s', selected: _pair);
      expect(_cap(en), 'timeline.transition.setPush');
      expect(_q(_args(en)['before']) + _q(_args(en)['after']), Q.of(1));

      final right = _plan(before, '向右推入转场 1 秒', selected: _pair);
      expect(_cap(right), 'timeline.transition.setPush');
      expect(_args(right)['direction'], 'right');

      final up = _plan(before, '向上推入转场 12 帧', selected: _pair);
      expect(_cap(up), 'timeline.transition.setPush');
      expect(_args(up)['direction'], 'up');
      expect(_q(_args(up)['before']) + _q(_args(up)['after']), Q(BigInt.from(12), BigInt.from(30)));

      final both = _plan(before, '向左向右推入转场 1 秒', selected: _pair);
      expect(_cap(both), _unrec);

      await _applyViaRouter(env.router, plan);
      final pushes = _fx(env.port.current, 'studio.fx/pushTransition');
      expect(pushes.length, 1);
      expect((pushes.single['parameters'] as Map)['direction'], 'left');
      final afterContent = _content(env.port.current);
      expect(afterContent, isNot(beforeContent));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), beforeContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);
    });
  });

  group('AG9 T2 slide transition add and AG5 zero regression', () {
    test('slide transition routes to setSlide, plain slide stays clip.slide', () async {
      final env = _createAg9Router();
      final doc = env.port.current;

      final slide = _plan(doc, '添加滑动转场 1 秒', selected: _pair);
      expect(_cap(slide), 'timeline.transition.setSlide');
      expect(_args(slide)['leftClipId'], 'clip-v1');
      expect(_args(slide)['rightClipId'], 'clip-v2');
      expect(_q(_args(slide)['before']) + _q(_args(slide)['after']), Q.of(1));
      expect(_args(slide).containsKey('direction'), isFalse);

      final en = _plan(doc, 'slide transition 500 ms', selected: _pair);
      expect(_cap(en), 'timeline.transition.setSlide');
      expect(_q(_args(en)['before']) + _q(_args(en)['after']), Q(BigInt.one, BigInt.from(2)));

      final up = _plan(doc, '向上滑动转场 12 帧', selected: _pair);
      expect(_cap(up), 'timeline.transition.setSlide');
      expect(_args(up)['direction'], 'up');

      await _applyViaRouter(env.router, slide);
      expect(_fx(env.port.current, 'studio.fx/slideTransition').length, 1);

      // AG5 clip.slide needs an explicit direction; 「滑动 10 帧」 without one is
      // already unrecognized in AG5. Either way plain 「滑动」 is not taken by L1.
      final plain = _plan(doc, '向右滑动 10 帧', selected: ['clip-v2'], playhead: Q.of(5));
      expect(_cap(plain), 'timeline.clip.slide');
      final plainEn = _plan(doc, 'slide right 10 frames', selected: ['clip-v2'], playhead: Q.of(5));
      expect(_cap(plainEn), 'timeline.clip.slide');
      final noDir = _plan(doc, '滑动 10 帧', selected: ['clip-v2'], playhead: Q.of(5));
      expect(_ag9Caps.contains(_cap(noDir)), isFalse);
      expect(_cap(noDir), _unrec);
    });
  });

  group('AG9 T3 dip to color transition', () {
    test('flash black, flash white, default color, conflicting and other colors', () async {
      final env = _createAg9Router();
      final doc = env.port.current;

      final black = _plan(doc, '添加闪黑转场 1 秒', selected: _pair);
      expect(_cap(black), 'timeline.transition.setDipToColor');
      expect(_args(black)['colorRgb'], [0, 0, 0]);
      expect(_q(_args(black)['before']) + _q(_args(black)['after']), Q.of(1));

      final white = _plan(doc, '添加闪白转场 1 秒', selected: _pair);
      expect(_cap(white), 'timeline.transition.setDipToColor');
      expect(_args(white)['colorRgb'], [255, 255, 255]);

      final dip = _plan(doc, 'dip to color transition 1 s', selected: _pair);
      expect(_cap(dip), 'timeline.transition.setDipToColor');
      expect(_args(dip).containsKey('colorRgb'), isFalse);

      final dipWhite = _plan(doc, 'white dip to color 1 s', selected: _pair);
      expect(_cap(dipWhite), 'timeline.transition.setDipToColor');
      expect(_args(dipWhite)['colorRgb'], [255, 255, 255]);

      for (final prompt in ['闪黑闪白转场 1 秒', '红色 dip to color transition 1 s', 'blue dip to color 1 s']) {
        expect(_cap(_plan(doc, prompt, selected: _pair)), _unrec, reason: prompt);
      }

      await _applyViaRouter(env.router, white);
      final dips = _fx(env.port.current, 'studio.fx/dipToColorTransition');
      expect(dips.length, 1);
      expect((dips.single['parameters'] as Map)['colorRgb'], [255, 255, 255]);
    });
  });

  group('AG9 T4 zoom transition and 2d zero regression', () {
    test('zoom transition routes to setZoom, plain scale stays clip.setTransform', () async {
      final env = _createAg9Router();
      final doc = env.port.current;

      final zoom = _plan(doc, '添加缩放转场 1 秒', selected: _pair);
      expect(_cap(zoom), 'timeline.transition.setZoom');
      expect(_args(zoom).containsKey('mode'), isFalse);
      expect(_q(_args(zoom)['before']) + _q(_args(zoom)['after']), Q.of(1));

      final out = _plan(doc, '拉远缩放转场 1 秒', selected: _pair);
      expect(_cap(out), 'timeline.transition.setZoom');
      expect(_args(out)['mode'], 'zoomOut');

      final zin = _plan(doc, 'zoom in zoom transition 1 s', selected: _pair);
      expect(_cap(zin), 'timeline.transition.setZoom');
      expect(_args(zin)['mode'], 'zoomIn');

      expect(_cap(_plan(doc, '推进并拉远缩放转场 1 秒', selected: _pair)), _unrec);

      await _applyViaRouter(env.router, out);
      final zooms = _fx(env.port.current, 'studio.fx/zoomTransition');
      expect(zooms.length, 1);
      expect((zooms.single['parameters'] as Map)['mode'], 'zoomOut');

      final plain = _plan(doc, '缩放 120%', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_cap(plain), 'timeline.clip.setTransform');
    });
  });
  group('AG9 T5 remove four transition kinds', () {
    test('remove push, slide, dip and zoom by effectId; missing type fails closed', () async {
      final cases = <(String, String, String, String)>[
        ('添加推入转场 1 秒', '删除推入转场', 'timeline.transition.removePush', 'studio.fx/pushTransition'),
        ('添加滑动转场 1 秒', '移除滑动转场', 'timeline.transition.removeSlide', 'studio.fx/slideTransition'),
        ('添加闪白转场 1 秒', '去掉闪白转场', 'timeline.transition.removeDipToColor', 'studio.fx/dipToColorTransition'),
        ('添加缩放转场 1 秒', '删除缩放转场', 'timeline.transition.removeZoom', 'studio.fx/zoomTransition'),
      ];
      for (final c in cases) {
        final fresh = _createAg9Router();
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

      // Routing never produces a foreign effectId; a hand-built remove naming a
      // slide effect as a push removal is refused by the document layer.
      final mixed = _createAg9Router();
      await _applyViaRouter(mixed.router, _plan(mixed.port.current, '添加滑动转场 1 秒', selected: _pair));
      final slideId = _fx(mixed.port.current, 'studio.fx/slideTransition').single['id'];
      final mixedBefore = _content(mixed.port.current);
      final foreign = TimelineEditPlan(
        planId: 'agent-plan-1',
        expectedRevision: mixed.port.revision,
        mode: TimelinePlanMode.dryRun,
        label: 'foreign',
        steps: [
          TimelinePlanStep(
            stepId: 's1-remove-push',
            capabilityId: 'timeline.transition.removePush',
            args: {'effectId': slideId},
          ),
        ],
      );
      final refused = await _executeViaRouter(mixed.router, foreign);
      expect(refused.ok, isFalse);
      expect(refused.error?.code, 'NOT_FOUND');
      expect(_content(mixed.port.current), mixedBefore);
    });
  });

  group('AG9 T6 duration and cut fail closed', () {
    test('missing duration, ambiguous cuts, non-adjacent or too many selections', () {
      final env = _createAg9Router();
      final doc = env.port.current;

      for (final prompt in ['添加推入转场', '添加推入转场 0 秒', '添加推入转场 0 帧', '添加滑动转场', '添加闪黑转场', '添加缩放转场']) {
        final plan = _plan(doc, prompt, selected: _pair);
        expect(_cap(plan), _unrec, reason: prompt);
      }

      // Two adjacent cuts (4s, 8s); no selection and playhead not on a cut.
      for (final prompt in ['添加推入转场 1 秒', '添加滑动转场 1 秒', '添加闪白转场 1 秒', '添加缩放转场 1 秒']) {
        expect(_cap(_plan(doc, prompt, playhead: Q.of(1))), _unrec, reason: prompt);
        expect(_cap(_plan(doc, prompt)), _unrec, reason: prompt);
      }

      // Playhead exactly on the unique cut at 4s resolves the pair.
      final atCut = _plan(doc, '添加推入转场 1 秒', playhead: Q.of(4));
      expect(_cap(atCut), 'timeline.transition.setPush');
      expect(_args(atCut)['leftClipId'], 'clip-v1');
      expect(_args(atCut)['rightClipId'], 'clip-v2');

      // Selected 2 but not adjacent.
      expect(_cap(_plan(doc, '添加推入转场 1 秒', selected: ['clip-v1', 'clip-v3'])), _unrec);
      // Selected 3.
      expect(
        _cap(_plan(doc, '添加推入转场 1 秒', selected: ['clip-v1', 'clip-v2', 'clip-v3'], playhead: Q.of(4))),
        _unrec,
      );
      // Selected adjacent pair with null playhead still routes.
      final selNull = _plan(doc, '添加推入转场 1 秒', selected: ['clip-v2', 'clip-v3']);
      expect(_cap(selNull), 'timeline.transition.setPush');
      expect(_args(selNull)['leftClipId'], 'clip-v2');
      expect(_args(selNull)['rightClipId'], 'clip-v3');

      // Two explicit types, or a type plus dissolve / wipe wording, fail closed.
      for (final prompt in ['添加推入转场和滑动转场 1 秒', '推入叠化转场 1 秒', '缩放转场擦除 1 秒']) {
        expect(_cap(_plan(doc, prompt, selected: _pair)), _unrec, reason: prompt);
      }
      // Taken over but incomplete: never falls through to marker.set.
      expect(_cap(_plan(doc, '添加推入转场标记', selected: _pair, playhead: Q.of(4))), _unrec);
    });
  });

  group('AG9 T7 approval diff preview and document rejections', () {
    testWidgets('single-step dryRun shown inline without dialogs, apply reuses planId',
        (tester) async {
      final env = _createAg9Router();
      final plan = _plan(env.port.current, '添加推入转场 1 秒', selected: _pair);
      expect(_cap(plan), 'timeline.transition.setPush');
      expect(plan.mode, TimelinePlanMode.dryRun);
      expect(plan.steps.length, 1);

      final preview = await env.router.execute(plan);
      expect(preview.ok, isTrue, reason: 'dry-run failed');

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
      expect(find.textContaining('添加推入转场 1 秒'), findsWidgets);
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
      expect(_fx(env.port.current, 'studio.fx/pushTransition').length, 1);
    });

    test('existing dissolve on the same pair and missing handles are refused inline', () async {
      final env = _createAg9Router();
      final dissolve = _plan(env.port.current, '添加叠化转场 1 秒', selected: _pair, playhead: Q.of(4));
      expect(_cap(dissolve), 'timeline.transition.setDissolve');
      await _applyViaRouter(env.router, dissolve);
      final withDissolve = _content(env.port.current);

      final push = _plan(env.port.current, '添加推入转场 1 秒', selected: _pair);
      expect(_cap(push), 'timeline.transition.setPush');
      final refused = await _executeViaRouter(env.router, push);
      expect(refused.ok, isFalse);
      expect(refused.error?.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(_content(env.port.current), withDissolve);

      final noHandle = _createAg9Router(rightHeadHandleMissing: true);
      final handleBefore = _content(noHandle.port.current);
      final handlePlan = _plan(noHandle.port.current, '添加推入转场 1 秒', selected: _pair);
      expect(_cap(handlePlan), 'timeline.transition.setPush');
      final handleRefused = await _executeViaRouter(noHandle.router, handlePlan);
      expect(handleRefused.ok, isFalse);
      expect(handleRefused.error?.code, 'HANDLE_UNAVAILABLE');
      expect(_content(noHandle.port.current), handleBefore);
    });
  });

  group('AG9 T8 existing intents zero regression', () {
    test('dissolve, bare transition, wipe, keyframe, caption, marker keep routing', () {
      final env = _createAg9Router();
      final doc = env.port.current;

      expect(_cap(_plan(doc, '添加叠化转场 1 秒', selected: _pair, playhead: Q.of(4))),
          'timeline.transition.setDissolve');
      expect(_cap(_plan(doc, '添加转场', selected: _pair, playhead: Q.of(4))),
          'timeline.transition.setDissolve');

      expect(_cap(_plan(doc, '擦除转场 1 秒', selected: _pair)), 'timeline.transition.setWipe');
      expect(_cap(_plan(doc, '删除擦除转场', selected: _pair)), _unrec);

      final kf = _plan(doc, '在播放头添加缩放关键帧 120%', selected: ['clip-v1'], playhead: Q.of(1));
      // AG8 K1 owns any prompt containing 关键帧; bare 「缩放关键帧」 is an
      // ambiguous channel in AG8 and fails closed there (unrecognized).
      expect(_ag9Caps.contains(_cap(kf)), isFalse);
      expect(_cap(kf), _unrec);
      final kfCh = _plan(doc, '在播放头添加水平缩放关键帧 120%', selected: ['clip-v1'], playhead: Q.of(1));
      expect(_ag9Caps.contains(_cap(kfCh)), isFalse);
      expect(_cap(kfCh), 'timeline.keyframe.setTransform');

      expect(_cap(_plan(doc, '添加字幕：推入转场', playhead: Q.of(1))), 'timeline.caption.set');
      expect(_cap(_plan(doc, '添加标记', playhead: Q.of(1))), 'timeline.marker.set');

      final luma = _plan(doc, '亮度擦除转场 1 秒', selected: _pair);
      expect(_ag9Caps.contains(_cap(luma)), isFalse);
      expect(_cap(luma), isNot('timeline.transition.setWipe'));
    });
  });

  group('AG9 T9 static guard', () {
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
