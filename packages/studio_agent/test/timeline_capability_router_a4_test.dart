import 'dart:io';

import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

const _digestA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _sigA =
    '1111111111111111111111111111111111111111111111111111111111111111';

ProjectDocument _buildA4Fixture({
  BigInt? revision,
  bool includeDissolve = false,
  bool includeWipe = false,
}) {
  final rev = (revision ?? BigInt.from(10)).toString();
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q0 = Q.of(0).toJson();
  final q1 = Q.of(1).toJson();
  final q2 = Q.of(2).toJson();
  final q4 = Q.of(4).toJson();
  final q6 = Q.of(6).toJson();
  final q8 = Q.of(8).toJson();
  final q12 = Q.of(12).toJson();
  final q20 = Q.of(20).toJson();
  final ns = Namespace('studio', 't1', 'w1');

  final effects = <Map<String, Object?>>[];
  final transitions = <Map<String, Object?>>[];
  final requiredFeatures = <String>[];

  if (includeDissolve) {
    transitions.add({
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
    });
  }

  if (includeWipe) {
    requiredFeatures.add(wipeTransitionRequiredFeature);
    effects.add({
      'id': 'fx-wipe-1',
      'version': '1',
      'owner': {'kind': 'sequence', 'id': 'sequence-main'},
      'type': wipeTransitionEffectType,
      'pluginVersion': wipeTransitionPluginVersion,
      'enabled': true,
      'parameters': {
        'trackId': 'track-video-main',
        'leftClipId': 'clip-v1',
        'rightClipId': 'clip-v2',
        'cut': q4,
        'before': Q.of(1, 2).toJson(),
        'after': Q.of(1, 2).toJson(),
        'direction': 'left',
      },
      'keyframes': <Object?>[],
      'extensions': <String, Object?>{},
    });
  }

  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-capcut-a2',
    'namespace': ns.toJson(),
    'revision': rev,
    'title': '剪映 A2 路由测试工程',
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
        'duration': q12,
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
                'name': '镜头一',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q0, 'duration': q4},
                'sourceRange': {'start': q2, 'duration': q4},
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
              {
                'id': 'clip-v2',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '镜头二',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q4, 'duration': q4},
                'sourceRange': {'start': q6, 'duration': q4},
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
              {
                'id': 'clip-v3',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '镜头三',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q8, 'duration': q4},
                'sourceRange': {'start': q12, 'duration': q4},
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
                'timelineRange': {'start': q0, 'duration': q2},
              },
              {
                'id': 'clip-pip-1',
                'version': '1',
                'trackId': 'track-video-pip',
                'name': '画中画贴片',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q2, 'duration': q2},
                'sourceRange': {'start': q2, 'duration': q2},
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
                'timelineRange': {'start': q0, 'duration': q6},
                'sourceRange': {'start': q0, 'duration': q6},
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
        'markerIds': ['mk-1'],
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
        'name': 'source.mp4',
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
            'duration': q20,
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
            'duration': q20,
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
    'effects': effects,
    'transitions': transitions,
    'captions': [
      {
        'id': 'cap-manual-1',
        'version': '1',
        'trackId': 'track-caption-1',
        'timelineRange': {'start': q0, 'duration': q2},
        'text': '用户手改字幕',
        'language': 'zh-CN',
        'styleEffectId': null,
        'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
        'manualFields': ['text', 'timing'],
        'words': <Object?>[],
        'speakerId': null,
      },
    ],
    'markers': [
      {
        'id': 'mk-1',
        'sequenceId': 'sequence-main',
        'label': '原始标记',
        'colorRGBA': [1, 0.8, 0.2, 1],
        'anchor': {'kind': 'absolute', 'clipId': null},
        'time': q1,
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
    'requiredFeatures': requiredFeatures,
    'extensions': <String, Object?>{},
  });
}

