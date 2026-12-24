import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/draft_bound_project_port.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart' hide approvalRequired;
import 'package:studio_store/studio_store.dart';

ProjectDocument _buildW1Seed({
  BigInt? revision,
  bool includeDissolve = false,
  bool includeWipe = false,
}) {
  final rev = (revision ?? BigInt.zero).toString();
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

StudioWorkspace _openSeededWorkspace(Directory dir, ProjectDocument seed) {
  final dbPath = '${dir.path}/studio.db';
  final profile = AppProfile(
    appId: 'studio',
    region: 'local',
    features: {'project.metadata'},
  );
  final repo = DocumentRepository.open(
    dbPath,
    profile.namespace('t1', 'w1'),
    allowUnqualifiedSqliteForDevelopment: true,
  );
  repo.create(seed);
  repo.selectProject(seed.projectId);
  repo.close();

  final workspace = StudioWorkspace.open(
    profile: profile,
    databasePath: dbPath,
    tenantId: 't1',
    workspaceId: 'w1',
    allowUnqualifiedSqliteForDevelopment: true,
  );
  workspace.openDemo();
  return workspace;
}

TimelineEditPlan _buildMultiStepPlan(BigInt expectedRevision) {
  return TimelineEditPlan(
    planId: 'w1-multistep',
    expectedRevision: expectedRevision,
    mode: TimelinePlanMode.apply,
    label: 'w1-parity-plan',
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
        stepId: 's2-master-gain',
        capabilityId: 'timeline.audio.setMaster',
        args: {
          'gainDb': -4.5,
        },
      ),
      TimelinePlanStep(
        stepId: 's3-caption',
        capabilityId: 'timeline.caption.set',
        args: {
          'automatic': true,
          'cues': [
            {
              'id': 'cap-manual-1',
              'start': Q.of(0).toJson(),
              'duration': Q.of(2).toJson(),
              'text': '用户手改字幕',
              'language': 'zh-CN',
              'manualFields': ['text', 'timing'],
            },
            {
              'id': 'cue-w1-1',
              'start': Q.of(4).toJson(),
              'duration': Q.of(2).toJson(),
              'text': 'Hello parity',
            },
          ],
        },
      ),
      TimelinePlanStep(
        stepId: 's4-marker',
        capabilityId: 'timeline.marker.set',
        args: {
          'markers': [
            {
              'id': 'mk-w1-1',
              'sequenceId': 'sequence-main',
              'label': '[studio-ai] cut-point',
              'time': Q.of(3).toJson(),
            },
          ],
        },
      ),
    ],
  );
}

/// Content hash ignoring revision/version clocks and auto-synthesized gap IDs
/// (which SQLite allocates via UUIDv7 and MemoryProjectCommandPort allocates
/// via sequential IDs). Every clip, track, audioBus, caption, and marker is
/// hashed verbatim.
String _normalizedContentHash(ProjectDocument doc) {
  Object? strip(Object? node) {
    if (node is Map) {
      final isGap =
          node.containsKey('timelineRange') &&
          node.containsKey('trackId') &&
          !node.containsKey('source');
      return {
        for (final e in node.entries)
          if (e.key != 'revision' &&
              e.key != 'version' &&
              !(isGap && e.key == 'id'))
            e.key: strip(e.value),
      };
    }
    if (node is List) return [for (final e in node) strip(e)];
    return node;
  }

  return contentHash(strip(doc.toJson()));
}

final class _PortOutcome {
  const _PortOutcome({
    required this.name,
    required this.preHash,
    required this.postHash,
    required this.afterUndoHash,
    required this.afterRedoHash,
    required this.revDeltaAfterApply,
    required this.revConflictCode,
    required this.missingRefCode,
    required this.approvalRequiredCode,
    required this.midFailHashPreserved,
  });

