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

const String _ag14Unrec = 'timeline.intent.unrecognized';

const String _sampleCubeText = '''
TITLE "AG14 Test Identity LUT"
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
    'projectId': 'proj-ag14-effect-routing',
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createAg14Router({
  bool lockVideoTrack = false,
  bool withSpeedCurveOnV1 = false,
  bool withSecondEffectOnV1 = false,
  bool withFileLutOnMain = false,
  bool fileLutEnabled = true,
  bool withColorBasicOnV1 = false,
  bool withMaskOnV1 = false,
}) {
  final doc = _buildAg14Fixture(
    lockVideoTrack: lockVideoTrack,
    withSpeedCurveOnV1: withSpeedCurveOnV1,
    withSecondEffectOnV1: withSecondEffectOnV1,
    withFileLutOnMain: withFileLutOnMain,
    fileLutEnabled: fileLutEnabled,
    withColorBasicOnV1: withColorBasicOnV1,
    withMaskOnV1: withMaskOnV1,
  );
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

void main() {
  group('AG14 T1 removeSpeedCurve', () {
    test('routes, applies, undoes and redoes cleanly for single selected clip with speed curve', () async {
      final env = _createAg14Router(withSpeedCurveOnV1: true);
      final before = _content(env.port.current);

      final plan = _plan(
        env.port.current,
        '移除曲线变速',
        selected: const ['clip-v1'],
      );
      expect(_cap(plan), 'timeline.effect.removeSpeedCurve');
      expect(_args(plan), {'effectId': 'fx-speed-v1'});

      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue);
      final effectsAfter = env.port.current.toJson()['effects'] as List;
      expect(effectsAfter.where((e) => (e as Map)['id'] == 'fx-speed-v1'), isEmpty);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);

      await env.port.redo(expectedRevision: env.port.revision);
      final effectsRedo = env.port.current.toJson()['effects'] as List;
      expect(effectsRedo.where((e) => (e as Map)['id'] == 'fx-speed-v1'), isEmpty);
    });
  });

  group('AG14 T2 removeSpeedCurve fail-closed', () {
    test('unselected, multi-selected, missing speedCurve, or setSpeedCurve all fail closed', () {
      final withCurve = _createAg14Router(withSpeedCurveOnV1: true).port.current;
      final withoutCurve = _createAg14Router().port.current;

      expect(_cap(_plan(withCurve, '移除曲线变速')), _ag14Unrec);
      expect(
        _cap(_plan(withCurve, '移除曲线变速', selected: const ['clip-v1', 'clip-v2'])),
        _ag14Unrec,
      );
      expect(
        _cap(_plan(withoutCurve, '移除曲线变速', selected: const ['clip-v1'])),
        _ag14Unrec,
      );
      expect(
        _cap(_plan(withoutCurve, '设置曲线变速', selected: const ['clip-v1'])),
        _ag14Unrec,
      );
    });
  });

  group('AG14 T3 removeFileLut', () {
    test('routes without effectId, applies, undoes and redoes; missing LUT fails closed', () async {
      final env = _createAg14Router(withFileLutOnMain: true);
      final before = _content(env.port.current);

      final plan = _plan(env.port.current, '移除 LUT');
      expect(_cap(plan), 'timeline.effect.removeFileLut');
      expect(_args(plan).containsKey('effectId'), isFalse);

      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue);
      final effectsAfter = env.port.current.toJson()['effects'] as List;
      expect(effectsAfter.where((e) => (e as Map)['id'] == 'fx-lut-main'), isEmpty);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);

      await env.port.redo(expectedRevision: env.port.revision);
      final effectsRedo = env.port.current.toJson()['effects'] as List;
      expect(effectsRedo.where((e) => (e as Map)['id'] == 'fx-lut-main'), isEmpty);

      final noLut = _createAg14Router().port.current;
      expect(_cap(_plan(noLut, '移除 LUT')), _ag14Unrec);
      expect(_cap(_plan(noLut, '设置 LUT')), _ag14Unrec);
    });
  });

  group('AG14 T4 setEnabled on speedCurve', () {
    test('disable fails closed at the speed-curve admission boundary; enable is a routed no-op; conflicting verbs fail closed', () async {
      final env = _createAg14Router(withSpeedCurveOnV1: true);
      final before = _content(env.port.current);

      // requireSpeedCurveProfile rejects a disabled studio.fx/speedCurve
      // (apply would fail with UNSUPPORTED_EDIT_TECHNIQUE), so disable
      // wording fails closed and the document stays unchanged.
      expect(
        _cap(_plan(env.port.current, '停用曲线变速', selected: const ['clip-v1'])),
        _ag14Unrec,
      );
      expect(
        _cap(_plan(env.port.current, '停用效果', selected: const ['clip-v1'])),
        _ag14Unrec,
      );
      expect(_content(env.port.current), before);

      final enablePlan = _plan(
        env.port.current,
        '启用曲线变速',
        selected: const ['clip-v1'],
      );
      expect(_cap(enablePlan), 'timeline.effect.setEnabled');
      expect(_args(enablePlan), {'effectId': 'fx-speed-v1', 'enabled': true});
      final enableRes = await _executeViaRouter(env.router, enablePlan);
      expect(enableRes.ok, isTrue);
      final enabledFx = (env.port.current.toJson()['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['id'] == 'fx-speed-v1');
      expect(enabledFx['enabled'], isTrue);
      expect(_content(env.port.current), before);

      expect(
        _cap(_plan(env.port.current, '停用并启用曲线变速', selected: const ['clip-v1'])),
        _ag14Unrec,
      );
    });
  });

  group('AG14 T5 setEnabled on sequence LUT and unique clip effect', () {
    test('sequence LUT disable fails closed; admitted clip crop disables and re-enables with undo/redo; ambiguous 2-effect clip fails closed', () async {
      final lutEnv = _createAg14Router(withFileLutOnMain: true);
      final lutBefore = _content(lutEnv.port.current);

      // Local admission rejects a disabled sequence file LUT
      // (isAdmittedSequenceFileLut requires enabled != false), so disable
      // wording fails closed and the document stays unchanged.
      expect(_cap(_plan(lutEnv.port.current, '停用 LUT')), _ag14Unrec);
      expect(_cap(_plan(lutEnv.port.current, '禁用滤镜 LUT')), _ag14Unrec);
      expect(_content(lutEnv.port.current), lutBefore);

      final enableLut = _plan(lutEnv.port.current, '启用 LUT');
      expect(_cap(enableLut), 'timeline.effect.setEnabled');
      expect(_args(enableLut), {'effectId': 'fx-lut-main', 'enabled': true});
      final lutRes = await _executeViaRouter(lutEnv.router, enableLut);
      expect(lutRes.ok, isTrue);
      expect(_content(lutEnv.port.current), lutBefore);

      // Admitted clip effect: seed one crop on clip-v1 through the existing
      // AG11 crop route, then toggle it through Q1.
      final cropEnv = _createAg14Router();
      final seed = _plan(cropEnv.port.current, '画面裁剪左边 10%', selected: const ['clip-v1']);
      expect(_cap(seed), 'timeline.effect.setCrop');
      expect((await _executeViaRouter(cropEnv.router, seed)).ok, isTrue);
      final crop = (cropEnv.port.current.toJson()['effects'] as List).cast<Map>().single;
      expect(crop['type'], 'crop');
      final cropId = crop['id'] as String;
      final seeded = _content(cropEnv.port.current);

      final disablePlan = _plan(cropEnv.port.current, '停用效果', selected: const ['clip-v1']);
      expect(_cap(disablePlan), 'timeline.effect.setEnabled');
      expect(_args(disablePlan), {'effectId': cropId, 'enabled': false});
      expect((await _executeViaRouter(cropEnv.router, disablePlan)).ok, isTrue);
      Map cropNow() => (cropEnv.port.current.toJson()['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['id'] == cropId);
      expect(cropNow()['enabled'], isFalse);
      final disabled = _content(cropEnv.port.current);

      await cropEnv.port.undo(expectedRevision: cropEnv.port.revision);
      expect(_content(cropEnv.port.current), seeded);
      await cropEnv.port.redo(expectedRevision: cropEnv.port.revision);
      expect(_content(cropEnv.port.current), disabled);
      expect(cropNow()['enabled'], isFalse);

      // A disabled clip crop is still located and can be re-enabled.
      final enablePlan = _plan(cropEnv.port.current, '启用效果', selected: const ['clip-v1']);
      expect(_cap(enablePlan), 'timeline.effect.setEnabled');
      expect(_args(enablePlan), {'effectId': cropId, 'enabled': true});
      expect((await _executeViaRouter(cropEnv.router, enablePlan)).ok, isTrue);
      expect(cropNow()['enabled'], isTrue);
      // Entity versions keep advancing, so compare content apart from versions.
      expect(cropNow()['parameters'], crop['parameters']);

      // Generic "停用效果" with 2 effects on selected clip fails closed.
      final twoFxDoc = _createAg14Router(
        withSpeedCurveOnV1: true,
        withSecondEffectOnV1: true,
      ).port.current;
      expect(
        _cap(_plan(twoFxDoc, '停用效果', selected: const ['clip-v1'])),
        _ag14Unrec,
      );
    });
  });

  group('AG14 T6 zero regression on existing branches', () {
    test('mask, marker, caption stay on their branches; speed-curve keyframe fails closed', () {
      final docWithMask = _createAg14Router(
        withMaskOnV1: true,
        withSpeedCurveOnV1: true,
      ).port.current;

      expect(
        _cap(_plan(docWithMask, '停用蒙版', selected: const ['clip-v1'])),
        'timeline.mask.set',
      );
      expect(
        _cap(_plan(docWithMask, '添加标记 曲线变速', playhead: Q.of(1))),
        'timeline.marker.set',
      );
      expect(
        _cap(_plan(docWithMask, '添加字幕：移除曲线变速', selected: const ['clip-v1'])),
        'timeline.caption.set',
      );
      expect(
        _cap(_plan(docWithMask, '曲线变速关键帧', selected: const ['clip-v1'], playhead: Q.of(1))),
        _ag14Unrec,
      );
    });
  });

  group('AG14 T7 inline approval card & responsive zero overflow', () {
    testWidgets(
      'stages 移除曲线变速 into AgentApprovalDiffCard, applies & undoes with zero dialogs and zero overflow on 3 viewports',
      (tester) async {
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

        // Bind AG14 fixture with speed curve on clip-v1 so inline approval card has a real target.
        const clipId = 'clip-v1';
        session.professional.bindNleDocument(_buildAg14Fixture(withSpeedCurveOnV1: true));
        session.selectClip(clipId);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(const Key('agent-input')), '移除曲线变速');
        final stage = find.byKey(const Key('shell-agent-stage-demo'));
        await tester.ensureVisible(stage);
        await tester.tap(stage);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);

        // Verify responsive viewports while diff card is mounted.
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

        final undoBtn = find.byKey(const Key('agent-diff-undo'));
        await tester.ensureVisible(undoBtn);
        await tester.tap(undoBtn);
        await tester.pumpAndSettle();
        expect(find.text('已撤销'), findsWidgets);
      },
    );
  });

  group('AG14 T8 static redline guard', () {
    test('agent_approval_diff_card.dart remains 100% Web-safe with zero new imports', () {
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
      final p1 = source.indexOf('// P1 (AG13)');
      final q1 = source.indexOf('// Q1 (AG14)');
      // The P1 (AG13) comment itself mentions K1, so look for the K1 section
      // marker after Q1.
      final k1 = source.indexOf('// K1 (AG8). Keyframe', q1);
      expect(p1 >= 0 && q1 > p1 && k1 > q1, isTrue);
    });
  });
}