Future<AgentHarness> _createHarness(TimelineCapabilityRouter router) async {
  final packs = ModelPackRegistry(trustedSignatures: {'qwen3-1p7b-q4': _sigA});
  packs.registerCatalog(
    ModelPackManifest(
      packId: 'qwen3-1p7b-q4',
      operatorId: 'fake.echo',
      digestSha256: _digestA,
      signatureSha256: _sigA,
      contextTokens: 4096,
      outputTokens: 512,
    ),
  );
  packs.admit(
    packId: 'qwen3-1p7b-q4',
    providedSignature: _sigA,
    providedDigest: _digestA,
  );
  final runtime = FakeLlmRuntime();
  await runtime.load(requestedPackId: 'qwen3-1p7b-q4', registry: packs);
  return AgentHarness(
    runtime: runtime,
    registry: ToolRegistry.officialDefaults(sideEffectCounts: {}),
    packRegistry: packs,
    timelineRouter: router,
  );
}

void main() {
  group('Slice A4 W2: AgentHarness E2E inspect -> dryRun -> approve -> apply -> undo -> redo', () {
    test('full multi-step plan with destructive step requires bound approval, commits as 1 compound command, and round-trips undo/redo', () async {
      final seed = _buildA4Fixture();
      final port = MemoryTimelineEditPort(seed, supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );
      final harness = await _createHarness(router);
      final prePlanHash = documentContentHashWithoutClocks(port.current);
      final prePlanRev = port.revision;

      // 1. Inspect real timeline
      final inspect = await harness.inspectTimeline(planId: 'w2-inspect');
      expect(inspect.ok, isTrue);
      expect(inspect.baseRevision, prePlanRev);
      final inspectData = inspect.steps.single.data!;
      expect(inspectData['projectId'], 'proj-capcut-a2');
      expect(inspectData['revision'], prePlanRev.toString());

      // 2. Plan multi-step: split clip-v1 at 2s -> adjust gain -> rippleDelete clip-v2 (destructive -> requires approval)
      final plan = TimelineEditPlan(
        planId: 'w2-multistep',
        expectedRevision: prePlanRev,
        mode: TimelinePlanMode.dryRun,
        label: 'agent-rough-cut',
        steps: [
          TimelinePlanStep(
            stepId: 's1-split',
            capabilityId: 'timeline.clip.split',
            args: {
              'clipId': 'clip-v1',
              'at': Q.of(2).toJson(),
              'rightClipId': 'clip-v1-right',
            },
          ),
          TimelinePlanStep(
            stepId: 's2-gain',
            capabilityId: 'timeline.audio.setClipGain',
            args: {
              'clipId': 'clip-a1',
              'gainDb': -6.0,
            },
          ),
          TimelinePlanStep(
            stepId: 's3-delete',
            capabilityId: 'timeline.clip.delete',
            args: {'clipId': 'clip-v2'},
          ),
        ],
      );

      // 3. Dry-run preview: returns structured diff, approvalRequired=true, zero mutation
      final preview = await harness.previewTimelinePlan(plan);
      expect(preview.ok, isTrue);
      expect(preview.approvalRequired, isTrue);
      expect(preview.diff, isNotNull);
      expect(preview.diff!.noDocumentChange, isFalse);
      expect(documentContentHashWithoutClocks(port.current), prePlanHash);
      expect(port.revision, prePlanRev);
      expect(port.commandCount, 0);
      expect(port.canUndo, isFalse);

      // 4. Applying without approval is refused with APPROVAL_REQUIRED and zero writes
      final unapproved = await harness.applyTimelinePlan(plan);
      expect(unapproved.ok, isFalse);
      expect(unapproved.error?.code, approvalRequired);
      expect(documentContentHashWithoutClocks(port.current), prePlanHash);
      expect(port.revision, prePlanRev);
      expect(port.commandCount, 0);

      // 5. Issue bound approval token; tampering with plan invalidates token
      final token = harness.approveTimelinePlan('w2-multistep');
      final tampered = TimelineEditPlan(
        planId: 'w2-multistep',
        expectedRevision: prePlanRev,
        mode: TimelinePlanMode.apply,
        label: 'agent-rough-cut',
        steps: [
          plan.steps[0],
          const TimelinePlanStep(
            stepId: 's2-gain',
            capabilityId: 'timeline.audio.setClipGain',
            args: {'clipId': 'clip-a1', 'gainDb': -12.0},
          ),
          plan.steps[2],
        ],
      );
      final tamperedResult = await harness.applyTimelinePlan(
        tampered,
        approvalToken: token,
      );
      expect(tamperedResult.ok, isFalse);
      expect(tamperedResult.error?.code, approvalRequired);
      expect(documentContentHashWithoutClocks(port.current), prePlanHash);

      // 6. Apply approved plan -> 1 compound command, revision +1
      final applied = await harness.applyTimelinePlan(plan);
      expect(applied.ok, isTrue);
      expect(port.commandCount, 1);
      expect(port.revision, prePlanRev + BigInt.one);
      final postPlanHash = documentContentHashWithoutClocks(port.current);
      expect(postPlanHash, isNot(prePlanHash));

      // 7. 1-step undo restores pre-plan content hash
      await harness.undoTimeline();
      expect(documentContentHashWithoutClocks(port.current), prePlanHash);
      expect(port.revision, prePlanRev + BigInt.two);

      // 8. 1-step redo restores post-plan content hash
      await harness.redoTimeline();
      expect(documentContentHashWithoutClocks(port.current), postPlanHash);
      expect(port.revision, prePlanRev + BigInt.from(3));
    });

    test('mid-plan failure performs zero-write atomic rollback', () async {
      final seed = _buildA4Fixture();
      final port = MemoryTimelineEditPort(seed, supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );
      final harness = await _createHarness(router);
      final beforeHash = documentContentHashWithoutClocks(port.current);
      final beforeRev = port.revision;

      final failingPlan = TimelineEditPlan(
        planId: 'w2-fail-mid',
        expectedRevision: beforeRev,
        mode: TimelinePlanMode.apply,
        steps: [
          TimelinePlanStep(
            stepId: 's1-split',
            capabilityId: 'timeline.clip.split',
            args: {
              'clipId': 'clip-v1',
              'at': Q.of(2).toJson(),
              'rightClipId': 'clip-v1-right',
            },
          ),
          const TimelinePlanStep(
            stepId: 's2-bad-ref',
            capabilityId: 'timeline.audio.setClipGain',
            args: {
              'clipId': 'clip-does-not-exist',
              'gainDb': -3.0,
            },
          ),
        ],
      );

      final res = await harness.applyTimelinePlan(failingPlan);
      expect(res.ok, isFalse);
      expect(res.error?.code, refNotFound);
      expect(res.error?.stepId, 's2-bad-ref');
      expect(documentContentHashWithoutClocks(port.current), beforeHash);
      expect(port.revision, beforeRev);
      expect(port.commandCount, 0);
      expect(port.canUndo, isFalse);
    });
  });

  group('Slice A4 W3: Stale revision conflict guard against concurrent user edits', () {
    test('user manual edit between inspect/dryRun and apply causes REVISION_CONFLICT with currentRevision and preserves user edit', () async {
      final seed = _buildA4Fixture();
      final port = MemoryTimelineEditPort(seed, supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );
      final harness = await _createHarness(router);

      // 1. Agent inspects and dry-runs against initial revision
      final inspect = await harness.inspectTimeline(planId: 'w3-inspect');
      expect(inspect.ok, isTrue);
      final observedRev = inspect.baseRevision;

      final agentPlan = TimelineEditPlan(
        planId: 'w3-agent-plan',
        expectedRevision: observedRev,
        mode: TimelinePlanMode.dryRun,
        steps: [
          TimelinePlanStep(
            stepId: 's1-split',
            capabilityId: 'timeline.clip.split',
            args: {
              'clipId': 'clip-v1',
              'at': Q.of(3).toJson(),
              'rightClipId': 'clip-v1-agent',
            },
          ),
        ],
      );
      final dryRun = await harness.previewTimelinePlan(agentPlan);
      expect(dryRun.ok, isTrue);

      // 2. User performs a manual edit on the timeline before Agent applies
      final afterUserEdit = await port.commit(
        SetClipGain('clip-a1', -9.0),
        expectedRevision: observedRev,
      );
      final userEditRev = afterUserEdit.revision;
      final userEditHash = documentContentHashWithoutClocks(afterUserEdit);
      expect(userEditRev, observedRev + BigInt.one);

      // 3. Agent's late apply is rejected with REVISION_CONFLICT + currentRevision
      final lateApply = await harness.applyTimelinePlan(agentPlan);
      expect(lateApply.ok, isFalse);
      expect(lateApply.error?.code, revisionConflict);
      expect(lateApply.error?.currentRevision, userEditRev.toString());
      expect(lateApply.error?.recoverable, isTrue);

      // 4. User's manual edit is completely untouched
      expect(port.revision, userEditRev);
      expect(documentContentHashWithoutClocks(port.current), userEditHash);
      expect(port.commandCount, 1);
    });
  });

  group('Slice A4 EditAgentSession structured capability proposals & backward compat', () {
    test('proposeEditCommands emits timeline.clip.split and proposeTimelinePlan executes cleanly through AgentHarness', () async {
      final packs = await SyntheticModelPacks.installAndReady([packQwen317b]);
      final session = EditAgentSession(
        modelInstall: packs.installer,
        modelLifecycle: packs.lifecycle,
      );
      final seed = _buildA4Fixture();
      final port = MemoryTimelineEditPort(seed, supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );
      final harness = await _createHarness(router);

      final receipt = session.proposeEditCommands(
        document: port.current,
        clipId: 'clip-v1',
        splitAt: Q.of(2),
      );
      expect(receipt.commands.single.commandId, 'cmd.cut.suggest');
      expect(receipt.commands.single.kind, 'Cut');
      expect(receipt.commands.single.capabilityId, 'timeline.clip.split');
      expect(receipt.timelinePlan, isNotNull);

      final plan = session.proposeTimelinePlan(
        document: port.current,
        clipId: 'clip-v1',
        splitAt: Q.of(2),
      );
      final preHash = documentContentHashWithoutClocks(port.current);
      final dry = await harness.previewTimelinePlan(plan);
      expect(dry.ok, isTrue);
      expect(documentContentHashWithoutClocks(port.current), preHash);

      final applied = await harness.applyTimelinePlan(plan);
      expect(applied.ok, isTrue);
      expect(documentContentHashWithoutClocks(port.current), isNot(preHash));
      await harness.undoTimeline();
      expect(documentContentHashWithoutClocks(port.current), preHash);

      // ToolRegistry.officialDefaults remains intact
      final defaults = ToolRegistry.officialDefaults(sideEffectCounts: {});
      expect(defaults.lookup('timeline.inspect'), isNotNull);
      expect(defaults.lookup('edit.propose'), isNotNull);
    });
  });

  group('Slice A4 Web-safe guard', () {
    test('all packages/studio_agent/lib/timeline_*.dart, agent_harness.dart, and edit_agent.dart remain 0 impure imports', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);
      final forbidden = RegExp(
        r"""imports+['"](dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/)""",
      );
      final targets = libDir
          .listSync()
          .whereType<File>()
          .where((f) {
            final name = f.uri.pathSegments.last;
            return name.startsWith('timeline_') ||
                name == 'agent_harness.dart' ||
                name == 'edit_agent.dart';
          })
          .toList();
      expect(targets.length, greaterThanOrEqualTo(8));
      for (final file in targets) {
        final content = file.readAsStringSync();
        expect(
          forbidden.hasMatch(content),
          isFalse,
          reason: 'Impure import found in ${file.path}',
        );
      }
    });
  });
}