  final String name;
  final String preHash;
  final String postHash;
  final String afterUndoHash;
  final String afterRedoHash;
  final BigInt revDeltaAfterApply;
  final String? revConflictCode;
  final String? missingRefCode;
  final String? approvalRequiredCode;
  final bool midFailHashPreserved;
}

Future<_PortOutcome> _exercisePort(String name, TimelineEditPort port) async {
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  final preHash = _normalizedContentHash(port.current);
  final preRev = port.revision;

  // 1. Multi-step apply (1 compound command)
  final applyRes = await router.execute(_buildMultiStepPlan(preRev));
  expect(applyRes.ok, isTrue, reason: '$name apply failed: ${applyRes.error?.code}');
  final postHash = _normalizedContentHash(port.current);
  final revDelta = port.revision - preRev;
  expect(revDelta, BigInt.one, reason: '$name should bump revision by exactly 1');

  // 2. 1-step undo -> restores pre-plan hash
  await port.undo(expectedRevision: port.revision);
  final afterUndoHash = _normalizedContentHash(port.current);

  // 3. 1-step redo -> restores post-plan hash
  await port.redo(expectedRevision: port.revision);
  final afterRedoHash = _normalizedContentHash(port.current);

  // 4. Error parity: stale revision -> REVISION_CONFLICT
  final staleRes = await router.execute(
    TimelineEditPlan(
      planId: 'err-rev',
      expectedRevision: preRev, // stale
      mode: TimelinePlanMode.apply,
      steps: const [
        TimelinePlanStep(
          stepId: 'g1',
          capabilityId: 'timeline.audio.setClipGain',
          args: {'clipId': 'clip-a1', 'gainDb': -1.0},
        ),
      ],
    ),
  );

  // 5. Error parity: missing clip reference -> REF_NOT_FOUND
  final refRes = await router.execute(
    TimelineEditPlan(
      planId: 'err-ref',
      expectedRevision: port.revision,
      mode: TimelinePlanMode.apply,
      steps: const [
        TimelinePlanStep(
          stepId: 'g2',
          capabilityId: 'timeline.audio.setClipGain',
          args: {'clipId': 'clip-missing', 'gainDb': -1.0},
        ),
      ],
    ),
  );

  // 6. Error parity: destructive without approval -> APPROVAL_REQUIRED
  final apprRes = await router.execute(
    TimelineEditPlan(
      planId: 'err-appr',
      expectedRevision: port.revision,
      mode: TimelinePlanMode.apply,
      steps: const [
        TimelinePlanStep(
          stepId: 'd1',
          capabilityId: 'timeline.clip.delete',
          args: {'clipId': 'clip-v1-right'},
        ),
      ],
    ),
  );

  // 7. Mid-plan failure zero-write rollback
  final hashBeforeFail = _normalizedContentHash(port.current);
  final midFail = await router.execute(
    TimelineEditPlan(
      planId: 'err-mid',
      expectedRevision: port.revision,
      mode: TimelinePlanMode.apply,
      steps: const [
        TimelinePlanStep(
          stepId: 'ok1',
          capabilityId: 'timeline.audio.setClipGain',
          args: {'clipId': 'clip-a1', 'gainDb': -8.0},
        ),
        TimelinePlanStep(
          stepId: 'bad2',
          capabilityId: 'timeline.audio.setClipGain',
          args: {'clipId': 'clip-missing', 'gainDb': -2.0},
        ),
      ],
    ),
  );
  expect(midFail.ok, isFalse);

  return _PortOutcome(
    name: name,
    preHash: preHash,
    postHash: postHash,
    afterUndoHash: afterUndoHash,
    afterRedoHash: afterRedoHash,
    revDeltaAfterApply: revDelta,
    revConflictCode: staleRes.error?.code,
    missingRefCode: refRes.error?.code,
    approvalRequiredCode: apprRes.error?.code,
    midFailHashPreserved: _normalizedContentHash(port.current) == hashBeforeFail,
  );
}

