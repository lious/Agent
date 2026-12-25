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

const _maskA =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _maskB =
    'sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _missingHash =
    'sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';

Map<String, Object?> _maskBlob(String hash, String name) => {
      'hash': hash,
      'bytes': '256',
      'mime': 'image/png',
      'packagePath': 'assets/$name.png',
      'role': 'mask',
    };

/// AG11 fixture. Mask blobs are registered later through timeline.mask.set
/// with inline blob metadata, because an unreferenced role 'mask' blob is
/// refused by admission (PROXY_RESOURCE_UNREFERENCED).
ProjectDocument _buildAg12Fixture({bool lockVideoTrack = false}) =>
    _buildAg8Fixture(lockVideoTrack: lockVideoTrack);

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg12Router({
  bool lockVideoTrack = false,
}) {
  final port = MemoryTimelineEditPort(
    _buildAg12Fixture(lockVideoTrack: lockVideoTrack),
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

TimelineEditPlan _direct(ProjectDocument doc, String capabilityId, Map<String, Object?> args) =>
    TimelineEditPlan(
      planId: 'ag12-seed-${capabilityId.replaceAll('.', '-')}-${doc.revision}',
      expectedRevision: doc.revision,
      mode: TimelinePlanMode.dryRun,
      label: 'seed $capabilityId',
      steps: [TimelinePlanStep(stepId: 's1-seed', capabilityId: capabilityId, args: args)],
    );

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

/// Seeds a mask on [clipId] directly through the capability router.
Future<void> _seedMask(
  ({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) env,
  String clipId, {
  String blobHash = _maskA,
  bool invert = false,
  bool enabled = true,
}) async {
  await _applyViaRouter(
    env.router,
    _direct(env.port.current, 'timeline.mask.set', {
      'clipId': clipId,
      'blobHash': blobHash,
      'blob': _maskBlob(blobHash, 'seed'),
      'invert': invert,
      'enabled': enabled,
    }),
  );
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

List<Map> _masks(ProjectDocument doc, String clipId) {
  final j = _json(doc);
  Map? clip;
  for (final t in ((j['sequences'] as List).first['tracks'] as List).cast<Map>()) {
    for (final item in (t['items'] as List).cast<Map>()) {
      if (item['id'] == clipId) clip = item;
    }
  }
  final ids = (clip?['effectIds'] as List? ?? const []).toSet();
  return [
    for (final e in (j['effects'] as List? ?? const []).cast<Map>())
      if (e['type'] == 'mask' && ids.contains(e['id'])) e,
  ];
}

Map _maskParams(ProjectDocument doc, String clipId) =>
    _masks(doc, clipId).single['parameters'] as Map;

List<double> _nums(Object? raw) =>
    [for (final v in raw as List) (v as num).toDouble()];

void _expectMatrix(Object? actual, List<double> expected, String reason) {
  final got = _nums(actual);
  expect(got.length, 6, reason: reason);
  for (var i = 0; i < 6; i++) {
    expect(got[i], closeTo(expected[i], 1e-9), reason: '$reason [$i]');
  }
}

void _expectUnrecognized(ProjectDocument doc, String prompt,
    {List<String>? selected, Q? playhead}) {
  final plan = _plan(doc, prompt, selected: selected, playhead: playhead);
  expect(_cap(plan), _unrec, reason: '$prompt -> ${_cap(plan)}');
}

const _unrec = 'timeline.intent.unrecognized';
const _v1 = ['clip-v1'];
final _ph = Q.of(1);
const _identity = [1.0, 0.0, 0.0, 1.0, 0.0, 0.0];

void main() {
  group('AG12 T1 set mask', () {
    test('add, explicit hash, apply, 1-step undo and redo', () async {
      final env = _createAg12Router();
      await _seedMask(env, 'clip-v2');
      final doc = env.port.current;
      final beforeContent = _content(doc);
      expect(_masks(doc, 'clip-v1'), isEmpty);

      final add = _plan(doc, '添加蒙版', selected: _v1, playhead: _ph);
      expect(_cap(add), 'timeline.mask.set');
      expect(add.mode, TimelinePlanMode.dryRun);
      expect(add.steps.length, 1);
      expect(_args(add)['clipId'], 'clip-v1');
      expect(_args(add)['blobHash'], _maskA);
      expect(_args(add).containsKey('blob'), isFalse);
      expect(_args(add).containsKey('invert'), isFalse);
      expect(_args(add).containsKey('enabled'), isFalse);
      expect(_args(add).containsKey('syncLock'), isFalse);

      final explicit = _plan(doc, '添加蒙版 $_maskB', selected: _v1);
      expect(_cap(explicit), 'timeline.mask.set');
      expect(_args(explicit)['blobHash'], _maskB);
      expect(_args(explicit).containsKey('blob'), isFalse);

      final en = _plan(doc, 'add mask', selected: _v1);
      expect(_cap(en), 'timeline.mask.set');
      expect(_args(en)['blobHash'], _maskA);

      await _applyViaRouter(env.router, add);
      expect(_masks(env.port.current, 'clip-v1').length, 1);
      expect(_maskParams(env.port.current, 'clip-v1')['blobHash'], _maskA);
      final afterContent = _content(env.port.current);
      expect(afterContent, isNot(beforeContent));
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), beforeContent);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), afterContent);
    });

    test('invert and disable on an existing mask backfill the unmentioned flag', () async {
      final env = _createAg12Router();
      await _seedMask(env, 'clip-v1', invert: false, enabled: false);
      final doc = env.port.current;

      final invert = _plan(doc, '反转蒙版', selected: _v1);
      expect(_cap(invert), 'timeline.mask.set');
      expect(_args(invert)['blobHash'], _maskA);
      expect(_args(invert)['invert'], isTrue);
      expect(_args(invert)['enabled'], isFalse, reason: 'keeps disabled state');

      final invertEn = _plan(doc, 'invert mask', selected: _v1);
      expect(_cap(invertEn), 'timeline.mask.set');
      expect(_args(invertEn)['invert'], isTrue);

      await _applyViaRouter(env.router, invert);
      final p = _maskParams(env.port.current, 'clip-v1');
      expect(p['invert'], isTrue);
      expect(_masks(env.port.current, 'clip-v1').single['enabled'], isFalse);

      final uninvert = _plan(env.port.current, '取消反转蒙版', selected: _v1);
      expect(_cap(uninvert), 'timeline.mask.set');
      expect(_args(uninvert)['invert'], isFalse);
      expect(_args(uninvert)['enabled'], isFalse);

      final enable = _plan(env.port.current, '启用蒙版', selected: _v1);
      expect(_cap(enable), 'timeline.mask.set');
      expect(_args(enable)['enabled'], isTrue);
      expect(_args(enable)['invert'], isTrue, reason: 'keeps inverted state');

      final env2 = _createAg12Router();
      await _seedMask(env2, 'clip-v1', invert: true, enabled: true);
      final disable = _plan(env2.port.current, '停用蒙版', selected: _v1);
      expect(_cap(disable), 'timeline.mask.set');
      expect(_args(disable)['enabled'], isFalse);
      expect(_args(disable)['invert'], isTrue, reason: 'keeps inverted state');
      expect(_args(disable)['blobHash'], _maskA);
      final before = _content(env2.port.current);
      await _applyViaRouter(env2.router, disable);
      expect(_masks(env2.port.current, 'clip-v1').single['enabled'], isFalse);
      expect(_maskParams(env2.port.current, 'clip-v1')['invert'], isTrue);
      final after = _content(env2.port.current);
      await env2.port.undo(expectedRevision: env2.port.revision);
      expect(_content(env2.port.current), before);
      await env2.port.redo(expectedRevision: env2.port.revision);
      expect(_content(env2.port.current), after);

      final disableEn = _plan(env2.port.current, 'disable mask', selected: _v1);
      expect(_cap(disableEn), 'timeline.mask.set');
      expect(_args(disableEn)['enabled'], isFalse);
    });
  });

  group('AG12 T2 remove mask', () {
    test('delete wording routes to mask.remove and never to clip.delete', () async {
      final env = _createAg12Router();
      await _seedMask(env, 'clip-v1');
      final doc = env.port.current;
      final before = _content(doc);
      for (final prompt in ['删除蒙版', '删掉蒙版', '移除蒙版', '去掉蒙版', 'delete mask', 'remove mask']) {
        final plan = _plan(doc, prompt, selected: _v1, playhead: _ph);
        expect(_cap(plan), 'timeline.mask.remove', reason: '$prompt -> ${_cap(plan)}');
        expect(plan.steps.length, 1);
        expect(_args(plan).keys.toList(), ['clipId'], reason: prompt);
        expect(_args(plan)['clipId'], 'clip-v1');
      }
      final rm = _plan(doc, '删除蒙版', selected: _v1);
      await _applyViaRouter(env.router, rm);
      expect(_masks(env.port.current, 'clip-v1'), isEmpty);
      final clips = [
        for (final t in ((_json(env.port.current)['sequences'] as List).first['tracks'] as List).cast<Map>())
          for (final item in (t['items'] as List).cast<Map>()) item['id'],
      ];
      expect(clips, contains('clip-v1'));
      final after = _content(env.port.current);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), after);

      // Removing a mask that is not there leaves the document unchanged.
      final bare = _createAg12Router();
      await _seedMask(bare, 'clip-v2');
      final bareBefore = _content(bare.port.current);
      final noop = _plan(bare.port.current, '移除蒙版', selected: _v1);
      expect(_cap(noop), 'timeline.mask.remove');
      final noopResult = await _executeViaRouter(bare.router, noop);
      expect(noopResult.ok, isTrue, reason: 'no-op remove: ${noopResult.error?.code}');
      expect(_content(bare.port.current), bareBefore);
    });
  });

  group('AG12 T3 mask transform', () {
    test('six components, reset, partial and percent fail closed', () async {
      final env = _createAg12Router();
      await _seedMask(env, 'clip-v1');
      final doc = env.port.current;

      final plan = _plan(doc, '蒙版变换 1 0 0 1 10 -5', selected: _v1);
      expect(_cap(plan), 'timeline.mask.setTransform');
      expect(plan.steps.length, 1);
      expect(_args(plan)['clipId'], 'clip-v1');
      _expectMatrix(_args(plan)['transform'], [1, 0, 0, 1, 10, -5], 'matrix');

      final matrixWord = _plan(doc, 'mask matrix 2 0 0 2 0 0', selected: _v1);
      expect(_cap(matrixWord), 'timeline.mask.setTransform');
      _expectMatrix(_args(matrixWord)['transform'], [2, 0, 0, 2, 0, 0], 'en matrix');

      for (final prompt in ['重置蒙版变换', '恢复蒙版变换', '蒙版变换复位']) {
        final reset = _plan(doc, prompt, selected: _v1);
        expect(_cap(reset), 'timeline.mask.setTransform', reason: prompt);
        _expectMatrix(_args(reset)['transform'], _identity, prompt);
      }
      _expectUnrecognized(doc, '重置蒙版变换 1 0 0 1 0 0', selected: _v1);

      _expectUnrecognized(doc, '蒙版变换 1 0 0 1 10', selected: _v1);
      _expectUnrecognized(doc, '蒙版变换 1 0 0 1 10 -5 3', selected: _v1);
      _expectUnrecognized(doc, '蒙版缩放 120%', selected: _v1);
      _expectUnrecognized(doc, '蒙版位置 10 20', selected: _v1);
      _expectUnrecognized(doc, '蒙版旋转 30', selected: _v1);

      final before = _content(doc);
      await _applyViaRouter(env.router, plan);
      _expectMatrix(_maskParams(env.port.current, 'clip-v1')['transform'], [1, 0, 0, 1, 10, -5], 'applied');
      final after = _content(env.port.current);
      expect(after, isNot(before));
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), after);
    });
  });

  group('AG12 T4 mask transform keyframes', () {
    test('playhead add, hold with local time, remove, ease and time guards', () async {
      final env = _createAg12Router();
      await _seedMask(env, 'clip-v1');
      final doc = env.port.current;

      final plan = _plan(doc, '在播放头添加蒙版变换关键帧 1 0 0 1 10 0', selected: _v1, playhead: _ph);
      expect(_cap(plan), 'timeline.mask.setTransformKeyframe');
      expect(plan.steps.length, 1);
      expect(_args(plan)['clipId'], 'clip-v1');
      expect(_q(_args(plan)['localTime']), Q.of(1));
      _expectMatrix(_args(plan)['transform'], [1, 0, 0, 1, 10, 0], 'kf matrix');
      expect(_args(plan).containsKey('interpolation'), isFalse);

      final hold = _plan(doc, '保持 片段内 2 秒 蒙版变换关键帧 1 0 0 1 20 0', selected: _v1, playhead: _ph);
      expect(_cap(hold), 'timeline.mask.setTransformKeyframe');
      expect(_q(_args(hold)['localTime']), Q.of(2));
      _expectMatrix(_args(hold)['transform'], [1, 0, 0, 1, 20, 0], 'hold matrix');
      expect(_args(hold)['interpolation'], 'hold');

      final linear = _plan(doc, '线性 局部 2 秒 蒙版变换关键帧 1 0 0 1 0 5', selected: _v1);
      expect(_cap(linear), 'timeline.mask.setTransformKeyframe');
      expect(_args(linear).containsKey('interpolation'), isFalse);
      _expectMatrix(_args(linear)['transform'], [1, 0, 0, 1, 0, 5], 'linear matrix');

      final resetKf = _plan(doc, '在播放头添加重置蒙版变换关键帧', selected: _v1, playhead: _ph);
      expect(_cap(resetKf), 'timeline.mask.setTransformKeyframe');
      _expectMatrix(_args(resetKf)['transform'], _identity, 'reset kf');

      for (final prompt in ['删除蒙版变换关键帧', '删除蒙版缩放关键帧']) {
        final rm = _plan(doc, prompt, selected: _v1, playhead: _ph);
        expect(_cap(rm), 'timeline.mask.removeTransformKeyframe', reason: '$prompt -> ${_cap(rm)}');
        expect(_args(rm)['clipId'], 'clip-v1');
        expect(_q(_args(rm)['localTime']), Q.of(1));
        expect(_args(rm).containsKey('transform'), isFalse);
      }

      _expectUnrecognized(doc, '缓动 蒙版变换关键帧 1 0 0 1 10 0', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '保持 线性 蒙版变换关键帧 1 0 0 1 10 0', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '2 秒 蒙版变换关键帧 1 0 0 1 10 0', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '在播放头添加蒙版变换关键帧 1 0 0 1 10 0', selected: _v1);
      _expectUnrecognized(doc, '在播放头添加蒙版变换关键帧 1 0 0 1 10', selected: _v1, playhead: _ph);
      _expectUnrecognized(doc, '在播放头添加蒙版变换关键帧', selected: _v1, playhead: _ph);
      // Playhead outside the selected clip fails closed.
      _expectUnrecognized(doc, '在播放头添加蒙版变换关键帧 1 0 0 1 10 0', selected: _v1, playhead: Q.of(6));

      final before = _content(doc);
      await _applyViaRouter(env.router, plan);
      final kfs = _masks(env.port.current, 'clip-v1').single['keyframes'] as List;
      expect(kfs.length, 1);
      final after = _content(env.port.current);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), after);

      final rm = _plan(env.port.current, '删除蒙版变换关键帧', selected: _v1, playhead: _ph);
      await _applyViaRouter(env.router, rm);
      expect((_masks(env.port.current, 'clip-v1').single['keyframes'] as List), isEmpty);
      final removed = _content(env.port.current);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), after);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), removed);
    });
  });

  group('AG12 T5 target and resource fail closed', () {
    test('selection and blob resolution never guess', () async {
      final envSel = _createAg12Router();
      await _seedMask(envSel, 'clip-v2');
      final doc = envSel.port.current;
      _expectUnrecognized(doc, '添加蒙版', playhead: _ph);
      _expectUnrecognized(doc, '添加蒙版', selected: const [], playhead: _ph);
      _expectUnrecognized(doc, '添加蒙版', selected: ['clip-v1', 'clip-v2'], playhead: _ph);
      _expectUnrecognized(doc, '添加蒙版', selected: ['clip-a1'], playhead: _ph);
      _expectUnrecognized(doc, '删除蒙版', selected: ['clip-a1'], playhead: _ph);

      final none = _createAg12Router().port.current;
      _expectUnrecognized(none, '添加蒙版', selected: _v1);
      final manyEnv = _createAg12Router();
      await _seedMask(manyEnv, 'clip-v2', blobHash: _maskA);
      await _seedMask(manyEnv, 'clip-pip1', blobHash: _maskB);
      final many = manyEnv.port.current;
      expect(_masks(many, 'clip-v1'), isEmpty);
      _expectUnrecognized(many, '添加蒙版', selected: _v1);
      for (final d in [none, many]) {
        final plan = _plan(d, '添加蒙版', selected: _v1);
        expect(jsonEncode(_args(plan)).contains('sha256:aaaa'), isFalse);
      }
      // An explicit hash is accepted even when the project has no mask blob.
      final explicit = _plan(none, '添加蒙版 $_missingHash', selected: _v1);
      expect(_cap(explicit), 'timeline.mask.set');
      expect(_args(explicit)['blobHash'], _missingHash);

      _expectUnrecognized(doc, '添加蒙版 $_maskA $_maskB', selected: _v1);
      _expectUnrecognized(
        doc,
        '添加蒙版 sha256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
        selected: _v1,
      );
      _expectUnrecognized(doc, '添加蒙版 sha256:abc', selected: _v1);
    });
  });

  group('AG12 T6 ambiguity and conflict fail closed', () {
    test('shapes, feather, open/close, delete transform, mixed effects, invert conflict', () async {
      final env = _createAg12Router();
      await _seedMask(env, 'clip-v1');
      final doc = env.port.current;
      for (final prompt in [
        '圆形蒙版',
        '矩形蒙版',
        '线性蒙版',
        'circle mask',
        '蒙版羽化 0.2',
        '关闭蒙版',
        '打开蒙版',
        '删除蒙版变换',
        '蒙版裁剪左边 10%',
        '反转并取消反转蒙版',
        '启用并停用蒙版',
      ]) {
        _expectUnrecognized(doc, prompt, selected: _v1, playhead: _ph);
      }
      final del = _plan(doc, '删除蒙版变换', selected: _v1);
      expect(_cap(del), isNot('timeline.clip.delete'));
      expect(_cap(del), isNot('timeline.mask.setTransform'));
    });
  });

  group('AG12 T7 approval diff preview and document rejections', () {
    testWidgets('single-step dryRun shown inline without dialogs, apply reuses planId',
        (tester) async {
      final env = _createAg12Router();
      await _seedMask(env, 'clip-v2');
      final plan = _plan(env.port.current, '添加蒙版', selected: _v1, playhead: _ph);
      expect(_cap(plan), 'timeline.mask.set');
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
      expect(find.textContaining('添加蒙版'), findsWidgets);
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
      expect(_masks(env.port.current, 'clip-v1').length, 1);
    });

    test('document layer rejections and no-op removals leave the document unchanged', () async {
      final env = _createAg12Router();
      final before = _content(env.port.current);

      final missing = _plan(env.port.current, '添加蒙版 $_missingHash', selected: _v1);
      expect(_cap(missing), 'timeline.mask.set');
      final missingRefused = await _executeViaRouter(env.router, missing);
      expect(missingRefused.ok, isFalse);
      expect(missingRefused.error?.code, 'REF_NOT_FOUND');
      expect(_content(env.port.current), before);

      final noMask = _plan(env.port.current, '蒙版变换 1 0 0 1 5 5', selected: _v1);
      expect(_cap(noMask), 'timeline.mask.setTransform');
      final noMaskRefused = await _executeViaRouter(env.router, noMask);
      expect(noMaskRefused.ok, isFalse);
      expect(noMaskRefused.error?.code, 'REF_NOT_FOUND');
      expect(_content(env.port.current), before);

      final seeded = _createAg12Router();
      await _seedMask(seeded, 'clip-v1');
      final seededBefore = _content(seeded.port.current);

      final singular = _plan(seeded.port.current, '蒙版变换 1 0 0 0 0 0', selected: _v1);
      expect(_cap(singular), 'timeline.mask.setTransform');
      final singularRefused = await _executeViaRouter(seeded.router, singular);
      expect(singularRefused.ok, isFalse);
      expect(singularRefused.error?.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(_content(seeded.port.current), seededBefore);

      final offGrid = _plan(seeded.port.current, '片段内 501 毫秒 蒙版变换关键帧 1 0 0 1 0 0',
          selected: _v1, playhead: _ph);
      expect(_cap(offGrid), 'timeline.mask.setTransformKeyframe');
      final offGridRefused = await _executeViaRouter(seeded.router, offGrid);
      expect(offGridRefused.ok, isFalse);
      expect(offGridRefused.error?.code, 'KEYFRAME_NOT_ON_FRAME');
      expect(_content(seeded.port.current), seededBefore);

      final absent = _plan(seeded.port.current, '删除蒙版变换关键帧', selected: _v1, playhead: _ph);
      expect(_cap(absent), 'timeline.mask.removeTransformKeyframe');
      final absentResult = await _executeViaRouter(seeded.router, absent);
      expect(absentResult.ok, isTrue, reason: 'absent keyframe: ${absentResult.error?.code}');
      expect(_content(seeded.port.current), seededBefore);

      final locked = _createAg12Router(lockVideoTrack: true);
      await _seedMask(locked, 'clip-pip1');
      final lockedBefore = _content(locked.port.current);
      final lockedPlan = _plan(locked.port.current, '添加蒙版', selected: _v1);
      expect(_cap(lockedPlan), 'timeline.mask.set');
      final lockedRefused = await _executeViaRouter(locked.router, lockedPlan);
      expect(lockedRefused.ok, isFalse);
      expect(lockedRefused.error?.code, 'FIELD_LOCKED');
      expect(_content(locked.port.current), lockedBefore);
    });
  });

  group('AG12 T8 existing intents zero regression', () {
    test('delete, marker, caption, keyframes, crop, wipes and trim keep routing', () async {
      final env8 = _createAg12Router();
      await _seedMask(env8, 'clip-v2');
      final doc = env8.port.current;
      expect(_cap(_plan(doc, '删除', selected: _v1, playhead: _ph)), 'timeline.clip.delete');
      expect(_cap(_plan(doc, '添加标记 蒙版', playhead: _ph)), 'timeline.marker.set');
      expect(_cap(_plan(doc, '添加字幕：删除蒙版', selected: _v1, playhead: _ph)), 'timeline.caption.set');
      expect(_cap(_plan(doc, '在播放头添加不透明度关键帧 20%', selected: _v1, playhead: _ph)),
          'timeline.keyframe.setOpacity');
      expect(_cap(_plan(doc, '在播放头添加水平缩放关键帧 120%', selected: _v1, playhead: _ph)),
          'timeline.keyframe.setTransform');
      expect(_cap(_plan(doc, '画面裁剪左边 10%', selected: _v1, playhead: _ph)), 'timeline.effect.setCrop');
      expect(_cap(_plan(doc, '在播放头添加裁剪左边关键帧 10%', selected: _v1, playhead: _ph)),
          'timeline.keyframe.setRasterEffect');
      _expectUnrecognized(doc, '裁剪关键帧 10%', selected: _v1, playhead: _ph);
      expect(_cap(_plan(doc, '缩放 120%', selected: _v1, playhead: _ph)), 'timeline.clip.setTransform');
      expect(_cap(_plan(doc, '添加光圈擦除转场 1 秒', selected: ['clip-v1', 'clip-v2'])),
          'timeline.transition.setIrisWipe');
      final trimIn = _cap(_plan(doc, '裁掉开头到播放头', selected: _v1, playhead: Q.of(2)));
      expect(trimIn, 'timeline.clip.trim', reason: 'trim in -> $trimIn');
    });
  });

  group('AG12 T9 static guard', () {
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
      // O1 (AG12) sits after N1 (AG11) and before K1 (AG8).
      final n1 = source.indexOf('// N1 (AG11)');
      final o1 = source.indexOf('// O1 (AG12)');
      final k1 = source.indexOf('// K1 (AG8)');
      if (o1 >= 0) {
        expect(n1 < o1 && o1 < k1, isTrue);
      }
    });
  });
}
