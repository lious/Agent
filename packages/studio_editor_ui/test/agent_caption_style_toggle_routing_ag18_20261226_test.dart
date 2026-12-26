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

const Map<String, Object?> _kept = {
  'presetId': 'black_box',
  'fontSize': 48,
  'textColor': '#FFFFFF',
};

void main() {
  group('AG18 T1 disable keeps parameters and undo/redo', () {
    test('停用字幕样式 sets enabled false, keeps parameters, undoes and redoes', () async {
      final doc = _styled(_buildAg16Fixture(), 'cap-a', _kept, enabled: true);
      final plan = _plan(doc, '停用字幕样式');
      expect(_cap(plan), 'timeline.caption.setStyle');
      expect(_args(plan)['captionId'], 'cap-a');
      expect(_args(plan)['enabled'], isFalse);
      expect(_params(plan), _kept);

      final env = _env(doc);
      final before = _content(env.port.current);
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue);
      final stored = _styleOf(env.port.current, 'cap-a')!;
      expect(stored['enabled'], isFalse);
      expect(Map<String, Object?>.from(stored['parameters'] as Map), _kept);
      expect(_captions(env.port.current).single['styleEffectId'], isNull);

      await env.port.undo(expectedRevision: env.port.revision);
      expect(_content(env.port.current), before);
      expect(_styleOf(env.port.current, 'cap-a')!['enabled'], isTrue);

      await env.port.redo(expectedRevision: env.port.revision);
      expect(_styleOf(env.port.current, 'cap-a')!['enabled'], isFalse);
      expect(
        Map<String, Object?>.from(_styleOf(env.port.current, 'cap-a')!['parameters'] as Map),
        _kept,
      );
    });
  });

  group('AG18 T2 enable restores disabled style', () {
    test('启用字幕样式 sets enabled true and keeps parameters', () async {
      final doc = _styled(_buildAg16Fixture(), 'cap-a', _kept, enabled: false);
      final plan = _plan(doc, '启用字幕样式');
      expect(_cap(plan), 'timeline.caption.setStyle');
      expect(_args(plan)['enabled'], isTrue);
      expect(_params(plan), _kept);

      final env = _env(doc);
      final res = await _executeViaRouter(env.router, plan);
      expect(res.ok, isTrue);
      final stored = _styleOf(env.port.current, 'cap-a')!;
      expect(stored['enabled'], isTrue);
      expect(Map<String, Object?>.from(stored['parameters'] as Map), _kept);
    });
  });

  group('AG18 T3 missing style entry', () {
    test('enable writes the inspector default preset; disable stays unrecognized', () async {
      final env = _env(_buildAg16Fixture());
      expect(_styleOf(env.port.current, 'cap-a'), isNull);
      final enable = _plan(env.port.current, '启用字幕样式');
      expect(_cap(enable), 'timeline.caption.setStyle');
      expect(_args(enable)['enabled'], isTrue);
      expect(_params(enable)['presetId'], 'clean_white');
      final enabled = await _executeViaRouter(env.router, enable);
      expect(enabled.ok, isTrue);
      expect(_styleOf(env.port.current, 'cap-a')!['enabled'], isTrue);
      expect(
        (_styleOf(env.port.current, 'cap-a')!['parameters'] as Map)['presetId'],
        'clean_white',
      );

      final plain = _env(_buildAg16Fixture());
      final before = _content(plain.port.current);
      final disable = _plan(plain.port.current, '停用字幕样式');
      expect(_cap(disable), _unrec);
      await _executeViaRouter(plain.router, disable);
      expect(_content(plain.port.current), before);
      expect(_styleOf(plain.port.current, 'cap-a'), isNull);
    });
  });

  group('AG18 T4 ambiguous and batch fail closed', () {
    test('both directions, batch wording, and unnamed multi-caption fail closed', () {
      final doc = _styled(_buildAg16Fixture(), 'cap-a', _kept);
      expect(_cap(_plan(doc, '启用并停用字幕样式')), _unrec);

      final two = _styled(
        _buildAg16Fixture(captionIds: const ['cap-a', 'cap-b']),
        'cap-a',
        _kept,
      );
      expect(_cap(_plan(two, '停用字幕样式')), _unrec);
      expect(_cap(_plan(two, '停用全部字幕样式')), _unrec);
      expect(_cap(_plan(two, '停用所有字幕样式')), _unrec);
      expect(
        _cap(_plan(two, '停用字幕样式', selected: const ['cap-a'])),
        'timeline.caption.setStyle',
      );
      expect(_args(_plan(two, '停用字幕 cap-a 样式'))['captionId'], 'cap-a');
    });
  });

  group('AG18 T5 locked caption track', () {
    test('locked caption track returns FIELD_LOCKED and does not mutate', () async {
      final styled = _styled(_buildAg16Fixture(), 'cap-a', _kept);
      final lockedJson = styled.toJson();
      for (final track in (lockedJson['sequences'] as List).first['tracks'] as List) {
        if (track is Map && track['kind'] == 'caption') track['locked'] = true;
      }
      final locked = ProjectDocument.fromJson(lockedJson);
      final env = _env(locked);
      final before = _content(env.port.current);
      final plan = _plan(env.port.current, '停用字幕样式');
      expect(_cap(plan), 'timeline.caption.setStyle');
      final dry = await env.router.execute(plan);
      expect(dry.ok, isFalse);
      expect(dry.error?.code, 'FIELD_LOCKED');
      expect(_content(env.port.current), before);
    });
  });

  group('AG18 T6 updated AG15 and AG16 assertions', () {
    test('停用字幕样式 routes setStyle; 设置字幕样式 stays unrecognized; removal stays removeStyle', () {
      final doc = _styled(_buildAg16Fixture(), 'cap-a', _kept);
      expect(_cap(_plan(doc, '停用字幕样式')), 'timeline.caption.setStyle');
      expect(_args(_plan(doc, '停用字幕样式'))['enabled'], isFalse);
      expect(_cap(_plan(doc, '设置字幕样式')), _unrec);
      expect(_cap(_plan(doc, '移除字幕样式')), 'timeline.caption.removeStyle');
    });
  });

  group('AG18 T7 existing branches and inline approval', () {
    testWidgets('does not take mixed field wording; stages 停用字幕样式 into the inline approval card', (tester) async {
      final doc = _styled(_buildAg16Fixture(), 'cap-a', _kept);
      expect(_cap(_plan(doc, '字幕样式设为黑底白字')), 'timeline.caption.setStyle');
      expect(_params(_plan(doc, '字幕样式设为黑底白字'))['presetId'], 'black_box');
      expect(_cap(_plan(doc, '停用字幕样式并把字号设为 48')), _unrec);
      expect(_cap(_plan(doc, '字幕渐显入场')), 'timeline.caption.setMotion');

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

      await tester.tap(find.byKey(const Key('creation-hub-agent')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('agent-input')), '停用字幕样式');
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
      final stored = _styleOf(session.professional.nleDocument, 'cap-a')!;
      expect(stored['enabled'], isFalse);
      expect(Map<String, Object?>.from(stored['parameters'] as Map), _kept);
    });
  });

  group('AG18 T8 static redline guard and order', () {
    test('agent_approval_diff_card.dart stays Web-safe and U1 (AG18) precedes S1 (AG16)', () {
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
      final u1 = source.indexOf('// U1 (AG18)');
      final s1 = source.indexOf('// S1 (AG16)');
      final r1 = source.indexOf('// R1 (AG15)');
      expect(u1 >= 0 && s1 > u1 && r1 > s1, isTrue);
    });
  });
}
