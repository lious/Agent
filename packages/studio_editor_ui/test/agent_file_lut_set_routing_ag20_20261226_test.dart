import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';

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

const String _ag20CustomWarmCube = """TITLE "AG20 Custom Warm Cube"
LUT_3D_SIZE 2
0.02 0.00 0.00
1.00 0.05 0.00
0.05 0.96 0.00
1.00 0.96 0.05
0.00 0.00 0.90
1.00 0.05 0.90
0.05 0.95 0.90
1.00 0.98 0.92
""";

List<Map<String, dynamic>> _ag20SequenceFileLuts(ProjectDocument doc) {
  final effects = doc.toJson()['effects'] as List? ?? const [];
  return [
    for (final e in effects)
      if (e is Map &&
          e['type'] is String &&
          isS2FileLutEffectType(e['type'] as String) &&
          (e['owner'] as Map?)?['kind'] == 'sequence')
        Map<String, dynamic>.from(e),
  ];
}

void main() {
  group('Slice AG20 T1: CapCut built-in 6 deterministic LUT presets', () {
    final cases = <({String label, String prompt, String expectedTitle})>[
      (label: '暖色胶片', prompt: '给时间线套用暖色胶片 LUT', expectedTitle: 'Warm Film'),
      (label: 'warm film', prompt: 'apply warm film lut', expectedTitle: 'Warm Film'),
      (label: '电影冷调', prompt: '应用电影冷调滤镜 LUT', expectedTitle: 'Cinematic Cool'),
      (
        label: 'cinematic cool',
        prompt: 'set cinematic cool lut',
        expectedTitle: 'Cinematic Cool',
      ),
      (label: '黑白胶片', prompt: '给序列加黑白胶片 LUT', expectedTitle: 'Monochrome Film'),
      (label: 'bw', prompt: 'apply bw lut', expectedTitle: 'Monochrome Film'),
      (label: '鲜明', prompt: '套用鲜明 LUT 滤镜', expectedTitle: 'Vivid'),
      (label: 'vivid', prompt: 'set vivid lut', expectedTitle: 'Vivid'),
      (label: '复古', prompt: '添加复古 LUT', expectedTitle: 'Vintage'),
      (label: 'vintage', prompt: 'apply vintage lut', expectedTitle: 'Vintage'),
      (label: '原片恒等', prompt: '应用原片恒等 LUT', expectedTitle: 'Identity'),
      (label: 'identity', prompt: 'apply identity lut', expectedTitle: 'Identity'),
    ];

    for (final c in cases) {
      test(
        'routes ${c.label} preset to timeline.effect.setFileLut and roundtrips apply/undo/redo',
        () async {
          final env = _env(_buildAg19BaseFixture());
          final before = _content(env.port.current);
          final plan = _plan(env.port.current, c.prompt);
          expect(_cap(plan), 'timeline.effect.setFileLut');
          final cubeText = _args(plan)['cubeText'] as String;
          expect(cubeText, contains(c.expectedTitle));
          expect(() => validateS2FileLutCubeTextForWrite(cubeText), returnsNormally);

          final res = await _executeViaRouter(env.router, plan);
          expect(res.ok, isTrue, reason: res.error?.message);
          expect(_ag20SequenceFileLuts(env.port.current), hasLength(1));
          expect(
            (_ag20SequenceFileLuts(env.port.current).single['parameters'] as Map)['cubeText'],
            cubeText,
          );
          final applied = _content(env.port.current);

          await env.port.undo(expectedRevision: env.port.current.revision);
          expect(_content(env.port.current), before);
          expect(_ag20SequenceFileLuts(env.port.current), isEmpty);

          await env.port.redo(expectedRevision: env.port.current.revision);
          expect(_content(env.port.current), applied);
          expect(_ag20SequenceFileLuts(env.port.current), hasLength(1));
        },
      );
    }
  });

  group('Slice AG20 T2: inline .cube text (fenced & plain) + replace existing LUT', () {
    test('extracts fenced cube block, replaces existing LUT, and undo/redo restores prior LUT', () async {
      final env = _env(_buildAg19BaseFixture(withFileLutOnMain: true));
      final before = _content(env.port.current);
      final prompt = '请给主序列应用下面这个 LUT：\n```cube\n$_ag20CustomWarmCube```';
      final plan = _plan(env.port.current, prompt);
      expect(_cap(plan), 'timeline.effect.setFileLut');
      final extracted = _args(plan)['cubeText'] as String;
      expect(extracted, contains('AG20 Custom Warm Cube'));
      expect(() => validateS2FileLutCubeTextForWrite(extracted), returnsNormally);

      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: res.error?.message);
      final afterApply = _ag20SequenceFileLuts(env.port.current);
      expect(afterApply, hasLength(1));
      expect((afterApply.single['parameters'] as Map)['cubeText'], extracted);
      final applied = _content(env.port.current);

      await env.port.undo(expectedRevision: env.port.current.revision);
      expect(_content(env.port.current), before);
      final afterUndo = _ag20SequenceFileLuts(env.port.current);
      expect(afterUndo, hasLength(1));
      expect((afterUndo.single['parameters'] as Map)['cubeText'], _sampleCubeText);

      await env.port.redo(expectedRevision: env.port.current.revision);
      expect(_content(env.port.current), applied);
      final afterRedo = _ag20SequenceFileLuts(env.port.current);
      expect(afterRedo, hasLength(1));
      expect((afterRedo.single['parameters'] as Map)['cubeText'], extracted);
    });

    test('extracts unfenced inline cube text starting at TITLE/LUT_3D_SIZE', () async {
      final env = _env(_buildAg19BaseFixture());
      final prompt = '导入 LUT\n$_ag20CustomWarmCube';
      final plan = _plan(env.port.current, prompt);
      expect(_cap(plan), 'timeline.effect.setFileLut');
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: res.error?.message);
      expect(_ag20SequenceFileLuts(env.port.current), hasLength(1));
    });
  });

  group('Slice AG20 T3: bare, ambiguous, and unknown preset prompts fail closed', () {
    test('bare set LUT, multi-preset conflict, and unknown preset return unrecognized', () {
      final doc = _buildAg19BaseFixture();
      for (final prompt in const [
        '设置 LUT',
        '添加 LUT',
        '应用滤镜 LUT',
        '应用暖色胶片和黑白 LUT',
        'apply warm film and vintage lut',
        '应用赛博霓虹 LUT',
      ]) {
        expect(_cap(_plan(doc, prompt)), _unrec, reason: 'prompt=$prompt');
      }
    });
  });

  group('Slice AG20 T4: invalid / truncated / oversized .cube fail closed', () {
    test('truncated cube, invalid size, and >262144B cube return unrecognized', () {
      final doc = _buildAg19BaseFixture();
      const truncatedCube = 'TITLE "Bad"\nLUT_3D_SIZE 2\n0.0 0.0 0.0\n1.0 0.0 0.0\n';
      const badSizeCube = 'LUT_3D_SIZE 1\n0.0 0.0 0.0\n';
      final oversizedCube =
          'TITLE "${'A' * 262200}"\nLUT_3D_SIZE 2\n'
          '0.0 0.0 0.0\n1.0 0.0 0.0\n0.0 1.0 0.0\n1.0 1.0 0.0\n'
          '0.0 0.0 1.0\n1.0 0.0 1.0\n0.0 1.0 1.0\n1.0 1.0 1.0\n';

      expect(_cap(_plan(doc, '应用 LUT\n$truncatedCube')), _unrec);
      expect(_cap(_plan(doc, '应用 LUT\n$badSizeCube')), _unrec);
      expect(_cap(_plan(doc, '应用 LUT\n$oversizedCube')), _unrec);
    });
  });

  group('Slice AG20 T5: existing AG14 removeFileLut / setEnabled zero regression', () {
    test('remove, disable fail-closed, and enable on sequence LUT remain handled by AG14', () {
      final activeLutDoc = _buildAg19BaseFixture(
        withFileLutOnMain: true,
        fileLutEnabled: true,
      );
      expect(_cap(_plan(activeLutDoc, '移除 LUT')), 'timeline.effect.removeFileLut');
      expect(_cap(_plan(activeLutDoc, '移除暖色胶片 LUT')), 'timeline.effect.removeFileLut');
      expect(_cap(_plan(activeLutDoc, '停用 LUT')), _unrec);
      expect(_cap(_plan(activeLutDoc, '禁用滤镜 LUT')), _unrec);

      final disabledLutDoc = _buildAg19BaseFixture(
        withFileLutOnMain: true,
        fileLutEnabled: false,
      );
      expect(_cap(_plan(disabledLutDoc, '启用 LUT')), 'timeline.effect.setEnabled');
    });
  });

  group('Slice AG20 T6: cross-domain mutual exclusion', () {
    test('mixed crop/keyframe/colorBasic/speedCurve/mask/caption/bus prompts are not hijacked', () {
      final doc = _buildAg19BaseFixture();
      expect(
        _cap(_plan(doc, '裁剪左边关键帧 加 LUT', selected: const ['clip-v1'], playhead: Q.of(1))),
        _unrec,
      );
      expect(
        _cap(_plan(doc, '曝光 +1', selected: const ['clip-v1'])),
        'timeline.effect.setColorBasic',
      );
      expect(
        _cap(_plan(doc, '应用暖色胶片 LUT 并加蒙版', selected: const ['clip-v1'])),
        _unrec,
      );
      expect(
        _cap(_plan(doc, '应用暖色胶片 LUT 并加变速曲线', selected: const ['clip-v1'])),
        _unrec,
      );
      expect(
        _cap(_plan(doc, '应用暖色胶片 LUT 并修改字幕样式', selected: const ['cap-a'])),
        _unrec,
      );
      expect(
        _cap(_plan(doc, '应用暖色胶片 LUT 并把 A1 路由到 BGM 母线')),
        _unrec,
      );
    });
  });

  group('Slice AG20 T7: static Web-safe & redline guard', () {
    test('agent_approval_diff_card.dart AG20 helper section obeys all redlines', () {
      final src = File('lib/agent_approval_diff_card.dart').readAsStringSync();
      final idx = src.indexOf('/// W1 (AG20).');
      expect(idx, greaterThan(0), reason: 'AG20 helper section must exist');
      final section = src.substring(idx);
      for (final forbidden in const [
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'syncLock',
        'SetAudioTrackState',
        'LimiterExportAdmission',
        'Color(0x',
      ]) {
        expect(section.contains(forbidden), isFalse, reason: 'Forbidden token: $forbidden');
      }
    });
  });
}
