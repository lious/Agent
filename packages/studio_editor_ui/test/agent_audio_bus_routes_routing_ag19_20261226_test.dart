import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const String _unrec = 'timeline.intent.unrecognized';

const String _sampleCubeText = '''TITLE "AG16 Test Identity LUT"
LUT_3D_SIZE 2
0.0 0.0 0.0
1.0 0.0 0.0
0.0 1.0 0.0
1.0 1.0 0.0
0.0 0.0 1.0
1.0 0.0 1.0
0.0 1.0 1.0
1.0 1.0 1.0
''';

Map<String, Object?> _ag16Caption(String id, int index) => {
  'id': id,
  'version': '1',
  'trackId': 'track-caption-main',
  'timelineRange': {
    'start': Q.of(index * 3).toJson(),
    'duration': Q.of(2).toJson(),
  },
  'text': '字幕$index',
  'language': 'zh',
  'styleEffectId': null,
  'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
  'manualFields': <Object?>[],
  'words': <Object?>[],
  'speakerId': null,
};

ProjectDocument _buildAg19BaseFixture({
  List<String> captionIds = const ['cap-a'],
  bool lockCaptionTrack = false,
  bool lockVideoTrack = false,
  bool withSpeedCurveOnV1 = false,
  bool withSecondEffectOnV1 = false,
  bool withFileLutOnMain = false,
  bool fileLutEnabled = true,
  bool withColorBasicOnV1 = false,
  bool withMaskOnV1 = false,
}) {
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q1 = Q.of(1).toJson();
  Q frames(int count) => Q(BigInt.from(count), BigInt.from(30));

  final f60 = frames(60); // 2s
  final f120 = frames(120); // 4s
  final f240 = frames(240); // 8s
  final f360 = frames(360); // 12s
  final f600 = frames(600); // 20s

  final v1EffectIds = <String>[
    if (withSpeedCurveOnV1) 'fx-speed-v1',
    if (withSecondEffectOnV1) 'fx-crop-v1',
    if (withColorBasicOnV1) 'fx-color-v1',
    if (withMaskOnV1) 'fx-mask-v1',
  ];

  final effects = <Map<String, Object?>>[
    if (withSpeedCurveOnV1)
      {
        'id': 'fx-speed-v1',
        'version': '1',
        'pluginVersion': '1.0.0',
        'extensions': <String, Object?>{},
        'type': 'studio.fx/speedCurve',
        'owner': {'kind': 'clip', 'id': 'clip-v1'},
        'enabled': true,
        'parameters': {
          'points': [
            {'u': Q.of(0).toJson(), 'rate': Q.of(1).toJson()},
            {'u': f120.toJson(), 'rate': Q.of(2).toJson()},
          ],
        },
        'keyframes': <Object?>[],
      },
    if (withSecondEffectOnV1)
      {
        'id': 'fx-crop-v1',
        'version': '1',
        'pluginVersion': '1.0.0',
        'extensions': <String, Object?>{},
        'type': 'crop',
        'owner': {'kind': 'clip', 'id': 'clip-v1'},
        'enabled': true,
        'parameters': {'left': 0.1, 'right': 0.0, 'top': 0.0, 'bottom': 0.0},
        'keyframes': <Object?>[],
      },
    if (withColorBasicOnV1)
      {
        'id': 'fx-color-v1',
        'version': '1',
        'pluginVersion': '1.0.0',
        'extensions': <String, Object?>{},
        'type': 'colorBasic',
        'owner': {'kind': 'clip', 'id': 'clip-v1'},
        'enabled': true,
        'parameters': {'exposure': 0.2, 'contrast': 0.0, 'saturation': 0.0},
        'keyframes': <Object?>[],
      },
    if (withMaskOnV1)
      {
        'id': 'fx-mask-v1',
        'version': '1',
        'pluginVersion': '1.0.0',
        'extensions': <String, Object?>{},
        'type': 'mask',
        'owner': {'kind': 'clip', 'id': 'clip-v1'},
        'enabled': true,
        'parameters': {
          'blobHash': blobHash,
          'transform': <double>[1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
          'invert': false,
        },
        'keyframes': <Object?>[],
      },
    if (withFileLutOnMain)
      {
        'id': 'fx-lut-main',
        'version': '1',
        'pluginVersion': '1.0.0',
        'extensions': <String, Object?>{},
        'type': 'fileLut',
        'owner': {'kind': 'sequence', 'id': 'sequence-main'},
        'enabled': fileLutEnabled,
        'parameters': {'cubeText': _sampleCubeText},
        'keyframes': <Object?>[],
      },
  ];

  Map<String, Object?> makeClip({
    required String id,
    required String name,
    required Q start,
    required Q duration,
    List<String> effectIds = const [],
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
    // Speed curve conformance with SetSpeedCurve: points (0, x1) -> (4s, x2)
    // integrate to a 6s source span, so the owning clip carries the average
    // rate 3/2 and sourceRange.duration 6s, and requiredFeatures lists
    // studio.craft.speed-curve.v1 (requireSpeedCurveProfile).
    'sourceRange': {
      'start': f60.toJson(),
      'duration': (withSpeedCurveOnV1 && id == 'clip-v1' ? frames(180) : duration).toJson(),
    },
    'timeMap': {
      'kind': 'linear',
      'rate': (withSpeedCurveOnV1 && id == 'clip-v1' ? Q(BigInt.from(3), BigInt.from(2)) : Q.of(1)).toJson(),
    },
    'enabled': true,
    'lockedFields': <Object?>[],
    'linkGroupId': null,
    'selectionGroupId': null,
    'effectIds': effectIds,
    'shotId': null,
    'candidateId': null,
    'provenanceId': null,
  };

  final ns = Namespace('studio', 't1', 'w1');
  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-ag16-caption-routing',
    'namespace': ns.toJson(),
    'revision': '10',
    'title': 'AG14 Agent 效果路由测试工程',
    'rootSequenceId': 'sequence-main',
    'transitions': <Object?>[],
    'sequences': [
      {
        'id': 'sequence-main',
        'name': '主时间线',
        'version': '1',
        'canvas': {'width': 1080, 'height': 1920, 'pixelAspect': q1},
        'frameRate': {'n': 30, 'd': 1},
        'sampleRate': 48000,
        'workingColor': 'linear-rec709',
        'outputColor': 'rec709',
        'backgroundRGBA': [0, 0, 0, 1],
        'duration': f360.toJson(),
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
            'items': [
              makeClip(
                id: 'clip-v1',
                name: '镜头1',
                start: Q.of(0),
                duration: f120,
                effectIds: v1EffectIds,
              ),
              makeClip(
                id: 'clip-v2',
                name: '镜头2',
                start: f120,
                duration: f120,
              ),
              makeClip(
                id: 'clip-v3',
                name: '镜头3',
                start: f240,
                duration: f120,
              ),
            ],
          },
          {
            'id': 'track-audio-main',
            'sequenceId': 'sequence-main',
            'name': '主音频轨',
            'kind': 'audio',
            'order': 1,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': false,
            'busId': 'bus-master',
            'items': [
              {
                'id': 'clip-a1',
                'version': '1',
                'trackId': 'track-audio-main',
                'name': '音频1',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-a1',
                  'version': '1',
                  'streamId': 'stream-a1',
                },
                'timelineRange': {
                  'start': Q.of(0).toJson(),
                  'duration': f120.toJson(),
                },
                'sourceRange': {
                  'start': Q.of(0).toJson(),
                  'duration': f120.toJson(),
                },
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
            'order': 2,
            'locked': lockCaptionTrack,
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
        'outputBusId': null,
        'gainDb': 0.0,
        'pan': 0.0,
        'muted': false,
        'solo': false,
        'effectIds': <Object?>[],
      },
    ],
    'assets': [
      {
        'contentFingerprint': blobHash,
        'externalLocator': null,
        'id': 'asset-v1',
        'kind': 'video',
        'name': 'video.mp4',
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
            'nominalFrameRate': {'d': 1, 'n': 30},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 30, 'n': '1'},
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
    'effects': effects,
    'captions': [
      for (var i = 0; i < captionIds.length; i++) _ag16Caption(captionIds[i], i),
    ],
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
    'requiredFeatures': <Object?>[if (withSpeedCurveOnV1) 'studio.craft.speed-curve.v1'],
    'extensions': <String, Object?>{},
    'markers': <Object?>[],
  });
}


({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _env(ProjectDocument doc) {
  final port = MemoryTimelineEditPort(doc, supportsCompound: true);
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  return (port: port, router: router);
}

TimelineEditPlan _plan(
  ProjectDocument doc,
  String prompt, {
  List<String>? selected,
  Q? playhead,
}) => buildAgentTimelinePlanFromIntent(
  prompt: prompt,
  document: doc,
  selectedClipIds: selected,
  playhead: playhead ?? Q.of(0),
);

String _cap(TimelineEditPlan plan) =>
    plan.steps.length == 1 ? plan.steps.single.capabilityId : 'multi';

Map<String, Object?> _args(TimelineEditPlan plan) => plan.steps.single.args;

String _content(ProjectDocument doc) {
  final j = doc.toJson()..remove('revision');
  return jsonEncode(j);
}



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

Map<String, Object?> _bus(
  String id,
  String name, {
  List<String> inputs = const [],
  String? output,
  num gainDb = 0.0,
  num pan = 0.0,
  bool muted = false,
  bool solo = false,
}) => {
  'id': id,
  'name': name,
  'inputBusIds': <Object?>[...inputs],
  'outputBusId': output,
  'gainDb': gainDb,
  'pan': pan,
  'muted': muted,
  'solo': solo,
  'effectIds': <Object?>[],
};

/// AG19 fixture derived from the AG18 document fixture.
/// [subBuses] replaces the sub-bus list; master inputs are derived from them.
ProjectDocument _fixture({
  List<Map<String, Object?>>? subBuses,
  String audio1Bus = 'bus-master',
  bool lockAudio1 = false,
  bool secondAudio = false,
  String audio2Bus = 'bus-master',
}) {
  final json = _buildAg19BaseFixture().toJson();
  final seq = (json['sequences'] as List).first as Map;
  final tracks = (seq['tracks'] as List).cast<Map>();
  final audio = tracks.firstWhere((t) => t['kind'] == 'audio');
  audio['busId'] = audio1Bus;
  audio['locked'] = lockAudio1;
  if (secondAudio) {
    final copy = jsonDecode(jsonEncode(audio)) as Map<String, dynamic>;
    copy['id'] = 'track-audio-2';
    copy['name'] = '配乐轨';
    copy['order'] = 3;
    copy['locked'] = false;
    copy['busId'] = audio2Bus;
    final items = (copy['items'] as List).cast<Map>();
    for (final item in items) {
      item['id'] = 'clip-a2';
      item['trackId'] = 'track-audio-2';
    }
    tracks.add(copy);
  }
  final subs = subBuses ??
      [
        _bus('music', '音乐', output: 'bus-master', gainDb: -3.0, pan: 0.25),
        _bus('voice', '人声', output: 'bus-master', muted: false, solo: false),
      ];
  json['audioBuses'] = <Object?>[
    _bus(
      'bus-master',
      'Master',
      inputs: [
        for (final b in subs)
          if (b['outputBusId'] == 'bus-master') b['id'] as String,
      ],
    ),
    ...subs,
  ];
  return ProjectDocument.fromJson(json);
}

List<Map> _tracks(ProjectDocument doc) =>
    ((doc.toJson()['sequences'] as List).first['tracks'] as List).cast<Map>();

String? _busOf(ProjectDocument doc, String trackId) =>
    _tracks(doc).firstWhere((t) => t['id'] == trackId)['busId'] as String?;

List<Map> _buses(ProjectDocument doc) =>
    (doc.toJson()['audioBuses'] as List).cast<Map>();

Map _busById(ProjectDocument doc, String id) =>
    _buses(doc).firstWhere((b) => b['id'] == id);

void main() {
  group('AG19 T1 existing sub-bus and undo/redo', () {
    test('把音频轨路由到音乐总线 routes the only audio track to music', () async {
      final doc = _fixture();
      final plan = _plan(doc, '把音频轨路由到音乐总线');
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      expect(plan.steps.single.stepId, 's1-audio-bus-routes');
      expect(_args(plan)['masterId'], 'bus-master');
      expect(_args(plan)['trackBusIds'], {'track-audio-main': 'music'});

      final env = _env(doc);
      final before = _content(env.port.current);
      final busesBefore = jsonEncode(_buses(env.port.current));
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: '${res.error?.code}');
      expect(_busOf(env.port.current, 'track-audio-main'), 'music');
      expect(jsonEncode(_buses(env.port.current)), busesBefore);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      expect(_busOf(env.port.current, 'track-audio-main'), 'bus-master');

      await env.port.redo(expectedRevision: env.port.revision);
      expect(_busOf(env.port.current, 'track-audio-main'), 'music');
    });

    test('route audio track 1 to the voice bus targets voice', () {
      final doc = _fixture();
      final plan = _plan(doc, 'route audio track 1 to the voice bus');
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      expect(_args(plan)['trackBusIds'], {'track-audio-main': 'voice'});
    });
  });

  group('AG19 T2 back to master and other tracks kept', () {
    test('把第 1 条音频轨路由回主总线 keeps the other audio track and bus fields', () async {
      final doc = _fixture(
        audio1Bus: 'music',
        secondAudio: true,
        audio2Bus: 'voice',
      );
      final plan = _plan(doc, '把第 1 条音频轨路由回主总线');
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      expect(_args(plan)['trackBusIds'], {'track-audio-main': 'bus-master'});

      final env = _env(doc);
      final busesBefore = jsonEncode(_buses(env.port.current));
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: '${res.error?.code}');
      expect(_busOf(env.port.current, 'track-audio-main'), 'bus-master');
      expect(_busOf(env.port.current, 'track-audio-2'), 'voice');
      expect(jsonEncode(_buses(env.port.current)), busesBefore);
      final music = _busById(env.port.current, 'music');
      expect(music['gainDb'], -3.0);
      expect(music['pan'], 0.25);
      expect(music['muted'], false);
      expect(music['solo'], false);
    });
  });

  group('AG19 T3 explicit creation of a standard sub-bus', () {
    test('新建对白总线并把音频轨路由过去 appends dialogue under master', () async {
      final doc = _fixture(subBuses: const []);
      final plan = _plan(doc, '新建对白总线并把音频轨路由过去');
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      expect(_args(plan)['trackBusIds'], {'track-audio-main': 'dialogue'});

      final env = _env(doc);
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: '${res.error?.code}');
      final dialogue = _busById(env.port.current, 'dialogue');
      expect(dialogue['name'], '对白');
      expect(dialogue['outputBusId'], 'bus-master');
      expect(_busById(env.port.current, 'bus-master')['inputBusIds'], contains('dialogue'));
      expect(_buses(env.port.current).map((b) => b['id']).toList(), ['bus-master', 'dialogue']);
      expect(_busOf(env.port.current, 'track-audio-main'), 'dialogue');
    });

    test('missing dialogue bus without create wording is unrecognized', () async {
      final doc = _fixture(subBuses: const []);
      final plan = _plan(doc, '把音频轨路由到对白总线');
      expect(_cap(plan), _unrec);
      final env = _env(doc);
      final before = _content(env.port.current);
      final dry = await env.router.execute(plan);
      expect(dry.ok, isFalse);
      expect(_content(env.port.current), before);
    });

    test('existing bus named 对白 is reused without creating dialogue', () {
      final doc = _fixture(subBuses: [_bus('bus-dlg', '对白', output: 'bus-master')]);
      final plan = _plan(doc, '新建对白总线并把音频轨路由过去');
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      expect(_args(plan)['trackBusIds'], {'track-audio-main': 'bus-dlg'});
      expect((_args(plan)['buses'] as List).length, 2);
    });
  });

  group('AG19 T4 target ambiguity', () {
    test('two audio tracks without naming or selection is unrecognized', () {
      final doc = _fixture(secondAudio: true);
      expect(_cap(_plan(doc, '把音频轨路由到音乐总线')), _unrec);
    });

    test('naming the second audio track routes only that track', () {
      final doc = _fixture(secondAudio: true);
      final plan = _plan(doc, '把第 2 条音频轨路由到音乐总线');
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      expect(_args(plan)['trackBusIds'], {'track-audio-2': 'music'});
      final named = _plan(doc, '把配乐轨路由到人声总线');
      expect(_args(named)['trackBusIds'], {'track-audio-2': 'voice'});
    });

    test('naming a video or caption track is unrecognized', () {
      final doc = _fixture();
      expect(_cap(_plan(doc, '把主视频轨路由到音乐总线')), _unrec);
      expect(_cap(_plan(doc, '把 track-caption-main 路由到音乐总线')), _unrec);
    });

    test('selection on a video clip is unrecognized', () {
      final doc = _fixture(secondAudio: true);
      expect(
        _cap(_plan(doc, '把选中片段所在轨输出到音效总线', selected: const ['clip-v1'])),
        _unrec,
      );
    });

    test('two different target buses is unrecognized', () {
      final doc = _fixture();
      expect(_cap(_plan(doc, '把音频轨路由到音乐总线或人声总线')), _unrec);
    });
  });

  group('AG19 T5 locked track and unreachable bus', () {
    test('locked audio track yields inline FIELD_LOCKED and keeps the document', () async {
      final doc = _fixture(lockAudio1: true);
      final env = _env(doc);
      final before = _content(env.port.current);
      final plan = _plan(env.port.current, '把音频轨路由到音乐总线');
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      final dry = await env.router.execute(plan);
      expect(dry.ok, isFalse);
      expect(dry.error?.code, 'FIELD_LOCKED');
      expect(_content(env.port.current), before);
    });

    test('unreachable target bus guard is present (no valid document can hold one)', () {
      // A valid ProjectDocument cannot contain a bus whose output chain misses
      // the master: a non-master bus with outputBusId null is AUDIO_MASTER_INVALID,
      // and an outputBusId pointing at a missing bus is REF_NOT_FOUND. The
      // routing guard required by plan section 3.5 is therefore checked statically.
      for (final subs in [
        [_bus('orphan', '孤立', output: null)],
        [_bus('orphan', '孤立', output: 'bus-gone')],
      ]) {
        expect(() => _fixture(subBuses: subs), throwsA(isA<StudioException>()));
      }
      final source = File('lib/agent_approval_diff_card.dart').readAsStringSync();
      final start = source.indexOf('TimelineEditPlan? _ag19BuildAudioBusRoutePlan(');
      expect(start >= 0, isTrue);
      final body = source.substring(start);
      expect(body.contains('_ag19ReachesMaster('), isTrue);
    });
  });

  group('AG19 T6 batch, mixed and existing wording', () {
    test('batch routing is unrecognized', () {
      final doc = _fixture(secondAudio: true);
      expect(_cap(_plan(doc, '把所有音频轨路由到音乐总线')), _unrec);
    });

    test('mixed mute wording is not taken over by V1', () {
      final doc = _fixture();
      final plan = _plan(doc, '把音频轨路由到音乐总线并静音');
      expect(_cap(plan), isNot('timeline.audio.setBusRoutes'));
      expect(_cap(_plan(doc, '把音频轨路由到音乐总线并降低增益 -3dB')), isNot('timeline.audio.setBusRoutes'));
    });

    test('existing audio wording keeps its capability', () {
      final doc = _fixture();
      expect(_cap(_plan(doc, '主总线声像偏左 50%')), 'timeline.audio.setMaster');
      expect(_cap(_plan(doc, '音频轨静音')), 'timeline.track.setAudioState');
      expect(_cap(_plan(doc, '降低音频增益 -3dB')), 'timeline.audio.setClipGain');
      expect(_cap(_plan(doc, '新增音频轨')), 'timeline.track.add');
    });

    test('caption wording with bus routing fails closed', () {
      final doc = _fixture();
      expect(_cap(_plan(doc, '把字幕路由到音乐总线')), _unrec);
    });

    test('deleting a bus is unrecognized', () {
      final doc = _fixture();
      expect(_cap(_plan(doc, '删除音乐总线并把音频轨路由到主总线')), _unrec);
    });
  });

  group('AG19 T7 selection, English and product entry', () {
    test('selected audio clip routes its track to voice', () {
      final doc = _fixture(secondAudio: true);
      final plan = _plan(
        doc,
        'route selected audio track to the voice bus',
        selected: const ['clip-a1'],
      );
      expect(_cap(plan), 'timeline.audio.setBusRoutes');
      expect(_args(plan)['trackBusIds'], {'track-audio-main': 'voice'});
    });

    testWidgets('product Agent entry stages the inline approval card without changing the document', (tester) async {
      final doc = _fixture();
      tester.view.physicalSize = const Size(1280, 800);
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
      session.professional.bindNleDocument(doc);
      await tester.pumpAndSettle();
      final before = _content(session.professional.nleDocument);

      await tester.tap(find.byKey(const Key('creation-hub-agent')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('agent-input')), '把音频轨路由到音乐总线');
      final stage = find.byKey(const Key('shell-agent-stage-demo'));
      await tester.ensureVisible(stage);
      await tester.tap(stage);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(_content(session.professional.nleDocument), before);

      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
      }
    });
  });

  group('AG19 T8 static redline guard and order', () {
    test('agent_approval_diff_card.dart stays Web-safe and V1 (AG19) precedes U1 (AG18)', () {
      final source = File('lib/agent_approval_diff_card.dart').readAsStringSync();
      final stripped = source
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      for (final forbidden in const [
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
          .where((line) => line.startsWith('import '))
          .toList();
      expect(imports, const [
        "import 'package:material_ui/material_ui.dart';",
        "import 'package:studio_agent/studio_agent.dart';",
        "import 'package:studio_contracts/studio_contracts.dart';",
        "import 'package:studio_document/studio_document.dart';",
        "import 'professional_nle_adapter.dart';",
        "import 'workbench_session.dart';",
        "import 'workbench_editing_bay_theme.dart';",
      ]);
      final v1 = source.indexOf('// V1 (AG19)');
      final u1 = source.indexOf('// U1 (AG18)');
      final s1 = source.indexOf('// S1 (AG16)');
      expect(v1 >= 0 && u1 > v1 && s1 > u1, isTrue);
      // syncLock is not referenced by this file at baseline 95a11772; guard that
      // AG19 adds no syncLock handling.
      final ag19Start = source.indexOf('// V1 (AG19). Audio track to bus routing via timeline.audio.setBusRoutes.\n');
      final ag19End = source.indexOf('// U1 (AG18). Caption style enable / disable via timeline.caption.setStyle.\n');
      expect(ag19Start >= 0 && ag19End > ag19Start, isTrue);
      expect(source.substring(ag19Start, ag19End).contains('syncLock'), isFalse);
    });
  });
}
