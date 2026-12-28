import 'dart:io';

import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_agent/tool_registry.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

ProjectDocument buildMultiTrackFixture({BigInt? revision, bool includeTransition = true}) {
  final rev = (revision ?? BigInt.from(7)).toString();
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q0 = Q.of(0).toJson();
  final q1 = Q.of(1).toJson();
  final q2 = Q.of(2).toJson();
  final q4 = Q.of(4).toJson();
  final q6 = Q.of(6).toJson();
  final q10 = Q.of(10).toJson();
  final ns = Namespace('studio', 't1', 'w1');
  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-capcut-a1',
    'namespace': ns.toJson(),
    'revision': rev,
    'title': '剪映测试工程',
    'rootSequenceId': 'sequence-main',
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
        'duration': q6,
        'tracks': [
          {
            'id': 'track-video-main',
            'sequenceId': 'sequence-main',
            'name': '主视频轨',
            'kind': 'video',
            'order': 0,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': true,
            'busId': null,
            'items': [
              {
                'id': 'clip-v1',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '开场镜头',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q0, 'duration': q4},
                'sourceRange': {'start': q0, 'duration': q4},
                'timeMap': {'kind': 'linear', 'rate': q1},
                'enabled': true,
                'lockedFields': <Object?>[],
                'linkGroupId': null,
                'selectionGroupId': null,
                'effectIds': ['fx-opacity-1'],
                'shotId': null,
                'candidateId': null,
                'provenanceId': null,
              },
              {
                'id': 'clip-v2',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '转场后镜头',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q4, 'duration': q2},
                'sourceRange': {'start': q4, 'duration': q2},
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
                'id': 'gap-pip-0',
                'trackId': 'track-video-pip',
                'timelineRange': {'start': q0, 'duration': q1},
              },
              {
                'id': 'clip-pip-1',
                'version': '1',
                'trackId': 'track-video-pip',
                'name': '贴纸画中画',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q1, 'duration': q2},
                'sourceRange': {'start': q0, 'duration': q2},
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
            'name': '背景音乐',
            'kind': 'audio',
            'order': 2,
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
                'trackId': 'track-audio-1',
                'name': 'BGM',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-a1',
                },
                'timelineRange': {'start': q0, 'duration': q4},
                'sourceRange': {'start': q0, 'duration': q4},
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
            'id': 'track-caption-1',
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
        'markerIds': ['marker-1'],
        'masterBusId': 'bus-master',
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
        'assetIds': ['asset-v1'],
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
        'name': 'intro.mp4',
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
            'duration': q10,
            'height': 1920,
            'id': 'stream-v1',
            'nominalFrameRate': {'d': 1, 'n': 30},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 1080,
          },
          {
            'channelLayout': 'stereo',
            'channels': 2,
            'codec': 'aac',
            'color': null,
            'duration': q10,
            'height': null,
            'id': 'stream-a1',
            'nominalFrameRate': null,
            'pixelFormat': null,
            'profile': 'LC',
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
    'effects': [
      {
        'id': 'fx-opacity-1',
        'version': '1',
        'owner': {'kind': 'clip', 'id': 'clip-v1'},
        'pluginVersion': '1.0.0',
        'enabled': true,
        'type': 'opacity',
        'parameters': {'value': 0.85},
        'keyframes': [
          {
            'id': 'kf-op-1',
            'param': 'value',
            'localTime': q0,
            'value': 0.0,
            'interpolation': 'linear',
            'easing': null,
          },
          {
            'id': 'kf-op-2',
            'param': 'value',
            'localTime': q2,
            'value': 1.0,
            'interpolation': 'linear',
            'easing': null,
          },
        ],
        'extensions': <String, Object?>{},
      },
    ],
    'transitions': [
      if (includeTransition) {
        'id': 'tr-dissolve-1',
        'version': '1',
        'sequenceId': 'sequence-main',
        'trackId': 'track-video-main',
        'leftClipId': 'clip-v1',
        'rightClipId': 'clip-v2',
        'cut': q4,
        'before': Q.of(1, 2).toJson(),
        'after': Q.of(1, 2).toJson(),
        'kind': 'dissolve',
        'curve': 'linear',
        'missingHandlePolicy': 'reject',
        'enabled': true,
      },
    ],
    'captions': [
      {
        'id': 'cap-1',
        'version': '1',
        'trackId': 'track-caption-1',
        'timelineRange': {'start': q0, 'duration': q2},
        'text': '欢迎来到剪映时间线',
        'language': 'zh-CN',
        'styleEffectId': null,
        'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
        'manualFields': ['text'],
        'words': <Object?>[],
        'speakerId': null,
      },
    ],
    'markers': [
      {
        'id': 'marker-1',
        'sequenceId': 'sequence-main',
        'label': '高潮节拍点',
        'colorRGBA': [1, 0.8, 0, 1],
        'anchor': {'kind': 'absolute', 'clipId': null},
        'time': q2,
        'duration': q0,
        'ripple': false,
      },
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
    'requiredFeatures': <Object?>[],
    'extensions': <String, Object?>{},
  });
}

