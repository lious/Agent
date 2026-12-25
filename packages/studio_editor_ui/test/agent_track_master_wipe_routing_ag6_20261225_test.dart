import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';

ProjectDocument _buildAg6Fixture({
  int fpsN = 30,
  int fpsD = 1,
  bool gapBeforeV3 = false,
  bool lockVideoTrack = false,
  bool audioMuted = false,
  bool audioSolo = false,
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg6Router({
  int fpsN = 30,
  int fpsD = 1,
  bool gapBeforeV3 = false,
  bool lockVideoTrack = false,
  bool audioMuted = false,
  bool audioSolo = false,
}) {
  final port = MemoryTimelineEditPort(
    _buildAg6Fixture(
      fpsN: fpsN,
      fpsD: fpsD,
      gapBeforeV3: gapBeforeV3,
      lockVideoTrack: lockVideoTrack,
      audioMuted: audioMuted,
      audioSolo: audioSolo,
    ),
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

Map<String, dynamic> _master(ProjectDocument doc) {
  final json = doc.toJson();
  final seq = (json['sequences'] as List).first as Map;
  final masterId = seq['masterBusId'];
  for (final bus in (json['audioBuses'] as List).cast<Map>()) {
    if (bus['id'] == masterId) return Map<String, dynamic>.from(bus);
  }
  throw StateError('master missing');
}

Q _q(Object? raw) => Q.fromJson(Map<String, dynamic>.from(raw as Map));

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
  group('AG6 T1 master bus', () {
    test('master gain, relative gain, mute, pan, and clip gain fallback', () async {
      final env = _createAg6Router();
      final before = env.port.current;

      final setPlan = buildAgentTimelinePlanFromIntent(
        prompt: '主音量设为 -6dB',
        document: before,
      );
      expect(_cap(setPlan), 'timeline.audio.setMaster');
      expect(_args(setPlan)['gainDb'], -6);
      expect(_args(setPlan).containsKey('pan'), isFalse);
      expect(_args(setPlan).containsKey('muted'), isFalse);
      expect(_args(setPlan).containsKey('solo'), isFalse);

      await _applyViaRouter(env.router, setPlan);
      expect(_master(env.port.current)['gainDb'], -6);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_master(env.port.current)['gainDb'], 0);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_master(env.port.current)['gainDb'], -6);

      final rel = buildAgentTimelinePlanFromIntent(
        prompt: '主音量降低 3dB',
        document: env.port.current,
      );
      expect(_cap(rel), 'timeline.audio.setMaster');
      expect(_args(rel)['gainDb'], -9);

      final mute = buildAgentTimelinePlanFromIntent(
        prompt: '全局静音',
        document: before,
      );
      expect(_cap(mute), 'timeline.audio.setMaster');
      expect(_args(mute)['muted'], isTrue);
      expect(_args(mute).containsKey('gainDb'), isFalse);

      final pan = buildAgentTimelinePlanFromIntent(
        prompt: '主总线声像偏左 50%',
        document: before,
      );
      expect(_cap(pan), 'timeline.audio.setMaster');
      expect(_args(pan)['pan'], -0.5);

      for (final prompt in ['主音量 3dB', '主音量调大一点', '主音量设为 20dB']) {
        final plan = buildAgentTimelinePlanFromIntent(prompt: prompt, document: before);
        expect(_cap(plan), 'timeline.intent.unrecognized', reason: prompt);
      }

      final clipGain = buildAgentTimelinePlanFromIntent(
        prompt: '降低音量 4dB',
        document: before,
      );
      expect(_cap(clipGain), 'timeline.audio.setClipGain');
    });
  });

  group('AG6 T2 track add and remove', () {
    test('add audio/video tracks and fail closed on missing or caption kind', () {
      final doc = _createAg6Router().port.current;
      final audio = buildAgentTimelinePlanFromIntent(prompt: '新增音频轨', document: doc);
      expect(_cap(audio), 'timeline.track.add');
      expect(_args(audio)['kind'], 'audio');
      expect(_args(audio).containsKey('order'), isFalse);
      expect(_args(audio).containsKey('trackId'), isFalse);
      expect(_args(audio).containsKey('syncLock'), isFalse);

      final video = buildAgentTimelinePlanFromIntent(prompt: '添加视频轨道', document: doc);
      expect(_cap(video), 'timeline.track.add');
      expect(_args(video)['kind'], 'video');

      for (final prompt in ['新增轨道', '新增音频视频轨道', '新增字幕轨']) {
        final plan = buildAgentTimelinePlanFromIntent(prompt: prompt, document: doc);
        expect(_cap(plan), 'timeline.intent.unrecognized', reason: prompt);
      }
    });

    test('remove selected pip track, content policy, ambiguity, and clip delete', () async {
      final env = _createAg6Router();
      final doc = env.port.current;
      final remove = buildAgentTimelinePlanFromIntent(
        prompt: '删除轨道',
        document: doc,
        selectedClipIds: const ['clip-pip1'],
      );
      expect(_cap(remove), 'timeline.track.remove');
      expect(_args(remove)['trackId'], 'track-video-pip');
      expect(_args(remove).containsKey('contentPolicy'), isFalse);
      final preview = await env.router.execute(remove);
      expect(preview.ok, isFalse);
      expect(preview.error?.code, 'INVALID_TRACK_STATE');

      final forced = buildAgentTimelinePlanFromIntent(
        prompt: '删除轨道并连同内容',
        document: doc,
        selectedClipIds: const ['clip-pip1'],
      );
      expect(_cap(forced), 'timeline.track.remove');
      expect(_args(forced)['contentPolicy'], 'removeContents');
      final forcedPreview = await env.router.execute(forced);
      expect(forcedPreview.ok, isTrue, reason: 'forced remove dry-run failed: ${forcedPreview.error}');
      expect(forcedPreview.approvalRequired, isTrue);

      final ambiguous = buildAgentTimelinePlanFromIntent(prompt: '删除轨道', document: doc);
      expect(_cap(ambiguous), 'timeline.intent.unrecognized');

      final clipDelete = buildAgentTimelinePlanFromIntent(
        prompt: '删除当前片段',
        document: doc,
        playhead: Q.of(1),
      );
      expect(_cap(clipDelete), 'timeline.clip.delete');
    });
  });

  group('AG6 T3 lock and caption-track guard', () {
    test('lock audio track, unlock main video, reject sync lock and hide', () {
      final doc = _createAg6Router().port.current;
      final lock = buildAgentTimelinePlanFromIntent(prompt: '锁定音频轨 1', document: doc);
      expect(_cap(lock), 'timeline.track.setState');
      expect(_args(lock)['trackId'], 'track-audio-1');
      expect(_args(lock)['locked'], isTrue);
      expect(_args(lock).containsKey('syncLock'), isFalse);

      final unlock = buildAgentTimelinePlanFromIntent(prompt: '解锁主视频轨', document: doc);
      expect(_cap(unlock), 'timeline.track.setState');
      expect(_args(unlock)['trackId'], 'track-video-main');
      expect(_args(unlock)['locked'], isFalse);

      for (final prompt in ['同步锁定音频轨', '隐藏轨道']) {
        final plan = buildAgentTimelinePlanFromIntent(prompt: prompt, document: doc);
        expect(_cap(plan), 'timeline.intent.unrecognized', reason: prompt);
      }
    });

    test('caption track lock does not insert a caption, normal caption still writes', () {
      final doc = _createAg6Router().port.current;
      final lock = buildAgentTimelinePlanFromIntent(prompt: '锁定字幕轨', document: doc);
      expect(_cap(lock), 'timeline.track.setState');
      expect(_args(lock)['trackId'], 'track-caption-main');
      expect(_args(lock)['locked'], isTrue);
      expect(_args(lock).containsKey('syncLock'), isFalse);

      final caption = buildAgentTimelinePlanFromIntent(prompt: '添加字幕：你好世界', document: doc);
      expect(_cap(caption), 'timeline.caption.set');
    });
  });

  group('AG6 T4 track mute and solo', () {
    test('audio mute keeps solo, cancel solo keeps muted, visual tracks refuse', () async {
      final env = _createAg6Router(audioMuted: false, audioSolo: true);
      final doc = env.port.current;
      final mute = buildAgentTimelinePlanFromIntent(prompt: '音频轨静音', document: doc);
      expect(_cap(mute), 'timeline.track.setAudioState');
      expect(_args(mute)['trackId'], 'track-audio-1');
      expect(_args(mute)['muted'], isTrue);
      expect(_args(mute)['solo'], isTrue);

      final unsolo = buildAgentTimelinePlanFromIntent(prompt: '取消音频轨独奏', document: doc);
      expect(_cap(unsolo), 'timeline.track.setAudioState');
      expect(_args(unsolo)['solo'], isFalse);
      expect(_args(unsolo)['muted'], isFalse);

      final english = buildAgentTimelinePlanFromIntent(prompt: 'mute audio track', document: doc);
      expect(_cap(english), 'timeline.track.setAudioState');

      for (final prompt in ['主视频轨静音', '字幕轨独奏']) {
        final plan = buildAgentTimelinePlanFromIntent(prompt: prompt, document: doc);
        expect(_cap(plan), 'timeline.track.setVisualMuteSolo', reason: prompt);
        final result = await env.router.execute(plan);
        expect(result.error?.code, 'FEATURE_NOT_IMPLEMENTED', reason: prompt);
        expect(env.port.current.revision, doc.revision);
      }
    });
  });

  group('AG6 T5 wipe and no fallback', () {
    test('set wipe direction, frames, defaults, and fail closed cases', () async {
      final env = _createAg6Router();
      final doc = env.port.current;
      final wipe = buildAgentTimelinePlanFromIntent(
        prompt: '添加 1 秒向右擦除转场',
        document: doc,
        selectedClipIds: const ['clip-v1', 'clip-v2'],
      );
      expect(_cap(wipe), 'timeline.transition.setWipe');
      expect(_args(wipe)['direction'], 'right');
      expect(_args(wipe)['leftClipId'], 'clip-v1');
      expect(_args(wipe)['rightClipId'], 'clip-v2');
      final before = _q(_args(wipe)['before']);
      final after = _q(_args(wipe)['after']);
      expect(before + after, Q.of(1));

      await _applyViaRouter(env.router, wipe);
      final effects = (env.port.current.toJson()['effects'] as List).cast<Map>();
      expect(effects.where((e) => e['type'] == 'studio.fx/wipeTransition').length, 1);

      final remove = buildAgentTimelinePlanFromIntent(
        prompt: '删除擦除转场',
        document: env.port.current,
        selectedClipIds: const ['clip-v1', 'clip-v2'],
      );
      expect(_cap(remove), 'timeline.transition.removeWipe');
      expect(_args(remove).containsKey('effectId'), isTrue);
      expect(_args(remove).containsKey('transitionId'), isFalse);

      final noDir = buildAgentTimelinePlanFromIntent(
        prompt: '添加 1 秒擦除转场',
        document: doc,
        selectedClipIds: const ['clip-v1', 'clip-v2'],
      );
      expect(_cap(noDir), 'timeline.transition.setWipe');
      expect(_args(noDir).containsKey('direction'), isFalse);

      for (final fps in [(30, 1), (30000, 1001)]) {
        final fpsEnv = _createAg6Router(fpsN: fps.$1, fpsD: fps.$2);
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: '添加 15 帧擦除转场',
          document: fpsEnv.port.current,
          selectedClipIds: const ['clip-v1', 'clip-v2'],
        );
        expect(_cap(plan), 'timeline.transition.setWipe');
        final rate = FrameRate(fps.$1, fps.$2);
        final total = rate.frameTime(BigInt.from(15));
        final b = _q(_args(plan)['before']);
        final a = _q(_args(plan)['after']);
        expect(b + a, total);
        expect(rate.quantize(b, Rounding.tiesToEven), b);
        expect(rate.quantize(a, Rounding.tiesToEven), a);
      }

      for (final prompt in ['添加擦除转场', '添加 1 秒向左向右擦除转场', '添加 1 秒羽化擦除转场']) {
        final plan = buildAgentTimelinePlanFromIntent(
          prompt: prompt,
          document: doc,
          selectedClipIds: const ['clip-v1', 'clip-v2'],
        );
        expect(_cap(plan), 'timeline.intent.unrecognized', reason: prompt);
      }

      final dissolveRemove = buildAgentTimelinePlanFromIntent(prompt: '删除叠化转场', document: doc);
      expect(_cap(dissolveRemove), isNot('timeline.transition.removeWipe'));
      final dissolveSet = buildAgentTimelinePlanFromIntent(
        prompt: '添加叠化转场',
        document: doc,
        playhead: Q.of(4),
        selectedClipIds: const ['clip-v1', 'clip-v2'],
      );
      expect(_cap(dissolveSet), 'timeline.transition.setDissolve');
      final luma = buildAgentTimelinePlanFromIntent(
        prompt: '添加 1 秒亮度擦除',
        document: doc,
        selectedClipIds: const ['clip-v1', 'clip-v2'],
      );
      expect(_cap(luma), isNot('timeline.transition.setWipe'));
    });
  });

  group('AG6 T6 static guard', () {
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
        'package:flutter/material.dart',
      ]) {
        expect(stripped.contains(forbidden), isFalse, reason: forbidden);
      }
    });
  });
}
