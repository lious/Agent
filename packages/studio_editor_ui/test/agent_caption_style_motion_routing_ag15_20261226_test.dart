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

const String _sampleCubeText = '''TITLE "AG15 Test Identity LUT"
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

var _ag15Seq = 0;

ProjectDocument _apply(ProjectDocument d, EditOperation op) => applyEdit(
  d,
  op,
  newId: () => 'ag15-id-${_ag15Seq++}',
  nextVersion: (_) => '${_ag15Seq++}',
);

Map<String, Object?> _ag15Caption(String id, int index) => {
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

ProjectDocument _buildAg15Fixture({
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
    'projectId': 'proj-ag15-caption-routing',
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
      for (var i = 0; i < captionIds.length; i++) _ag15Caption(captionIds[i], i),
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


ProjectDocument _withStyle(ProjectDocument doc, String captionId) => _apply(
  doc,
  SetCaptionStyle(captionId: captionId, parameters: {'fontSize': 48}),
);

ProjectDocument _withMotion(ProjectDocument doc, String captionId, CaptionMotionSpec spec) =>
    _apply(doc, SetCaptionMotion(captionId: captionId, spec: spec));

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

List<Map> _captions(ProjectDocument doc) =>
    (doc.toJson()['captions'] as List).cast<Map>();

Map<String, dynamic>? _styleOf(ProjectDocument doc, String id) =>
    readProjectCaptionStyle(doc.toJson(), id);

Map<String, Object?>? _motionOf(ProjectDocument doc, String id) =>
    readProjectCaptionMotion(doc.toJson()).byCaptionId[id]?.toJson();

Map _spec(TimelineEditPlan plan) => _args(plan)['spec'] as Map;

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
  group('AG15 T1 remove caption style', () {
    test('single caption with style: routes, applies, undoes, redoes; no-style caption is a no-op success', () async {
      final styled = _withStyle(_buildAg15Fixture(), 'cap-a');
      expect(_styleOf(styled, 'cap-a'), isNotNull);
      final env = _env(styled);
      final before = _content(env.port.current);

      final plan = _plan(env.port.current, '移除字幕样式');
      expect(_cap(plan), 'timeline.caption.removeStyle');
      expect(_args(plan), {'captionId': 'cap-a'});

      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue);
      expect(_styleOf(env.port.current, 'cap-a'), isNull);
      expect(_captions(env.port.current).single['styleEffectId'], isNull);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_styleOf(env.port.current, 'cap-a'), isNull);

      final plain = _env(_buildAg15Fixture());
      final noop = _plan(plain.port.current, '去掉字幕样式');
      expect(_cap(noop), 'timeline.caption.removeStyle');
      final noopRes = await _executeViaRouter(plain.router, noop);
      expect(noopRes.ok, isTrue);
    });
  });

  group('AG15 T2 remove caption style fail-closed', () {
    test('ambiguous target, set style and disable style fail closed; locked caption track returns FIELD_LOCKED', () async {
      final two = _buildAg15Fixture(captionIds: const ['cap-a', 'cap-b']);
      for (final prompt in const ['移除字幕样式', '设置字幕样式', '停用字幕样式']) {
        final doc = prompt == '移除字幕样式' ? two : _buildAg15Fixture();
        final plan = _plan(doc, prompt);
        expect(_cap(plan), _unrec, reason: prompt);
      }
      // AG18: disabling an existing style only flips enabled and keeps parameters.
      // A caption with no style entry still stays unrecognized on disable (AG18 T3).
      final styledJson = _buildAg15Fixture().toJson();
      styledJson['extensions'] = <String, Object?>{
        'studio.caption_style.v1': {
          'schema': 'studio.caption_style.v1',
          'byCaptionId': {
            'cap-a': {
              'enabled': true,
              'parameters': {'presetId': 'black_box', 'fontSize': 48},
            },
          },
        },
      };
      final styledDisable = _plan(ProjectDocument.fromJson(styledJson), '停用字幕样式');
      expect(_cap(styledDisable), 'timeline.caption.setStyle');
      expect(_args(styledDisable)['enabled'], isFalse);
      expect(
        Map<String, Object?>.from(_args(styledDisable)['parameters'] as Map),
        {'presetId': 'black_box', 'fontSize': 48},
      );
      final env = _env(two);
      final before = _content(env.port.current);
      await _executeViaRouter(env.router, _plan(env.port.current, '移除字幕样式'));
      expect(_content(env.port.current), before);
      expect(_captions(env.port.current).length, 2);

      final lockedJson = _buildAg15Fixture(lockCaptionTrack: true).toJson();
      lockedJson['extensions'] = <String, Object?>{
        'studio.caption_style.v1': {
          'schema': 'studio.caption_style.v1',
          'byCaptionId': {
            'cap-a': {'enabled': true, 'parameters': {'fontSize': 48}},
          },
        },
      };
      final locked = _env(ProjectDocument.fromJson(lockedJson));
      expect(_styleOf(locked.port.current, 'cap-a'), isNotNull);
      final lockedBefore = _content(locked.port.current);
      final lockedPlan = _plan(locked.port.current, '移除字幕样式');
      expect(_cap(lockedPlan), 'timeline.caption.removeStyle');
      final dry = await locked.router.execute(lockedPlan);
      expect(dry.ok, isFalse);
      expect(dry.error?.code, 'FIELD_LOCKED');
      expect(_content(locked.port.current), lockedBefore);
    });
  });

  group('AG15 T3 selected caption priority', () {
    test('one selected caption id wins; two selected caption ids fail closed; named id wins', () {
      final two = _buildAg15Fixture(captionIds: const ['cap-a', 'cap-b']);
      final one = _plan(two, '清除字幕样式', selected: const ['cap-b', 'clip-v1']);
      expect(_cap(one), 'timeline.caption.removeStyle');
      expect(_args(one)['captionId'], 'cap-b');

      final both = _plan(two, '清除字幕样式', selected: const ['cap-a', 'cap-b']);
      expect(_cap(both), _unrec);

      final named = _plan(two, '移除字幕 cap-a 的样式', selected: const ['cap-b']);
      expect(_cap(named), 'timeline.caption.removeStyle');
      expect(_args(named)['captionId'], 'cap-a');
    });
  });

  group('AG15 T4 enter / exit motion presets', () {
    test('fade in, slide in with direction, explicit duration and fade out; undo / redo', () async {
      final env = _env(_buildAg15Fixture());

      final fade = _plan(env.port.current, '字幕渐显入场');
      expect(_cap(fade), 'timeline.caption.setMotion');
      expect(_args(fade)['captionId'], 'cap-a');
      expect(_spec(fade)['enter'], {'preset': 'fadeIn', 'durationMs': 300, 'direction': null, 'easing': 'easeOut'});

      final up = _plan(env.port.current, '字幕上滑入场');
      expect(_cap(up), 'timeline.caption.setMotion');
      final upEnter = _spec(up)['enter'] as Map;
      expect(upEnter['preset'], 'slideIn');
      expect(upEnter['direction'], 'up');
      expect(upEnter['durationMs'], 350);

      final left = _plan(env.port.current, '字幕左滑入场 500毫秒');
      final leftEnter = _spec(left)['enter'] as Map;
      expect(leftEnter['preset'], 'slideIn');
      expect(leftEnter['direction'], 'left');
      expect(leftEnter['durationMs'], 500);

      final out = _plan(env.port.current, '字幕渐隐出场');
      expect(_cap(out), 'timeline.caption.setMotion');
      final exit = _spec(out)['exit'] as Map;
      expect(exit['preset'], 'fadeOut');
      expect(exit['durationMs'], 250);

      final before = _content(env.port.current);
      final res = await _executeViaRouter(env.router, fade);
      expect(res.ok, isTrue);
      expect((_motionOf(env.port.current, 'cap-a')!['enter'] as Map)['preset'], 'fadeIn');
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      await env.port.redo(expectedRevision: env.port.revision);
      expect((_motionOf(env.port.current, 'cap-a')!['enter'] as Map)['preset'], 'fadeIn');
    });
  });

  group('AG15 T5 loop / word highlight and preserving other slots', () {
    test('karaoke and breathe keep existing fadeIn; ambiguous bounce and two presets fail closed', () {
      final doc = _withMotion(
        _buildAg15Fixture(),
        'cap-a',
        CaptionMotionSpec(enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300)),
      );
      final karaoke = _plan(doc, '字幕卡拉OK高亮');
      expect(_cap(karaoke), 'timeline.caption.setMotion');
      expect((_spec(karaoke)['wordHighlight'] as Map)['mode'], 'karaoke');
      expect((_spec(karaoke)['enter'] as Map)['preset'], 'fadeIn');

      final breathe = _plan(doc, '字幕呼吸循环');
      expect(_cap(breathe), 'timeline.caption.setMotion');
      expect(_spec(breathe)['loop'], {'preset': 'breathe', 'cycleMs': 1200, 'amplitudePermille': 60});
      expect((_spec(breathe)['enter'] as Map)['preset'], 'fadeIn');

      expect(_cap(_plan(doc, '字幕弹跳')), _unrec);
      expect(_cap(_plan(doc, '字幕渐显入场并渐隐出场')), _unrec);
    });
  });

  group('AG15 T6 clear motion', () {
    test('clear all motion omits spec and removes entry with undo; partial slot clear fails closed', () async {
      final doc = _withMotion(
        _buildAg15Fixture(),
        'cap-a',
        CaptionMotionSpec(enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300)),
      );
      final env = _env(doc);
      final before = _content(env.port.current);
      final plan = _plan(env.port.current, '清除字幕动效');
      expect(_cap(plan), 'timeline.caption.setMotion');
      expect(_args(plan)['captionId'], 'cap-a');
      expect(_args(plan).containsKey('spec'), isFalse);

      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue);
      expect(_motionOf(env.port.current, 'cap-a'), isNull);
      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);

      expect(_cap(_plan(doc, '清除字幕入场动效')), _unrec);
    });
  });

  group('AG15 T7 existing branches and inline approval', () {

    testWidgets(
      'stages 移除字幕样式 into AgentApprovalDiffCard, applies & undoes with zero dialogs and zero overflow on 3 viewports',
      (tester) async {
        // Existing branches stay untouched by R1 (AG15).
        final doc = _buildAg15Fixture();
        final add = _plan(doc, '添加字幕：你好', playhead: Q.of(8));
        expect(_cap(add), 'timeline.caption.set');
        final env = _env(doc);
        final res = await _executeViaRouter(env.router, add);
        expect(res.ok, isTrue);
        expect(_captions(env.port.current).length, 2);

        expect(_cap(_plan(doc, '锁定字幕轨')), 'timeline.track.setState');
        final marker = _cap(_plan(doc, '添加标记 字幕样式'));
        expect(marker == 'timeline.caption.removeStyle' || marker == 'timeline.caption.setMotion', isFalse);
        final bare = _cap(_plan(doc, '渐显'));
        expect(bare == 'timeline.caption.setMotion', isFalse);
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

        session.professional.bindNleDocument(_withStyle(_buildAg15Fixture(), 'cap-a'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(const Key('agent-input')), '移除字幕样式');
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
        expect(_styleOf(session.professional.nleDocument, 'cap-a'), isNull);

        final undoBtn = find.byKey(const Key('agent-diff-undo'));
        await tester.ensureVisible(undoBtn);
        await tester.tap(undoBtn);
        await tester.pumpAndSettle();
        expect(find.text('已撤销'), findsWidgets);
      },
    );
  });

  group('AG15 T8 static redline guard and order', () {
    test('agent_approval_diff_card.dart stays Web-safe and R1 (AG15) precedes 1. Caption', () {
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
      final r1 = source.indexOf('// R1 (AG15)');
      final caption = source.indexOf('// 1. Caption intent');
      final p1 = source.indexOf('// P1 (AG13)');
      final q1 = source.indexOf('// Q1 (AG14)');
      final k1 = source.indexOf('// K1 (AG8). Keyframe', q1);
      expect(h6 >= 0 && r1 > h6 && caption > r1, isTrue);
      expect(caption >= 0 && p1 > caption && q1 > p1 && k1 > q1, isTrue);
    });
  });
}