/// Builds a test catalog extending A1 defaults with real EditOperation-backed
/// capabilities (split, delete, rename) to verify multi-step planning,
/// \$stepId.field resolution, deterministic IDs, dryRun diff, approval, and
/// TRANSACTION_UNAVAILABLE in A1 without waiting for A2.
TimelineCapabilityCatalog buildCatalogWithTestEdits() {
  final catalog = TimelineCapabilityCatalog.defaults();
  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.split',
      domain: TimelineCapabilityDomain.clip,
      title: '分割片段',
      summary: '在指定时间点将时间线片段一分为二（对齐剪映分割快捷键）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['splitClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'at': TimelineParamSchema.time(nonNegative: true),
        },
        required: const ['clipId', 'at'],
      ),
      compiler: (ctx) {
        final clipId = ctx.args['clipId'] as String;
        final at = Q.fromJson(Map<String, dynamic>.from(ctx.args['at'] as Map));
        final rightId = ctx.allocateId();
        return TimelineCompiledStep(
          operation: SplitClip(clipId, at, rightId),
          outputs: {'rightId': rightId},
        );
      },
    ),
  );
  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.delete',
      domain: TimelineCapabilityDomain.clip,
      title: '删除片段',
      summary: '删除时间线片段（可选波纹删除）',
      sideEffect: TimelineSideEffect.destructiveEdit,
      editOperationKinds: const ['deleteClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'ripple': TimelineParamSchema.boolean(),
        },
        required: const ['clipId'],
      ),
      compiler: (ctx) {
        final clipId = ctx.args['clipId'] as String;
        final ripple = ctx.args['ripple'] as bool? ?? false;
        return TimelineCompiledStep(
          operation: DeleteClip(clipId, ripple: ripple),
        );
      },
    ),
  );
  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.project.rename',
      domain: TimelineCapabilityDomain.project,
      title: '重命名工程',
      summary: '修改当前工程标题',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['renameProject'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'title': TimelineParamSchema.string(minLength: 1, maxLength: 120),
        },
        required: const ['title'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RenameProject(ctx.args['title'] as String),
      ),
    ),
  );
  return catalog;
}

