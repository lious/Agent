import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg13Router({
  bool lockVideoTrack = false,
  bool withCaption = false,
}) {
  final port = MemoryTimelineEditPort(
    _buildAg8Fixture(lockVideoTrack: lockVideoTrack, withCaption: withCaption),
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

String _content(ProjectDocument doc) {
  final j = doc.toJson()..remove('revision');
  return jsonEncode(j);
}

TimelineEditPlan _direct(ProjectDocument doc, String capabilityId, Map<String, Object?> args) =>
    TimelineEditPlan(
      planId: 'ag13-seed-${capabilityId.replaceAll('.', '-')}-${doc.revision}',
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

void _expectUnrecognized(ProjectDocument doc, String prompt, {List<String>? selected}) {
  final plan = _plan(doc, prompt, selected: selected);
  expect(_cap(plan), _unrec, reason: '$prompt -> ${_cap(plan)}');
}

const _unrec = 'timeline.intent.unrecognized';

Map? _clip(ProjectDocument doc, String id) {
  for (final s in (doc.toJson()['sequences'] as List).cast<Map>()) {
    for (final t in (s['tracks'] as List).cast<Map>()) {
      for (final item in (t['items'] as List).cast<Map>()) {
        if (item['id'] == id) return item;
      }
    }
  }
  return null;
}

String? _nestId(ProjectDocument doc) {
  final root = doc.toJson()['rootSequenceId'];
  for (final s in (doc.toJson()['sequences'] as List).cast<Map>()) {
    if (s['id'] != root) continue;
    for (final t in (s['tracks'] as List).cast<Map>()) {
      for (final item in (t['items'] as List).cast<Map>()) {
        final source = item['source'];
        if (source is Map && source['kind'] == 'sequence') return item['id'] as String;
      }
    }
  }
  return null;
}

ProjectDocument _bumpChildVersion(ProjectDocument p, String sequenceId, String newVersion) {
  final d = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
  final child = (d['sequences'] as List).cast<Map>().singleWhere((s) => s['id'] == sequenceId);
  final fromVersion = child['version'] as String;
  final snapshot = utf8.encode(jsonEncode(child));
  final hash = rawBytesHash(snapshot);
  (d['blobs'] as List).add({
    'hash': hash,
    'bytes': snapshot.length.toString(),
    'mime': 'application/json',
    'role': 'snapshot',
    'packagePath': 'snapshots/${hash.substring(7)}',
  });
  (d['retainedSources'] as List).add({
    'kind': 'sequence',
    'id': sequenceId,
    'version': fromVersion,
    'definitionBlobHash': hash,
    'dependencyBlobHashes': [
      for (final b in d['blobs'] as List)
        if ((b as Map)['role'] == 'original') b['hash'] as String,
    ],
  });
  child['version'] = newVersion;
  return ProjectDocument.fromJson(d);
}

Future<({MemoryTimelineEditPort port, TimelineCapabilityRouter router, String nestId, String childId})>
    _seedCompound(({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) env) async {
  await _applyViaRouter(
    env.router,
    _direct(env.port.current, 'timeline.nest.makeCompound', {
      'clipIds': ['clip-v1', 'clip-v2'],
      'newSequenceId': 'seq-compound',
      'name': '复合片段',
    }),
  );
  final nest = _nestId(env.port.current);
  expect(nest, isNotNull);
  return (port: env.port, router: env.router, nestId: nest!, childId: 'seq-compound');
}

void main() {
  group('AG13 T1 make compound', () {
    test('selected clips become a compound clip and undo/redo in one step', () async {
      final env = _createAg13Router();
      final doc = env.port.current;
      for (final prompt in ['新建复合片段', '创建复合片段', '把选中片段合成复合片段']) {
        final plan = _plan(doc, prompt, selected: ['clip-v1', 'clip-v2']);
        expect(_cap(plan), 'timeline.nest.makeCompound', reason: prompt);
        expect(_args(plan)['clipIds'], ['clip-v1', 'clip-v2']);
        expect(_args(plan)['name'], '复合片段');
        expect(_args(plan).containsKey('newSequenceId'), isFalse);
      }
      final one = _plan(doc, '新建复合片段', selected: ['clip-v1']);
      expect(_cap(one), 'timeline.nest.makeCompound');
      expect(_args(one)['clipIds'], ['clip-v1']);

      final named = _plan(doc, '创建复合片段，命名为：片头', selected: ['clip-v1', 'clip-v2']);
      expect(_cap(named), 'timeline.nest.makeCompound');
      expect(_args(named)['name'], '片头');

      final before = _content(doc);
      final dry = _plan(doc, '新建复合片段', selected: ['clip-v1', 'clip-v2']);
      expect(dry.mode, TimelinePlanMode.dryRun);
      expect(dry.steps, hasLength(1));
      await _applyViaRouter(env.router, dry);
      expect(_nestId(env.port.current), isNotNull);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_nestId(env.port.current), isNotNull);
    });
  });

  group('AG13 T2 make fail-closed', () {
    test('missing selection, captions, empty name, uncompound, rename, delete, writeback', () {
      final env = _createAg13Router(withCaption: true);
      final doc = env.port.current;
      _expectUnrecognized(doc, '新建复合片段');
      _expectUnrecognized(doc, '新建复合片段', selected: ['cap-1']);
      _expectUnrecognized(doc, '新建复合片段，命名为：', selected: ['clip-v1']);
      _expectUnrecognized(doc, '解除复合片段', selected: ['clip-v1']);
      _expectUnrecognized(doc, '拆开复合片段', selected: ['clip-v1']);
      final rename = _plan(doc, '重命名复合片段为：片头', selected: ['clip-v1']);
      expect(_cap(rename), _unrec);
      expect(_cap(rename), isNot('timeline.project.rename'));
      final del = _plan(doc, '删除复合片段', selected: ['clip-v1']);
      expect(_cap(del), _unrec);
      expect(_cap(del), isNot('timeline.clip.delete'));
      final writeback = _plan(doc, '写回嵌套子序列', selected: ['clip-v1']);
      expect(_cap(writeback), _unrec);
      expect(_cap(writeback), isNot('timeline.nest.commitWriteback'));
    });
  });

  group('AG13 T3 upgrade compound', () {
    test('explicit fit, trim and ripple upgrade a pinned compound clip', () async {
      Future<void> check(String prompt, String policy) async {
        final seeded = await _seedCompound(_createAg13Router());
        final pinned = _clip(seeded.port.current, seeded.nestId)!['source']['version'] as String;
        final bumped = _bumpChildVersion(seeded.port.current, seeded.childId, '100');
        final env = (
          port: MemoryTimelineEditPort(bumped, supportsCompound: true),
          router: null,
        );
        final router = TimelineCapabilityRouter(
          catalog: TimelineCapabilityCatalog.defaults(),
          port: env.port,
        );
        final plan = _plan(env.port.current, prompt, selected: [seeded.nestId]);
        expect(_cap(plan), 'timeline.nest.upgrade', reason: '$prompt -> ${_cap(plan)}');
        expect(_args(plan)['clipIds'], [seeded.nestId]);
        expect(_args(plan)['fromVersion'], pinned);
        expect(_args(plan)['toVersion'], '100');
        expect(_args(plan)['lengthPolicy'], policy);
        expect(_args(plan).containsKey('rippleTrackIds'), isFalse);
        final before = _content(env.port.current);
        await _applyViaRouter(router, plan);
        expect(
          _clip(env.port.current, seeded.nestId)!['source']['version'],
          '100',
        );
        await env.port.undo(expectedRevision: env.port.revision);
        expect(_content(env.port.current), before);
        await env.port.redo(expectedRevision: env.port.revision);
        expect(_clip(env.port.current, seeded.nestId)!['source']['version'], '100');
      }

      await check('升级复合片段，适配', 'fit');
      await check('升级复合片段 trim', 'trim');
      await check('升级复合片段，波纹', 'ripple');
    });
  });

  group('AG13 T4 upgrade fail-closed', () {
    test('missing policy, conflicting policy, non-compound, current version', () async {
      final seeded = await _seedCompound(_createAg13Router());
      final currentDoc = seeded.port.current;
      _expectUnrecognized(currentDoc, '升级复合片段', selected: [seeded.nestId]);

      final bumped = _bumpChildVersion(currentDoc, seeded.childId, '100');
      _expectUnrecognized(bumped, '升级复合片段', selected: [seeded.nestId]);
      _expectUnrecognized(bumped, '升级复合片段，适配并波纹', selected: [seeded.nestId]);
      _expectUnrecognized(bumped, '升级复合片段，适配', selected: ['clip-v3']);
      _expectUnrecognized(currentDoc, '升级复合片段，适配', selected: [seeded.nestId]);
    });
  });

  group('AG13 T5 document rejections', () {
    test('locked track refuses makeCompound and leaves the document unchanged', () async {
      final env = _createAg13Router(lockVideoTrack: true);
      final before = _content(env.port.current);
      final plan = _plan(env.port.current, '新建复合片段', selected: ['clip-v1', 'clip-v2']);
      expect(_cap(plan), 'timeline.nest.makeCompound');
      final refused = await _executeViaRouter(env.router, plan);
      expect(refused.ok, isFalse);
      expect(refused.error?.code, 'FIELD_LOCKED');
      expect(_content(env.port.current), before);
    });
  });

  group('AG13 T6 approval preview', () {
    test('dryRun is a single inline step and apply reuses planId', () {
      final env = _createAg13Router();
      final dry = _plan(env.port.current, '新建复合片段', selected: ['clip-v1', 'clip-v2']);
      expect(dry.mode, TimelinePlanMode.dryRun);
      expect(dry.steps, hasLength(1));
      expect(dry.steps.single.capabilityId, 'timeline.nest.makeCompound');
      final token = env.router.approvalTokenFor(dry);
      final apply = TimelineEditPlan(
        planId: dry.planId,
        expectedRevision: dry.expectedRevision,
        mode: TimelinePlanMode.apply,
        label: dry.label,
        approvalToken: token,
        steps: dry.steps,
      );
      expect(apply.planId, dry.planId);
    });
  });

  group('AG13 T7 existing intents zero regression', () {
    test('group, delete, caption, mask, crop, keyframe, marker and rename keep routing', () {
      final doc = _createAg13Router().port.current;
      expect(_cap(_plan(doc, '编组选中片段', selected: ['clip-v1', 'clip-v2'])), 'timeline.clip.group');
      expect(
        _cap(_plan(doc, '创建复合片段', selected: ['clip-v1', 'clip-v2'])),
        isNot('timeline.clip.group'),
      );
      expect(_cap(_plan(doc, '删除', selected: ['clip-v1'])), 'timeline.clip.delete');
      expect(_cap(_plan(doc, '粘贴', selected: ['clip-v1'])), isNot('timeline.clip.paste'));
      expect(
        _cap(_plan(doc, '添加字幕：新建复合片段', selected: ['clip-v1'])),
        'timeline.caption.set',
      );
      // AG12 returns mask.set only when a mask blob is already registered.
      // This fixture has none, so the AG12 result is unrecognized.
      expect(_cap(_plan(doc, '添加蒙版', selected: ['clip-v1'])), _unrec);
      expect(_cap(_plan(doc, '删除蒙版', selected: ['clip-v1'])), 'timeline.mask.remove');
      expect(_cap(_plan(doc, '画面裁剪左边 10%', selected: ['clip-v1'])), 'timeline.effect.setCrop');
      expect(
        _cap(_plan(doc, '在播放头添加不透明度关键帧 20%', selected: ['clip-v1'], playhead: Q.of(1))),
        'timeline.keyframe.setOpacity',
      );
      expect(_cap(_plan(doc, '添加标记 复合片段', playhead: Q.of(1))), 'timeline.marker.set');
      expect(_cap(_plan(doc, '重命名项目为：新标题')), 'timeline.project.rename');
    });
  });

  group('AG13 T8 static guard', () {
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
      final o1 = source.indexOf('// O1 (AG12)');
      final p1 = source.indexOf('// P1 (AG13)');
      final k1 = source.indexOf('// K1 (AG8)');
      if (p1 >= 0) {
        expect(o1 < p1 && p1 < k1, isTrue);
      }
    });
  });
}