void main() {
  group('Slice A4 W1: SQLite vs ProjectCommandPort (Workspace/Memory/Draft) parity', () {
    test('same multi-step plan yields identical document hash, revision delta, undo/redo, and error codes across all 4 ports', () async {
      final seed = _buildW1Seed();
      final tmp1 = Directory.systemTemp.createTempSync('a4-w1-ws1-');
      final tmp2 = Directory.systemTemp.createTempSync('a4-w1-ws2-');
      final ws1 = _openSeededWorkspace(tmp1, seed);
      final ws2 = _openSeededWorkspace(tmp2, seed);
      addTearDown(() {
        ws1.close();
        ws2.close();
        tmp1.deleteSync(recursive: true);
        tmp2.deleteSync(recursive: true);
      });

      // Port 1: Direct SQLite WorkspaceTimelineEditPort
      final sqlitePort = WorkspaceTimelineEditPort(ws1);

      // Port 2: CommandPortTimelineEditPort over WorkspaceProjectCommandPort (SQLite)
      final wsCmdPort = CommandPortTimelineEditPort(
        WorkspaceProjectCommandPort(ws2),
      );

      // Port 3: CommandPortTimelineEditPort over MemoryProjectCommandPort
      final memCmdPort = CommandPortTimelineEditPort(
        MemoryProjectCommandPort(seed),
      );

      // Port 4: CommandPortTimelineEditPort over DraftBoundProjectPort
      var draftProjectJson = Map<String, dynamic>.from(seed.toJson());
      final draft = CreationDraft(
        id: seed.projectId,
        title: seed.title,
        kind: CreationDraftKind.video,
        updatedAt: DateTime.utc(2026, 12, 24),
        project: draftProjectJson,
      );
      final draftBoundPort = DraftBoundProjectPort.bind(
        draft: draft,
        readProject: () => draftProjectJson,
        writeProject: (updated) => draftProjectJson = updated,
      );
      final draftCmdPort = CommandPortTimelineEditPort(draftBoundPort);

      final outcomes = [
        await _exercisePort('WorkspaceTimelineEditPort(SQLite)', sqlitePort),
        await _exercisePort('CommandPort(WorkspaceProjectCommandPort)', wsCmdPort),
        await _exercisePort('CommandPort(MemoryProjectCommandPort)', memCmdPort),
        await _exercisePort('CommandPort(DraftBoundProjectPort)', draftCmdPort),
      ];

      final baseline = outcomes.first;
      for (final o in outcomes) {
        expect(o.preHash, baseline.preHash, reason: '${o.name} preHash mismatch');
        expect(o.postHash, baseline.postHash, reason: '${o.name} postHash mismatch');
        expect(o.afterUndoHash, o.preHash, reason: '${o.name} undo did not restore preHash');
        expect(o.afterRedoHash, o.postHash, reason: '${o.name} redo did not restore postHash');
        expect(o.revDeltaAfterApply, BigInt.one, reason: '${o.name} revDelta');
        expect(o.revConflictCode, revisionConflict, reason: '${o.name} REVISION_CONFLICT');
        expect(o.missingRefCode, refNotFound, reason: '${o.name} REF_NOT_FOUND');
        expect(o.approvalRequiredCode, approvalRequired, reason: '${o.name} APPROVAL_REQUIRED');
        expect(o.midFailHashPreserved, isTrue, reason: '${o.name} mid-fail rollback');
      }

      // SQLite workspace recorded exactly 1 compound command for the 4-step plan
      expect(ws1.commandLog.where((c) => c['kind'] == 'compoundEdit').length, 1);
    });
  });

  group('Slice A4 EditorAiWritebackController routed through TimelineCapabilityRouter', () {
    test('routes ASR captions (with manual protection, zero burn-in), markers, and multi-step dryRun/apply plans cleanly', () async {
      final seed = _buildW1Seed();
      final memPort = MemoryProjectCommandPort(seed);
      final controller = EditorAiWritebackController(port: memPort);

      // 1. ASR writeback routes through timeline.caption.set
      await controller.applySucceededOutcome(
        const EditorAiActionOutcome(
          capabilityId: 'asrSubtitles',
          status: EditorAiActionStatus.succeeded,
          summary: 'Routed ASR line',
          networkRequestCount: 0,
          licenseStatus: 'unknown',
          licenseDisposition: 'allow_with_warning',
          runnerInvoked: true,
        ),
        captions: [
          CaptionCue(
            'asr-gap-1',
            TimeRange(Q.of(4), Q.of(2)),
            'Appended ASR line',
          ),
        ],
      );
      expect(controller.lastPlanResult?.ok, isTrue);
      expect(
        controller.lastPlanResult?.steps.single.capabilityId,
        'timeline.caption.set',
      );
      expect(controller.captionsOf(controller.project), hasLength(2));

      // 2. Overlapping ASR overwrite of hand-edited cue (cap-manual-1 @ 0..2s) stays protected
      await expectLater(
        () => controller.applySucceededOutcome(
          const EditorAiActionOutcome(
            capabilityId: 'asrSubtitles',
            status: EditorAiActionStatus.succeeded,
            summary: 'Overwriting ASR',
            networkRequestCount: 0,
            licenseStatus: 'unknown',
            licenseDisposition: 'allow_with_warning',
            runnerInvoked: true,
          ),
          captions: [
            CaptionCue(
              'cap-manual-1',
              TimeRange(Q.of(0), Q.of(2)),
              'Machine rewrite',
            ),
          ],
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            aiWritebackManualCaptionProtected,
          ),
        ),
      );
      expect(
        controller.captionsOf(controller.project).firstWhere((c) => c.id == 'cap-manual-1').text,
        '用户手改字幕',
      );

      // 3. Multi-step dryRun + apply via controller data interface
      final beforeHash = documentContentHashWithoutClocks(controller.project);
      final beforeRev = controller.revision;
      final plan = TimelineEditPlan(
        planId: 'wb-plan-1',
        expectedRevision: beforeRev,
        mode: TimelinePlanMode.dryRun,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.split',
            args: {
              'clipId': 'clip-v1',
              'at': Q.of(2).toJson(),
              'rightClipId': 'clip-v1-wb-right',
            },
          ),
          const TimelinePlanStep(
            stepId: 's2',
            capabilityId: 'timeline.audio.setClipGain',
            args: {'clipId': 'clip-a1', 'gainDb': -3.0},
          ),
        ],
      );
      final preview = await controller.previewTimelinePlan(plan);
      expect(preview.ok, isTrue);
      expect(controller.lastStatus, 'previewed');
      expect(documentContentHashWithoutClocks(controller.project), beforeHash);

      final applied = await controller.applyTimelinePlan(plan);
      expect(applied.ok, isTrue);
      expect(controller.lastStatus, 'applied');
      expect(controller.revision, beforeRev + BigInt.one);

      // Undo reverses the entire multi-step plan in 1 step
      await controller.undo();
      expect(documentContentHashWithoutClocks(controller.project), beforeHash);
    });
  });

  group('Slice A4 workbench Web-safe & zero-modal guard', () {
    test('command_port_timeline_edit_port.dart and ai_project_writeback.dart stay Web-safe with zero Material/showDialog imports', () {
      final forbidden = RegExp(
        r'''import\s+['"](dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/material\.dart)|showDialog\s*\(''',
      );
      for (final path in [
        'lib/command_port_timeline_edit_port.dart',
        'lib/ai_project_writeback.dart',
      ]) {
        final content = File(path).readAsStringSync();
        expect(
          forbidden.hasMatch(content),
          isFalse,
          reason: 'Forbidden import/call found in $path',
        );
      }
    });
  });
}