void main() {
  group('RegisteredTool.validate string vs id bug fix', () {
    test('free-text string kind allows Chinese, spaces, and punctuation', () {
      final tool = RegisteredTool(
        name: 'caption.preview',
        sideEffect: ToolSideEffect.preview,
        arguments: const [
          ToolArgumentSchema(name: 'clipId', kind: 'id'),
          ToolArgumentSchema(name: 'text', kind: 'string', maxLength: 200),
        ],
        handler: (args) async => args,
      );
      expect(
        () => tool.validate({'clipId': 'clip-v1', 'text': '你好，剪映！ 100% 完成'}),
        returnsNormally,
      );
      expect(
        () => tool.validate({'clipId': 'bad id!', 'text': 'ok'}),
        throwsA(isA<StudioException>()),
      );
      expect(
        () => tool.validate({'clipId': 'clip-v1', 'text': 'bad\u0000nul'}),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'TOOL_SCHEMA_INVALID',
          ),
        ),
      );
    });
  });

  group('A1 Catalog & Discovery (R8, R9)', () {
    test('R9 catalog hash and describe order are independent of registration order', () {
      final d1 = TimelineCapabilityDescriptor(
        capabilityId: 'timeline.query.a',
        domain: TimelineCapabilityDomain.query,
        title: 'A',
        summary: 'Query A',
        sideEffect: TimelineSideEffect.readOnly,
        supportStatus: TimelineSupportStatus.routed,
        paramsSchema: TimelineParamSchema.object(properties: const {}),
      );
      final d2 = TimelineCapabilityDescriptor(
        capabilityId: 'timeline.query.b',
        domain: TimelineCapabilityDomain.query,
        title: 'B',
        summary: 'Query B',
        sideEffect: TimelineSideEffect.readOnly,
        supportStatus: TimelineSupportStatus.routed,
        paramsSchema: TimelineParamSchema.object(properties: const {}),
      );
      final c1 = TimelineCapabilityCatalog()
        ..register(d1)
        ..register(d2);
      final c2 = TimelineCapabilityCatalog()
        ..register(d2)
        ..register(d1);
      expect(c1.hash, c2.hash);
      expect(
        c1.describe().map((e) => e['capabilityId']).toList(),
        ['timeline.query.a', 'timeline.query.b'],
      );
      expect(
        c2.describe().map((e) => e['capabilityId']).toList(),
        ['timeline.query.a', 'timeline.query.b'],
      );
    });

    test('forbidden capability names are refused with TOOL_NOT_ALLOWED', () {
      final catalog = TimelineCapabilityCatalog();
      for (final bad in ['shell', 'shell.exec', 'net.fetch', 'payments.charge', 'project.delete']) {
        expect(
          () => catalog.register(
            TimelineCapabilityDescriptor(
              capabilityId: bad,
              domain: TimelineCapabilityDomain.project,
              title: bad,
              summary: bad,
              sideEffect: TimelineSideEffect.readOnly,
              supportStatus: TimelineSupportStatus.routed,
              paramsSchema: TimelineParamSchema.object(properties: const {}),
            ),
          ),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'TOOL_NOT_ALLOWED'),
          ),
        );
      }
    });

    test('R8 pendingU3 and exempt capabilities return exact codes', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final catalog = TimelineCapabilityCatalog.defaults()
        ..register(
          TimelineCapabilityDescriptor(
            capabilityId: 'timeline.test.pendingStub',
            domain: TimelineCapabilityDomain.effect,
            title: 'Pending stub',
            summary: 'Verifies CAPABILITY_PENDING status handling after U3 promotion.',
            sideEffect: TimelineSideEffect.reversibleEdit,
            supportStatus: TimelineSupportStatus.pendingU3,
            paramsSchema: TimelineParamSchema.object(
              properties: {'clipId': TimelineParamSchema.id()},
              required: const ['clipId'],
            ),
          ),
        );
      final router = TimelineCapabilityRouter(
        catalog: catalog,
        port: port,
      );

      final pendingRes = await router.execute(
        TimelineEditPlan(
          planId: 'plan-pending',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.test.pendingStub',
              args: {'clipId': 'clip-v1'},
            ),
          ],
        ),
      );
      expect(pendingRes.ok, isFalse);
      expect(pendingRes.error!.code, 'CAPABILITY_PENDING');
      expect(pendingRes.error!.recoverable, isFalse);

      final routedVisualMissingArgs = await router.execute(
        TimelineEditPlan(
          planId: 'plan-visual-missing-args',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.track.setVisualMuteSolo',
              args: {'trackId': 'track-video-main'},
            ),
          ],
        ),
      );
      expect(routedVisualMissingArgs.ok, isFalse);
      expect(routedVisualMissingArgs.error!.code, toolSchemaInvalid);

      final writableRouter = TimelineCapabilityRouter(
        catalog: catalog,
        port: MemoryTimelineEditPort(buildMultiTrackFixture(includeTransition: false)),
      );
      final routedVisual = await writableRouter.execute(
        TimelineEditPlan(
          planId: 'plan-routed-visual',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.track.setVisualMuteSolo',
              args: {'trackId': 'track-video-main', 'muted': true},
            ),
          ],
        ),
      );
      expect(routedVisual.ok, isTrue, reason: '${routedVisual.error?.code}: ${routedVisual.error?.message}');

      final exemptImport = await router.execute(
        TimelineEditPlan(
          planId: 'plan-exempt-import',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.asset.appendVideo',
              args: {},
            ),
          ],
        ),
      );
      expect(exemptImport.ok, isFalse);
      expect(exemptImport.error!.code, 'CONTROLLED_IMPORT_REQUIRED');
    });
  });

  group('A1 Read-only queries (R1, R2) + CapCut alignment', () {
    test('R1 timeline.query.inspect returns exact real multi-track document state with CapCut track roles', () async {
      final doc = buildMultiTrackFixture();
      final port = MemoryTimelineEditPort(doc);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      final res = await router.execute(
        TimelineEditPlan(
          planId: 'plan-inspect-1',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.inspect',
              args: {'detail': 'full'},
            ),
          ],
        ),
      );

      expect(res.ok, isTrue);
      final data = res.steps.single.data!;
      expect(data['revision'], '7');
      expect(data['projectId'], 'proj-capcut-a1');
      expect(data['sequenceId'], 'sequence-main');
      expect(data['duration'], Q.of(6).toJson());
      expect(data.containsKey('playhead'), isFalse);
      expect(data.containsKey('selection'), isFalse);

      final tracks = (data['tracks'] as List).cast<Map<String, Object?>>();
      expect(tracks, hasLength(4));
      expect(tracks[0]['trackId'], 'track-video-main');
      expect(tracks[0]['role'], 'mainVideo');
      expect(tracks[1]['trackId'], 'track-video-pip');
      expect(tracks[1]['role'], 'pipVideo');
      expect(tracks[2]['trackId'], 'track-audio-1');
      expect(tracks[2]['role'], 'audio');
      expect(tracks[3]['trackId'], 'track-caption-1');
      expect(tracks[3]['role'], 'caption');

      final mainClips = (tracks[0]['clips'] as List).cast<Map<String, Object?>>();
      expect(mainClips, hasLength(2));
      expect(mainClips[0]['clipId'], 'clip-v1');
      expect(mainClips[0]['start'], Q.of(0).toJson());
      expect(mainClips[0]['end'], Q.of(4).toJson());
      expect(mainClips[0]['assetId'], 'asset-v1');
      expect(mainClips[0]['keyframeCount'], 2);

      final transitions = (data['transitions'] as List).cast<Map<String, Object?>>();
      expect(transitions, hasLength(1));
      expect(transitions[0]['id'], 'tr-dissolve-1');

      final markers = (data['markers'] as List).cast<Map<String, Object?>>();
      expect(markers, hasLength(1));
      expect(markers[0]['label'], '高潮节拍点');

      final captions = data['captions'] as Map<String, Object?>;
      expect(captions['count'], 1);
    });

    test('timeline.query.inspect includes playhead and selection only when viewStateProvider is set', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
        viewStateProvider: () => TimelineViewState(
          playhead: Q.of(2),
          selectedClipIds: const ['clip-v1'],
          selectedTrackIds: const ['track-video-main'],
        ),
      );

      final res = await router.execute(
        TimelineEditPlan(
          planId: 'plan-inspect-view',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.inspect',
              args: {},
            ),
          ],
        ),
      );
      expect(res.ok, isTrue);
      final data = res.steps.single.data!;
      expect(data['playhead'], Q.of(2).toJson());
      expect(
        (data['selection'] as Map<String, Object?>)['clipIds'],
        ['clip-v1'],
      );
    });

    test('R2 timeline.query.inspect pagination bounds clips and pages cleanly with cursor', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      final page1 = await router.execute(
        TimelineEditPlan(
          planId: 'plan-page-1',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.inspect',
              args: {'limit': 2},
            ),
          ],
        ),
      );
      expect(page1.ok, isTrue);
      final d1 = page1.steps.single.data!;
      final c1 = [
        for (final t in (d1['tracks'] as List).cast<Map<String, Object?>>())
          ...(t['clips'] as List).cast<Map<String, Object?>>(),
      ];
      expect(c1, hasLength(2));
      expect(d1['nextCursor'], isNotNull);

      final page2 = await router.execute(
        TimelineEditPlan(
          planId: 'plan-page-2',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: [
            TimelinePlanStep(
              stepId: 'q2',
              capabilityId: 'timeline.query.inspect',
              args: {'limit': 2, 'cursor': d1['nextCursor']},
            ),
          ],
        ),
      );
      expect(page2.ok, isTrue);
      final d2 = page2.steps.single.data!;
      final c2 = [
        for (final t in (d2['tracks'] as List).cast<Map<String, Object?>>())
          ...(t['clips'] as List).cast<Map<String, Object?>>(),
      ];
      expect(c2, hasLength(2));
      expect(d2['nextCursor'], isNull);

      final allClipIds = [
        ...c1.map((e) => e['clipId']),
        ...c2.map((e) => e['clipId']),
      ];
      expect(allClipIds, ['clip-v1', 'clip-v2', 'clip-pip-1', 'clip-a1']);
    });

    test('timeline.query.clip returns full clip details and REF_NOT_FOUND with hints on missing clip', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      final ok = await router.execute(
        TimelineEditPlan(
          planId: 'plan-clip-ok',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.clip',
              args: {'clipId': 'clip-v1'},
            ),
          ],
        ),
      );
      expect(ok.ok, isTrue);
      final clip = ok.steps.single.data!;
      expect(clip['clipId'], 'clip-v1');
      expect(clip['trackId'], 'track-video-main');
      expect(clip['trackRole'], 'mainVideo');
      expect((clip['effects'] as List), hasLength(1));
      expect((clip['transitions'] as List), hasLength(1));

      final missing = await router.execute(
        TimelineEditPlan(
          planId: 'plan-clip-miss',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.clip',
              args: {'clipId': 'clip-does-not-exist'},
            ),
          ],
        ),
      );
      expect(missing.ok, isFalse);
      expect(missing.error!.code, 'REF_NOT_FOUND');
      expect(missing.error!.hint, contains('clip-v1'));
    });

    test('timeline.query.capabilities discovers routed and unsupported entries', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      final routedOnly = await router.execute(
        TimelineEditPlan(
          planId: 'plan-caps-1',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.capabilities',
              args: {'domain': 'query'},
            ),
          ],
        ),
      );
      expect(routedOnly.ok, isTrue);
      final caps = (routedOnly.steps.single.data!['capabilities'] as List)
          .cast<Map<String, Object?>>();
      expect(
        caps.map((e) => e['capabilityId']).toList(),
        ['timeline.query.capabilities', 'timeline.query.clip', 'timeline.query.inspect'],
      );

      final withUnsupported = await router.execute(
        TimelineEditPlan(
          planId: 'plan-caps-2',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.capabilities',
              args: {'includeUnsupported': true},
            ),
          ],
        ),
      );
      expect(withUnsupported.ok, isTrue);
      final allIds = (withUnsupported.steps.single.data!['capabilities'] as List)
          .cast<Map<String, Object?>>()
          .map((e) => e['capabilityId'])
          .toList();
      expect(allIds, contains('timeline.mask.set'));
      expect(allIds, contains('timeline.track.setVisualMuteSolo'));
    });
  });

  group('A1 Validation, Concurrency, Multi-step \$stepId.field, DryRun & Transaction Guard (R3-R7)', () {
    test('R3 unknown capability, unknown field, wrong type, missing required, invalid plan structure', () async {
      expect(
        () => TimelineEditPlan.fromJson({
          'planId': 'p1',
          'expectedRevision': '7',
          'mode': 'dryRun',
          'steps': [],
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PLAN_INVALID')),
      );
      expect(
        () => TimelineEditPlan.fromJson({
          'planId': 'p1',
          'expectedRevision': '7',
          'mode': 'dryRun',
          'extraTopField': 1,
          'steps': [
            {'stepId': 's1', 'capabilityId': 'timeline.query.inspect', 'args': {}},
          ],
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PLAN_INVALID')),
      );
      expect(
        () => TimelineEditPlan.fromJson({
          'planId': 'p1',
          'expectedRevision': '7',
          'mode': 'dryRun',
          'steps': [
            {'stepId': 'dup', 'capabilityId': 'timeline.query.inspect', 'args': {}},
            {'stepId': 'dup', 'capabilityId': 'timeline.query.inspect', 'args': {}},
          ],
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'PLAN_INVALID')),
      );

      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final router = TimelineCapabilityRouter(
        catalog: buildCatalogWithTestEdits(),
        port: port,
      );

      final unknownCap = await router.execute(
        TimelineEditPlan(
          planId: 'p-unk',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.query.unknown',
              args: {},
            ),
          ],
        ),
      );
      expect(unknownCap.ok, isFalse);
      expect(unknownCap.error!.code, 'CAPABILITY_UNKNOWN');
      expect(unknownCap.error!.hint, contains('timeline.query.inspect'));

      final unknownArg = await router.execute(
        TimelineEditPlan(
          planId: 'p-unk-arg',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.query.clip',
              args: {'clipId': 'clip-v1', 'bogus': true},
            ),
          ],
        ),
      );
      expect(unknownArg.ok, isFalse);
      expect(unknownArg.error!.code, 'TOOL_SCHEMA_INVALID');
      expect(unknownArg.error!.path, contains('bogus'));

      final missingReq = await router.execute(
        TimelineEditPlan(
          planId: 'p-miss-req',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.query.clip',
              args: {},
            ),
          ],
        ),
      );
      expect(missingReq.ok, isFalse);
      expect(missingReq.error!.code, 'TOOL_SCHEMA_INVALID');
      expect(missingReq.error!.path, contains('clipId'));
    });

    test('R5 negative or malformed Q time is rejected with TIME_OUT_OF_RANGE / TIME_*', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final router = TimelineCapabilityRouter(
        catalog: buildCatalogWithTestEdits(),
        port: port,
      );

      final negTime = await router.execute(
        TimelineEditPlan(
          planId: 'p-neg-time',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.clip.split',
              args: {
                'clipId': 'clip-v1',
                'at': {'n': '-1', 'd': 1},
              },
            ),
          ],
        ),
      );
      expect(negTime.ok, isFalse);
      expect(negTime.error!.code, 'TIME_OUT_OF_RANGE');

      final badQ = await router.execute(
        TimelineEditPlan(
          planId: 'p-bad-q',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.clip.split',
              args: {
                'clipId': 'clip-v1',
                'at': {'n': '2', 'd': 2},
              },
            ),
          ],
        ),
      );
      expect(badQ.ok, isFalse);
      expect(badQ.error!.code, 'TIME_NON_CANONICAL');
    });

    test('R6 BigInt expectedRevision mismatch returns REVISION_CONFLICT with currentRevision', () async {
      final bigRev = BigInt.parse('9007199254740999');
      final port = MemoryTimelineEditPort(buildMultiTrackFixture(revision: bigRev));
      final router = TimelineCapabilityRouter(
        catalog: buildCatalogWithTestEdits(),
        port: port,
      );

      final res = await router.execute(
        TimelineEditPlan(
          planId: 'p-rev-stale',
          expectedRevision: bigRev - BigInt.one,
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.query.inspect',
              args: {},
            ),
          ],
        ),
      );
      expect(res.ok, isFalse);
      expect(res.error!.code, 'REVISION_CONFLICT');
      expect(res.error!.currentRevision, bigRev.toString());
    });

    test('R7 multi-step dryRun resolves \$stepId.field, uses deterministic IDs, computes diff (summary, affectedTrackIds, affectedRange), and leaves port untouched', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture(includeTransition: false));
      final hashBefore = port.current.hash;
      final revBefore = port.revision;
      final router = TimelineCapabilityRouter(
        catalog: buildCatalogWithTestEdits(),
        port: port,
      );

      final plan = TimelineEditPlan(
        planId: 'plan-cut-01',
        expectedRevision: BigInt.from(7),
        mode: TimelinePlanMode.dryRun,
        label: '分割开场镜头并删除右半段',
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.split',
            args: {'clipId': 'clip-pip-1', 'at': Q.of(2).toJson()},
          ),
          const TimelinePlanStep(
            stepId: 's2',
            capabilityId: 'timeline.clip.delete',
            args: {'clipId': r'$s1.rightId', 'ripple': true},
          ),
        ],
      );

      final res = await router.execute(plan);
      expect(res.ok, isTrue);
      expect(res.baseRevision, BigInt.from(7));
      expect(res.predictedRevision, BigInt.from(8));
      expect(res.approvalRequired, isTrue);
      expect(res.steps[0].outputs['rightId'], 'agent-plan-cut-01-s1-1');

      final diff = res.diff!;
      expect(diff.summary, isNotEmpty);
      expect(diff.affectedTrackIds, contains('track-video-pip'));
      expect(diff.affectedRange, isNotNull);
      expect(diff.affectedRange!.start, Q.of(1));
      expect(diff.affectedRange!.end, Q.of(3));
      expect(diff.durationBefore, Q.of(6));
      expect(diff.durationAfter, Q.of(6));
      expect(diff.durationDelta, Q.of(0));

      // Port must be 100% untouched after dryRun!
      expect(port.current.hash, hashBefore);
      expect(port.revision, revBefore);
      expect(port.canUndo, isFalse);
      expect(port.canRedo, isFalse);
      expect(port.commandCount, 0);
    });

    test('multi-step apply returns TRANSACTION_UNAVAILABLE when U1 compound transactions are not supported', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture(includeTransition: false));
      final hashBefore = port.current.hash;
      final catalog = buildCatalogWithTestEdits();
      final router = TimelineCapabilityRouter(catalog: catalog, port: port);

      final plan = TimelineEditPlan(
        planId: 'plan-multi-apply',
        expectedRevision: BigInt.from(7),
        mode: TimelinePlanMode.apply,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.split',
            args: {'clipId': 'clip-pip-1', 'at': Q.of(2).toJson()},
          ),
          const TimelinePlanStep(
            stepId: 's2',
            capabilityId: 'timeline.project.rename',
            args: {'title': '新标题'},
          ),
        ],
      );

      final res = await router.execute(plan);
      expect(res.ok, isFalse);
      expect(res.error!.code, 'TRANSACTION_UNAVAILABLE');
      expect(res.error!.recoverable, isFalse);
      // Never degrades to sequential per-step commits!
      expect(port.current.hash, hashBefore);
      expect(port.revision, BigInt.from(7));
      expect(port.commandCount, 0);
    });

    test('single-step apply commits cleanly, bumps revision, and enforces approvalToken for destructiveEdit', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final catalog = buildCatalogWithTestEdits();
      final router = TimelineCapabilityRouter(catalog: catalog, port: port);

      // Single-step reversible edit succeeds without approvalToken.
      final renameRes = await router.execute(
        TimelineEditPlan(
          planId: 'plan-rename',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.apply,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.project.rename',
              args: {'title': '剪映成片 v2'},
            ),
          ],
        ),
      );
      expect(renameRes.ok, isTrue);
      expect(port.current.title, '剪映成片 v2');
      expect(port.revision, BigInt.from(8));
      expect(port.canUndo, isTrue);

      // Destructive edit without approvalToken -> APPROVAL_REQUIRED + diff.
      final delPlan = TimelineEditPlan(
        planId: 'plan-del',
        expectedRevision: BigInt.from(8),
        mode: TimelinePlanMode.apply,
        steps: const [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.delete',
            args: {'clipId': 'clip-pip-1'},
          ),
        ],
      );
      final denied = await router.execute(delPlan);
      expect(denied.ok, isFalse);
      expect(denied.error!.code, 'APPROVAL_REQUIRED');
      expect(denied.diff, isNotNull);
      expect(port.revision, BigInt.from(8));

      // With valid bound approvalToken -> succeeds!
      final token = router.approvalTokenFor(delPlan);
      final approved = await router.execute(delPlan.withApprovalToken(token));
      expect(approved.ok, isTrue);
      expect(port.revision, BigInt.from(9));

      // Changing plan invalidates old token.
      final tampered = TimelineEditPlan(
        planId: 'plan-del',
        expectedRevision: BigInt.from(9),
        mode: TimelinePlanMode.apply,
        approvalToken: token,
        steps: const [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.delete',
            args: {'clipId': 'clip-a1'},
          ),
        ],
      );
      final tamperedRes = await router.execute(tampered);
      expect(tamperedRes.ok, isFalse);
      expect(tamperedRes.error!.code, 'APPROVAL_REQUIRED');
    });

    test('unresolved \$stepId.field reference fails with REF_NOT_FOUND', () async {
      final port = MemoryTimelineEditPort(buildMultiTrackFixture());
      final router = TimelineCapabilityRouter(
        catalog: buildCatalogWithTestEdits(),
        port: port,
      );

      final res = await router.execute(
        TimelineEditPlan(
          planId: 'plan-bad-ref',
          expectedRevision: BigInt.from(7),
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.clip.delete',
              args: {'clipId': r'$s0.rightId'},
            ),
          ],
        ),
      );
      expect(res.ok, isFalse);
      expect(res.error!.code, 'REF_NOT_FOUND');
    });
  });

  group('Pure-Dart Web-safe static scan', () {
    test('timeline_capability_router.dart import closure has zero dart:io, dart:ffi, or Flutter imports', () {
      final libDir = Directory('lib');
      final visited = <String>{};
      final queue = <String>['timeline_capability_router.dart'];
      final importRe = RegExp(r'''(?:import|export|part)s+['"]([^'"]+)['"]''');

      while (queue.isNotEmpty) {
        final rel = queue.removeLast();
        if (!visited.add(rel)) continue;
        final file = File('${libDir.path}/$rel');
        expect(file.existsSync(), isTrue, reason: 'Missing file: $rel');
        final content = file.readAsStringSync();
        for (final match in importRe.allMatches(content)) {
          final target = match.group(1)!;
          expect(target, isNot(startsWith('dart:io')), reason: '$rel imports $target');
          expect(target, isNot(startsWith('dart:ffi')), reason: '$rel imports $target');
          expect(target, isNot(startsWith('package:flutter')), reason: '$rel imports $target');
          if (!target.startsWith('dart:') && !target.startsWith('package:')) {
            final dir = rel.contains('/') ? rel.substring(0, rel.lastIndexOf('/') + 1) : '';
            queue.add('$dir$target');
          }
        }
      }
      expect(visited, isNotEmpty);
    });
  });
}
