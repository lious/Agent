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

var _ag16Seq = 0;

ProjectDocument _apply(ProjectDocument d, EditOperation op) => applyEdit(
  d,
  op,
  newId: () => 'ag16-id-${_ag16Seq++}',
  nextVersion: (_) => '${_ag16Seq++}',
);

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

ProjectDocument _buildAg16Fixture({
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

List<Map> _captions(ProjectDocument doc) =>
    (doc.toJson()['captions'] as List).cast<Map>();

Map<String, dynamic>? _styleOf(ProjectDocument doc, String id) =>
    readProjectCaptionStyle(doc.toJson(), id);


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


Map<String, Object?> _params(TimelineEditPlan plan) =>
    Map<String, Object?>.from(_args(plan)['parameters'] as Map);

ProjectDocument _styled(
  ProjectDocument doc,
  String captionId,
  Map<String, Object?> parameters, {
  bool enabled = true,
}) =>
    _apply(
      doc,
      SetCaptionStyle(captionId: captionId, parameters: parameters, enabled: enabled),
    );

ProjectDocument _withFont(ProjectDocument doc) {
  final json = doc.toJson();
  final hash = ((json['blobs'] as List).first as Map)['hash'];
  (json['fontRefs'] as List).add({
    'id': 'font-1',
    'family': 'DejaVu Sans',
    'style': 'Regular',
    'hash': hash,
    'licenseRef': null,
    'embedAllowed': true,
    'fallbackFamilies': <String>[],
  });
  return ProjectDocument.fromJson(json);
}

const Map<String, Object?> _blackBox = {
  'presetId': 'black_box',
  'fontSize': 44,
  'textColor': '#FFFFFF',
  'outlineColor': '#000000',
  'outlineWidth': 1,
  'backgroundColor': '#000000',
  'backgroundOpacity': 0.72,
  'bold': false,
};

void main() {
  group('AG16 T1 preset', () {
    test('黑底白字 preset writes black_box, keeps fontRef, applies, undoes and redoes', () async {
      final env = _env(_buildAg16Fixture());
      final plan = _plan(env.port.current, '字幕样式设为黑底白字');
      expect(_cap(plan), 'timeline.caption.setStyle');
      expect(_args(plan)['captionId'], 'cap-a');
      expect(_params(plan), _blackBox);
      expect(_args(plan)['enabled'], isTrue);

      final before = _content(env.port.current);
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: 'apply');
      final stored = _styleOf(env.port.current, 'cap-a');
      expect(stored, isNotNull);
      expect(stored!['enabled'], isTrue);
      expect(Map<String, Object?>.from(stored['parameters'] as Map), _blackBox);
      expect(_captions(env.port.current).single['styleEffectId'], isNull);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      await env.port.redo(expectedRevision: env.port.revision);
      expect(_styleOf(env.port.current, 'cap-a'), isNotNull);
      expect(_captions(env.port.current).single['styleEffectId'], isNull);

      final withFont = _styled(
        _withFont(_buildAg16Fixture()),
        'cap-a',
        {'fontSize': 30, 'fontRef': 'font-1', 'bold': true},
        enabled: false,
      );
      final kept = _plan(withFont, '字幕样式设为黑底白字');
      expect(_cap(kept), 'timeline.caption.setStyle');
      expect(_params(kept), {..._blackBox, 'fontRef': 'font-1'});
      expect(_args(kept)['enabled'], isTrue);
    });
  });

  group('AG16 T2 font size and merge', () {
    test('font size merges, keeps disabled state, steps by 2, and fails closed out of range', () async {
      final doc = _styled(
        _buildAg16Fixture(),
        'cap-a',
        {'fontSize': 44, 'textColor': '#FFE047', 'bold': true, 'outlineWidth': 3},
        enabled: false,
      );
      final plan = _plan(doc, '字幕字号 60');
      expect(_cap(plan), 'timeline.caption.setStyle');
      expect(_params(plan), {
        'fontSize': 60,
        'textColor': '#FFE047',
        'bold': true,
        'outlineWidth': 3,
      });
      expect(_args(plan)['enabled'], isFalse);

      final env = _env(doc);
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue, reason: 'apply');
      expect(_styleOf(env.port.current, 'cap-a')!['enabled'], isFalse);

      final bigger = _plan(doc, '字幕字号加大');
      expect(_cap(bigger), 'timeline.caption.setStyle');
      expect(_params(bigger)['fontSize'], 46);
      expect(_args(bigger)['enabled'], isFalse);

      final fresh = _buildAg16Fixture();
      final freshSize = _plan(fresh, '字幕字号 60');
      expect(_cap(freshSize), 'timeline.caption.setStyle');
      expect(_params(freshSize)['fontSize'], 60);
      expect(_params(freshSize)['presetId'], 'clean_white');
      expect(_args(freshSize)['enabled'], isTrue);

      for (final prompt in const ['字幕字号 200', '字幕字号 12.5', '设置字幕样式']) {
        expect(_cap(_plan(doc, prompt)), _unrec, reason: prompt);
      }
    });
  });

  group('AG16 T3 color, outline, background and bold', () {
    test('field edits map to C1 vocabulary and unknown colors fail closed', () {
      final doc = _buildAg16Fixture();
      final yellow = _plan(doc, '字幕颜色改成黄色');
      expect(_cap(yellow), 'timeline.caption.setStyle');
      expect(_params(yellow)['textColor'], '#FFE047');

      final red = _plan(doc, '字幕颜色 #f00');
      expect(_cap(red), 'timeline.caption.setStyle');
      expect(_params(red)['textColor'], '#FF0000');

      final outline = _plan(doc, '字幕粗描边');
      expect(_cap(outline), 'timeline.caption.setStyle');
      expect(_params(outline)['outlineWidth'], 4);

      final bgOn = _plan(doc, '字幕开启底色');
      expect(_cap(bgOn), 'timeline.caption.setStyle');
      expect(_params(bgOn)['backgroundOpacity'], 0.72);
      expect(_params(bgOn)['backgroundColor'], '#000000');

      final styledBg = _styled(doc, 'cap-a', {
        'fontSize': 44,
        'backgroundColor': '#000000',
        'backgroundOpacity': 0.72,
      });
      final bgOff = _plan(styledBg, '字幕去掉底色');
      expect(_cap(bgOff), 'timeline.caption.setStyle');
      expect(_params(bgOff)['backgroundOpacity'], 0.0);
      expect(_params(bgOff)['fontSize'], 44);

      final bold = _plan(doc, '字幕加粗');
      expect(_cap(bold), 'timeline.caption.setStyle');
      expect(_params(bold)['bold'], isTrue);

      expect(_cap(_plan(doc, '字幕颜色改成紫色')), _unrec);
    });
  });

  group('AG16 T4 font, alignment, position and vocabulary guard', () {
    test('registered font, alignment, top position route; missing font and U3 vocabulary fail closed', () {
      final doc = _withFont(_buildAg16Fixture());
      final font = _plan(doc, '字幕字体 font-1');
      expect(_cap(font), 'timeline.caption.setStyle');
      expect(_params(font)['fontRef'], 'font-1');

      expect(_cap(_plan(doc, '字幕字体 missing')), _unrec);

      final align = _plan(doc, '字幕左对齐');
      expect(_cap(align), 'timeline.caption.setStyle');
      expect(_params(align)['alignment'], 'left');

      final top = _plan(doc, '字幕位置顶部');
      expect(_cap(top), 'timeline.caption.setStyle');
      final rect = (_params(top)['layoutRect'] as List).cast<num>();
      expect(rect.length, 4);
      expect(rect[1], 0.05);
      expect(rect[0], 0.1);
      expect(rect[2], 0.8);
      expect(rect[3], 0.15);

      final u3 = _styled(doc, 'cap-a', {'fontSizePx': 40});
      expect(_cap(_plan(u3, '字幕字号 60')), _unrec);
    });
  });

  group('AG16 T5 target resolution and fail-closed', () {
    test('ambiguous captions fail closed; selection and named id resolve; batch and mixed motion fail closed', () async {
      final two = _buildAg16Fixture(captionIds: const ['cap-a', 'cap-b']);
      final env = _env(two);
      final before = _content(env.port.current);
      expect(_cap(_plan(env.port.current, '字幕字号 60')), _unrec);
      await _executeViaRouter(env.router, _plan(env.port.current, '字幕字号 60'));
      expect(_content(env.port.current), before);
      expect(_captions(env.port.current).length, 2);

      final one = _plan(two, '字幕字号 60', selected: const ['cap-b', 'clip-v1']);
      expect(_cap(one), 'timeline.caption.setStyle');
      expect(_args(one)['captionId'], 'cap-b');

      expect(_cap(_plan(two, '字幕字号 60', selected: const ['cap-a', 'cap-b'])), _unrec);

      final named = _plan(two, '字幕 cap-a 字号 60', selected: const ['cap-b']);
      expect(_cap(named), 'timeline.caption.setStyle');
      expect(_args(named)['captionId'], 'cap-a');

      final single = _buildAg16Fixture();
      expect(_cap(_plan(single, '全部字幕字号 60')), _unrec);
      expect(_cap(_plan(single, '字幕样式渐显入场')), _unrec);
    });
  });

  group('AG16 T6 locked track and document errors', () {
    test('locked caption track returns FIELD_LOCKED and rich caption returns CAPTION_RICH_EDIT_NOT_IMPLEMENTED', () async {
      final locked = _env(_buildAg16Fixture(lockCaptionTrack: true));
      final lockedBefore = _content(locked.port.current);
      final lockedPlan = _plan(locked.port.current, '字幕字号 60');
      expect(_cap(lockedPlan), 'timeline.caption.setStyle');
      final dry = await locked.router.execute(lockedPlan);
      expect(dry.ok, isFalse);
      expect(dry.error?.code, 'FIELD_LOCKED');
      expect(_content(locked.port.current), lockedBefore);

      final richJson = _buildAg16Fixture(captionIds: const ['cap-a', 'cap-b']).toJson();
      ((richJson['captions'] as List)[1] as Map)['speakerId'] = 'speaker-rich';
      final rich = _env(ProjectDocument.fromJson(richJson));
      final richBefore = _content(rich.port.current);
      final richPlan = _plan(rich.port.current, '字幕 cap-a 字号 60');
      expect(_cap(richPlan), 'timeline.caption.setStyle');
      final richDry = await rich.router.execute(richPlan);
      expect(richDry.ok, isFalse);
      expect(richDry.error?.code, 'CAPTION_RICH_EDIT_NOT_IMPLEMENTED');
      expect(_content(rich.port.current), richBefore);
    });
  });

  group('AG16 T7 existing branches and inline approval', () {
    testWidgets('S1 does not hijack existing branches; stages 字幕样式设为黑底白字 into the inline approval card', (tester) async {
      final doc = _styled(_buildAg16Fixture(), 'cap-a', {'fontSize': 48});
      expect(_cap(_plan(doc, '移除字幕样式')), 'timeline.caption.removeStyle');
      expect(_cap(_plan(doc, '停用字幕样式')), 'timeline.caption.setStyle');
      expect(_args(_plan(doc, '停用字幕样式'))['enabled'], isFalse);
      expect(_cap(_plan(doc, '字幕渐显入场')), 'timeline.caption.setMotion');
      expect(_cap(_plan(doc, '添加字幕：你好', playhead: Q.of(8))), 'timeline.caption.set');
      expect(_cap(_plan(doc, '锁定字幕轨')), 'timeline.track.setState');
      expect(_cap(_plan(doc, '添加标记 字幕样式')), isNot('timeline.caption.setStyle'));
      expect(_cap(_plan(doc, '背景颜色 #fff')), 'timeline.project.setBackgroundRgba');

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

        session.professional.bindNleDocument(_buildAg16Fixture());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(const Key('agent-input')), '字幕样式设为黑底白字');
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
        final stored = _styleOf(session.professional.nleDocument, 'cap-a');
        expect(stored, isNotNull);
        expect(Map<String, Object?>.from(stored!['parameters'] as Map), _blackBox);
      },
    );
  });

  group('AG16 T8 static redline guard and order', () {
    test('agent_approval_diff_card.dart stays Web-safe and S1 (AG16) precedes R1 (AG15)', () {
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
      final caption = source.indexOf('// 1. Caption intent');
      final p1 = source.indexOf('// P1 (AG13)');
      final q1 = source.indexOf('// Q1 (AG14)');
      final k1 = source.indexOf('// K1 (AG8). Keyframe', q1);
      expect(h6 >= 0 && s1 > h6 && r1 > s1 && caption > r1, isTrue);
      expect(caption >= 0 && p1 > caption && q1 > p1 && k1 > q1, isTrue);
    });
  });
}

