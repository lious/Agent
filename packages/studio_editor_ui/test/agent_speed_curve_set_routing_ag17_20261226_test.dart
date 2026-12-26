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


const String _sampleCubeText = '''
TITLE "AG17 Test Identity LUT"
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

ProjectDocument _buildAg14Fixture({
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
    'projectId': 'proj-ag17-effect-routing',
    'namespace': ns.toJson(),
    'revision': '10',
    'title': 'AG17 Agent 效果路由测试工程',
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
    'captions': <Object?>[],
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

ProjectDocument _buildAg17Fixture({
  bool lockVideoTrack = false,
  bool withSpeedCurveOnV1 = false,
  bool withFileLutOnMain = false,
  bool withCaption = false,
  bool withDissolve = false,
}) {
  var doc = _buildAg14Fixture(
    lockVideoTrack: lockVideoTrack,
    withSpeedCurveOnV1: withSpeedCurveOnV1,
    withFileLutOnMain: withFileLutOnMain,
  );
  if (withCaption) {
    final j = doc.toJson();
    j['captions'] = <Object?>[
      {
        'id': 'cap-a',
        'version': '1',
        'trackId': 'track-caption-main',
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(2).toJson(),
        },
        'text': '字幕0',
        'language': 'zh',
        'styleEffectId': null,
        'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
        'manualFields': <Object?>[],
        'words': <Object?>[],
        'speakerId': null,
      },
    ];
    doc = ProjectDocument.fromJson(j);
  }
  if (withDissolve) {
    var serial = 0;
    doc = applyEdit(
      doc,
      SetDissolve('clip-v1', 'clip-v2', Q.of(1, 5), Q.of(1, 5)),
      newId: () => 'ag17-dissolve-${serial++}',
      nextVersion: (_) => '${100 + serial++}',
    );
  }
  return doc;
}

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _env(
  ProjectDocument doc,
) {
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

const String _unrec = 'timeline.intent.unrecognized';
const String _setCurve = 'timeline.effect.setSpeedCurve';

typedef _NP = (String, String);

// Normalized preset tables copied 1:1 from inspector_speed_curve_editor.dart.
const Map<String, List<_NP>> _presetNorm = {
  '匀速': [('0', '1'), ('1', '1')],
  '缓入加速': [('0', '1/4'), ('1/2', '1'), ('1', '2')],
  '高潮减速': [('0', '2'), ('2/3', '1'), ('1', '1/2')],
  '蒙太奇快切': [('0', '1'), ('1/4', '3'), ('1/2', '3'), ('3/4', '1'), ('1', '1')],
  '英雄时刻': [('0', '1'), ('1/3', '1'), ('1/2', '1/2'), ('2/3', '1'), ('1', '1')],
  '子弹时间': [
    ('0', '1'),
    ('1/4', '1'),
    ('1/3', '1/4'),
    ('2/3', '1/4'),
    ('3/4', '1'),
    ('1', '1'),
  ],
};

Q _q(String s) {
  final parts = s.split('/');
  return parts.length == 1
      ? Q.of(int.parse(parts[0]))
      : Q.of(int.parse(parts[0]), int.parse(parts[1]));
}

Map? _clip(ProjectDocument doc, String id) {
  for (final t in doc.toJson()['sequences'][0]['tracks'] as List) {
    for (final c in (t as Map)['items'] as List) {
      if ((c as Map)['id'] == id) return c;
    }
  }
  return null;
}

Q _durationOf(ProjectDocument doc, String id) =>
    Q.fromJson(_clip(doc, id)!['timelineRange']['duration']);

List<Map<String, Object?>> _expectedPoints(String label, Q duration) => [
  for (final p in _presetNorm[label]!)
    {'u': (_q(p.$1) * duration).toJson(), 'rate': _q(p.$2).toJson()},
];

List<Map> _curvesOn(ProjectDocument doc, String clipId) => [
  for (final e in doc.toJson()['effects'] as List)
    if ((e as Map)['type'] == 'studio.fx/speedCurve' &&
        (e['owner'] as Map)['id'] == clipId)
      e,
];

List<Object?> _storedPoints(Map curve) => [
  for (final p in (curve['parameters'] as Map)['points'] as List)
    {'u': (p as Map)['u'], 'rate': p['rate']},
];

void _expectPointsEqual(Object? actual, List<Map<String, Object?>> expected) {
  expect(actual, isA<List>());
  final list = (actual as List).cast<Map>();
  expect(list.length, expected.length);
  for (var i = 0; i < expected.length; i++) {
    expect(Q.fromJson(Map<String, dynamic>.from(list[i]['u'] as Map)), Q.fromJson(Map<String, dynamic>.from(expected[i]['u'] as Map)), reason: 'u[$i]');
    expect(
      Q.fromJson(Map<String, dynamic>.from(list[i]['rate'] as Map)),
      Q.fromJson(Map<String, dynamic>.from(expected[i]['rate'] as Map)),
      reason: 'rate[$i]',
    );
  }
}

/// Stored document JSON. ProfessionalNleAdapter.nleDocument re-projects clip
/// ranges from microsecond session values and throws TIME_MAP_MISMATCH once a
/// 英雄时刻 curve (average rate 11/12) is stored, so post-apply assertions read
/// the exact stored document instead.
ProjectDocument _storedDoc(DesktopWorkbenchSession session) =>
    ProjectDocument.fromJson(
      Map<String, dynamic>.from(session.professional.data['nleDocument'] as Map),
    );

void main() {
  group('AG17 T1 hero moment preset apply, undo, redo', () {
    test('设置曲线变速 英雄时刻 routes setSpeedCurve with materialized rational points', () async {
      final env = _env(_buildAg17Fixture());
      final before = _content(env.port.current);
      final duration = _durationOf(env.port.current, 'clip-v1');

      final plan = _plan(
        env.port.current,
        '设置曲线变速 英雄时刻',
        selected: const ['clip-v1'],
      );
      expect(_cap(plan), _setCurve);
      expect(plan.steps.single.stepId, 's1-effect-set-speed-curve');
      expect(_args(plan)['clipId'], 'clip-v1');
      _expectPointsEqual(_args(plan)['points'], _expectedPoints('英雄时刻', duration));

      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: 'apply ${res.error?.code}');
      final curves = _curvesOn(env.port.current, 'clip-v1');
      expect(curves, hasLength(1));
      _expectPointsEqual(_storedPoints(curves.single), _expectedPoints('英雄时刻', duration));
      expect(
        env.port.current.toJson()['requiredFeatures'],
        contains('studio.craft.speed-curve.v1'),
      );
      final applied = _content(env.port.current);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);

      await env.port.redo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), applied);
    });
  });

  group('AG17 T2 remaining presets', () {
    test('each closed preset writes its own materialized points ending at clip duration', () async {
      const cases = <String, String>{
        '应用曲线变速 子弹时间': '子弹时间',
        '曲线变速 蒙太奇快切': '蒙太奇快切',
        '设置变速曲线 缓入加速': '缓入加速',
        '曲线变速 高潮减速': '高潮减速',
        '曲线变速 匀速': '匀速',
      };
      for (final entry in cases.entries) {
        final env = _env(_buildAg17Fixture());
        final duration = _durationOf(env.port.current, 'clip-v1');
        final plan = _plan(env.port.current, entry.key, selected: const ['clip-v1']);
        expect(_cap(plan), _setCurve, reason: entry.key);
        expect(_args(plan)['clipId'], 'clip-v1', reason: entry.key);
        final expected = _expectedPoints(entry.value, duration);
        _expectPointsEqual(_args(plan)['points'], expected);
        final pts = (_args(plan)['points'] as List).cast<Map>();
        expect(Q.fromJson(pts.last['u']), duration, reason: entry.key);
        expect(Q.fromJson(pts.first['u']), Q.of(0), reason: entry.key);

        final res = await _executeViaRouter(env.router, plan);
        expect(res.ok, isTrue, reason: '${entry.key} ${res.error?.code}');
        final curves = _curvesOn(env.port.current, 'clip-v1');
        expect(curves, hasLength(1), reason: entry.key);
        _expectPointsEqual(_storedPoints(curves.single), expected);
      }
    });
  });

  group('AG17 T3 keeps AG14 T2', () {
    test('curve wording without exactly one preset stays unrecognized', () {
      final doc = _buildAg17Fixture();
      for (final prompt in const [
        '设置曲线变速',
        '曲线变速',
        '曲线变速控制点',
        '设置曲线变速 控制点',
      ]) {
        expect(_cap(_plan(doc, prompt, selected: const ['clip-v1'])), _unrec, reason: prompt);
      }
      for (final prompt in const ['把选中片段加速到 2x', '把片段减速到 0.5x', '匀速']) {
        expect(
          _cap(_plan(doc, prompt, selected: const ['clip-v1'])),
          isNot(_setCurve),
          reason: prompt,
        );
      }
    });
  });

  group('AG17 T4 target fail-closed', () {
    test('no selection, multi selection, audio selection, batch and multi preset fail closed', () async {
      final env = _env(_buildAg17Fixture());
      final before = _content(env.port.current);
      final doc = env.port.current;
      final cases = <(String, List<String>?)>[
        ('设置曲线变速 英雄时刻', null),
        ('设置曲线变速 英雄时刻', const []),
        ('设置曲线变速 英雄时刻', const ['clip-v1', 'clip-v2']),
        ('设置曲线变速 英雄时刻', const ['clip-a1']),
        ('设置曲线变速 英雄时刻', const ['missing-clip']),
        ('全部片段曲线变速 英雄时刻', const ['clip-v1']),
        ('所有片段曲线变速 英雄时刻', const ['clip-v1']),
        ('设置曲线变速 英雄时刻 子弹时间', const ['clip-v1']),
      ];
      for (final c in cases) {
        final plan = _plan(doc, c.$1, selected: c.$2);
        expect(_cap(plan), _unrec, reason: '${c.$1} ${c.$2}');
        await _executeViaRouter(env.router, plan);
        expect(_content(env.port.current), before, reason: '${c.$1} ${c.$2}');
      }
    });
  });

  group('AG17 T5 replace existing curve', () {
    test('clip with one curve still routes setSpeedCurve and undo restores old curve', () async {
      final env = _env(_buildAg17Fixture(withSpeedCurveOnV1: true));
      final before = _content(env.port.current);
      final oldPoints = _storedPoints(_curvesOn(env.port.current, 'clip-v1').single);
      final duration = _durationOf(env.port.current, 'clip-v1');

      final plan = _plan(env.port.current, '曲线变速 子弹时间', selected: const ['clip-v1']);
      expect(_cap(plan), _setCurve);
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: 'apply ${res.error?.code}');
      final curves = _curvesOn(env.port.current, 'clip-v1');
      expect(curves, hasLength(1));
      expect(curves.single['id'], 'fx-speed-v1');
      _expectPointsEqual(_storedPoints(curves.single), _expectedPoints('子弹时间', duration));

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      _expectPointsEqual(
        _storedPoints(_curvesOn(env.port.current, 'clip-v1').single),
        oldPoints.cast<Map<String, Object?>>(),
      );
    });
  });

  group('AG17 T6 document errors inline', () {
    test('locked track returns FIELD_LOCKED and transition clip returns UNSUPPORTED_EDIT_TECHNIQUE', () async {
      final locked = _env(_buildAg17Fixture(lockVideoTrack: true));
      final lockedBefore = _content(locked.port.current);
      final lockedPlan = _plan(
        locked.port.current,
        '设置曲线变速 英雄时刻',
        selected: const ['clip-v1'],
      );
      expect(_cap(lockedPlan), _setCurve);
      final dry = await locked.router.execute(lockedPlan);
      expect(dry.ok, isFalse);
      expect(dry.error?.code, 'FIELD_LOCKED');
      expect(_content(locked.port.current), lockedBefore);

      final tr = _env(_buildAg17Fixture(withDissolve: true));
      expect(tr.port.current.toJson()['transitions'], hasLength(1));
      final trBefore = _content(tr.port.current);
      final trPlan = _plan(
        tr.port.current,
        '设置曲线变速 英雄时刻',
        selected: const ['clip-v1'],
      );
      expect(_cap(trPlan), _setCurve);
      final trDry = await tr.router.execute(trPlan);
      expect(trDry.ok, isFalse);
      expect(trDry.error?.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(_content(tr.port.current), trBefore);
    });
  });

  group('AG17 T7 existing branches and inline approval', () {
    testWidgets('T1 does not hijack AG14/AG16 branches; stages 设置曲线变速 英雄时刻 into the inline approval card', (tester) async {
      final withCurve = _buildAg17Fixture(withSpeedCurveOnV1: true);
      expect(
        _cap(_plan(withCurve, '移除曲线变速', selected: const ['clip-v1'])),
        'timeline.effect.removeSpeedCurve',
      );
      expect(
        _cap(_plan(withCurve, '停用曲线变速', selected: const ['clip-v1'])),
        isNot(_setCurve),
      );
      expect(
        _cap(_plan(withCurve, '曲线变速关键帧', selected: const ['clip-v1'])),
        _unrec,
      );
      expect(
        _cap(_plan(_buildAg17Fixture(withFileLutOnMain: true), '移除 LUT')),
        'timeline.effect.removeFileLut',
      );
      expect(
        _cap(_plan(_buildAg17Fixture(withCaption: true), '字幕样式设为黑底白字')),
        'timeline.caption.setStyle',
      );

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

      session.professional.bindNleDocument(_buildAg17Fixture());
      session.selectClip('clip-v1');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('creation-hub-agent')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('agent-input')), '设置曲线变速 英雄时刻');
      final stage = find.byKey(const Key('shell-agent-stage-demo'));
      await tester.ensureVisible(stage);
      await tester.tap(stage);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);

      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
      }
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();

      final approve = find.byKey(const Key('agent-diff-confirm'));
      await tester.ensureVisible(approve);
      await tester.tap(approve);
      await tester.pumpAndSettle();
      expect(find.text('已应用'), findsWidgets);
      expect(_curvesOn(_storedDoc(session), 'clip-v1'), hasLength(1));

      final undoBtn = find.byKey(const Key('agent-diff-undo'));
      await tester.ensureVisible(undoBtn);
      await tester.tap(undoBtn);
      await tester.pumpAndSettle();
      expect(find.text('已撤销'), findsWidgets);
      expect(_curvesOn(_storedDoc(session), 'clip-v1'), isEmpty);
    });
  });

  group('AG17 T8 static redline guard and order', () {
    test('agent_approval_diff_card.dart stays Web-safe and P1 < T1 (AG17) < Q1 < K1', () {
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
      final h6 = source.indexOf('// AG7 H6.');
      final s1 = source.indexOf('// S1 (AG16)');
      final r1 = source.indexOf('// R1 (AG15)');
      final p1 = source.indexOf('// P1 (AG13)');
      final t1 = source.indexOf('// T1 (AG17)');
      final q1 = source.indexOf('// Q1 (AG14)');
      final k1 = source.indexOf('// K1 (AG8). Keyframe', q1);
      expect(t1 >= 0, isTrue, reason: '// T1 (AG17) marker missing');
      expect(p1 >= 0 && t1 > p1 && q1 > t1 && k1 > q1, isTrue);
      expect(h6 >= 0 && s1 > h6 && r1 > s1, isTrue);
    });
  });
}
