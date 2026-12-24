import 'dart:io';

import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Builds a rich multi-track CapCut-aligned fixture with generous media handles
/// so every A2 capability can be exercised on real ProjectDocument.
ProjectDocument buildA2Fixture({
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

Future<void> verifyDryRunApplyAndUndoRedo({
  required ProjectDocument seed,
  required String planId,
  required String capabilityId,
  required Map<String, Object?> args,
  bool requiresApproval = false,
  void Function(ProjectDocument after)? assertAfter,
}) async {
  final port = MemoryTimelineEditPort(seed, supportsCompound: true);
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  final hashBefore = documentContentHashWithoutClocks(port.current);
  final revBefore = port.revision;

  final dryPlan = TimelineEditPlan(
    planId: planId,
    expectedRevision: revBefore,
    mode: TimelinePlanMode.dryRun,
    steps: [
      TimelinePlanStep(stepId: 's1', capabilityId: capabilityId, args: args),
    ],
  );
  final dryRes = await router.execute(dryPlan);
  expect(dryRes.ok, isTrue, reason: 'dryRun failed for $capabilityId: ${dryRes.error?.toJson()}');
  expect(dryRes.noDocumentChange, isFalse, reason: '$capabilityId dryRun unexpectedly reported noDocumentChange');
  expect(dryRes.approvalRequired, requiresApproval);
  expect(port.revision, revBefore);
  expect(port.commandCount, 0);

  var applyPlan = TimelineEditPlan(
    planId: planId,
    expectedRevision: revBefore,
    mode: TimelinePlanMode.apply,
    steps: [
      TimelinePlanStep(stepId: 's1', capabilityId: capabilityId, args: args),
    ],
  );
  if (requiresApproval) {
    final blocked = await router.execute(applyPlan);
    expect(blocked.ok, isFalse);
    expect(blocked.error!.code, approvalRequired);
    expect(port.commandCount, 0);
    applyPlan = TimelineEditPlan(
      planId: applyPlan.planId,
      expectedRevision: revBefore,
      mode: TimelinePlanMode.apply,
      steps: applyPlan.steps,
      approvalToken: router.approvalTokenFor(applyPlan),
    );
  }

  final applyRes = await router.execute(applyPlan);
  expect(applyRes.ok, isTrue, reason: 'apply failed for $capabilityId: ${applyRes.error?.toJson()}');
  expect(applyRes.predictedRevision, revBefore + BigInt.one);
  expect(port.commandCount, 1);
  expect(applyRes.diff!.toJson(), dryRes.diff!.toJson());

  final afterHash = documentContentHashWithoutClocks(port.current);
  expect(afterHash, isNot(hashBefore));
  assertAfter?.call(port.current);

  // 1-step Undo -> restores exact content before apply.
  final undone = await port.undo(expectedRevision: port.revision);
  expect(documentContentHashWithoutClocks(undone), hashBefore);

  // 1-step Redo -> restores exact content after apply.
  final redone = await port.redo(expectedRevision: port.revision);
  expect(documentContentHashWithoutClocks(redone), afterHash);
}

void main() {
  group('A2 Catalog Discovery & Redlines', () {
    test('defaults catalog registers all 24 A2 edit capabilities as routed while preserving pendingU3 and exempt', () {
      final catalog = TimelineCapabilityCatalog.defaults();
      final routedIds = catalog
          .describe(includeUnsupported: false)
          .map((e) => e['capabilityId'] as String)
          .toSet();

      const expectedA2 = [
        'timeline.clip.split',
        'timeline.clip.trim',
        'timeline.clip.rippleTrim',
        'timeline.clip.move',
        'timeline.clip.moveMany',
        'timeline.clip.delete',
        'timeline.clip.rippleDelete',
        'timeline.clip.slip',
        'timeline.clip.roll',
        'timeline.clip.slide',
        'timeline.track.add',
        'timeline.track.remove',
        'timeline.track.setState',
        'timeline.track.setAudioState',
        'timeline.transition.setDissolve',
        'timeline.transition.removeDissolve',
        'timeline.transition.setWipe',
        'timeline.transition.removeWipe',
        'timeline.clip.setOpacity',
        'timeline.clip.setTransform',
        'timeline.caption.set',
        'timeline.marker.set',
        'timeline.audio.setClipGain',
        'timeline.audio.setMaster',
      ];
      for (final id in expectedA2) {
        expect(routedIds, contains(id), reason: 'Missing A2 capability $id');
      }

      // U3 capabilities promoted from pendingU3 to routed in A3
      for (final promotedId in const [
        'timeline.mask.set',
        'timeline.caption.setStyle',
        'timeline.effect.setEnabled',
      ]) {
        expect(
          catalog.lookup(promotedId)?.supportStatus,
          TimelineSupportStatus.routed,
        );
      }

      // E8: Visual mute/solo remains exempt with FEATURE_NOT_IMPLEMENTED
      final visMute = catalog.lookup('timeline.track.setVisualMuteSolo');
      expect(visMute?.supportStatus, TimelineSupportStatus.exempt);
      expect(visMute?.exemptCode, 'FEATURE_NOT_IMPLEMENTED');
    });
  });

  group('A2 E1 High-Frequency Clip Capabilities (dryRun == apply + Undo/Redo)', () {
    test('timeline.clip.split', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-split',
        capabilityId: 'timeline.clip.split',
        args: {
          'clipId': 'clip-v1',
          'at': Q.of(2).toJson(),
        },
        assertAfter: (doc) {
          final items = doc.toJson()['sequences'][0]['tracks'][0]['items'] as List;
          expect(items.length, 4);
        },
      );
    });

    test('timeline.clip.trim', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-trim',
        capabilityId: 'timeline.clip.trim',
        args: {
          'clipId': 'clip-v1',
          'edge': 'out',
          'delta': Q.of(-1).toJson(),
        },
      );
    });

    test('timeline.clip.rippleTrim', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-ripple-trim',
        capabilityId: 'timeline.clip.rippleTrim',
        args: {
          'clipId': 'clip-v1',
          'edge': 'out',
          'delta': Q.of(-1).toJson(),
        },
      );
    });

    test('timeline.clip.move', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-move',
        capabilityId: 'timeline.clip.move',
        args: {
          'clipId': 'clip-pip-1',
          'delta': Q.of(2).toJson(),
        },
      );
    });

    test('timeline.clip.moveMany', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-move-many',
        capabilityId: 'timeline.clip.moveMany',
        args: {
          'clipIds': ['clip-pip-1'],
          'delta': Q.of(1).toJson(),
          'mode': 'reject',
          'includeLinks': true,
        },
      );
    });

    test('timeline.clip.delete requires approvalToken', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-delete',
        capabilityId: 'timeline.clip.delete',
        args: {'clipId': 'clip-pip-1', 'ripple': false},
        requiresApproval: true,
      );
    });

    test('timeline.clip.rippleDelete requires approvalToken', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-ripple-delete',
        capabilityId: 'timeline.clip.rippleDelete',
        args: {
          'clipIds': ['clip-v2'],
        },
        requiresApproval: true,
      );
    });

    test('timeline.clip.slip', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-slip',
        capabilityId: 'timeline.clip.slip',
        args: {
          'clipId': 'clip-v1',
          'sourceDelta': Q.of(1).toJson(),
        },
      );
    });

    test('timeline.clip.roll', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-roll',
        capabilityId: 'timeline.clip.roll',
        args: {
          'leftClipId': 'clip-v1',
          'rightClipId': 'clip-v2',
          'delta': Q.of(1).toJson(),
        },
      );
    });

    test('timeline.clip.slide', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-slide',
        capabilityId: 'timeline.clip.slide',
        args: {
          'leftClipId': 'clip-v1',
          'clipId': 'clip-v2',
          'rightClipId': 'clip-v3',
          'delta': Q.of(1).toJson(),
        },
      );
    });
  });

  group('A2 E1 Track, Transition, Visual, Caption, Marker & Audio Capabilities', () {
    test('timeline.track.add (video and audio) and timeline.track.remove', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-add-video-track',
        capabilityId: 'timeline.track.add',
        args: {'kind': 'video', 'name': '新增画中画轨'},
        assertAfter: (doc) {
          final tracks = doc.toJson()['sequences'][0]['tracks'] as List;
          expect(tracks.any((t) => t['name'] == '新增画中画轨'), isTrue);
        },
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-add-audio-track',
        capabilityId: 'timeline.track.add',
        args: {'kind': 'audio', 'name': '音效轨'},
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-remove-track',
        capabilityId: 'timeline.track.remove',
        args: {
          'trackId': 'track-video-pip',
          'contentPolicy': 'removeContents',
        },
        requiresApproval: true,
      );
    });

    test('timeline.track.setState and timeline.track.setAudioState', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-track-state',
        capabilityId: 'timeline.track.setState',
        args: {'trackId': 'track-video-pip', 'locked': true},
        assertAfter: (doc) {
          final tracks = doc.toJson()['sequences'][0]['tracks'] as List;
          final pip = tracks.singleWhere((t) => t['id'] == 'track-video-pip');
          expect(pip['locked'], isTrue);
          expect(pip['syncLock'], isFalse);
        },
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-audio-state',
        capabilityId: 'timeline.track.setAudioState',
        args: {'trackId': 'track-audio-1', 'muted': true, 'solo': false},
        assertAfter: (doc) {
          final tracks = doc.toJson()['sequences'][0]['tracks'] as List;
          final audio = tracks.singleWhere((t) => t['id'] == 'track-audio-1');
          expect(audio['muted'], isTrue);
          expect(audio['solo'], isFalse);
        },
      );
    });

    test('timeline.transition.setDissolve / removeDissolve / setWipe / removeWipe', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-set-dissolve',
        capabilityId: 'timeline.transition.setDissolve',
        args: {
          'leftClipId': 'clip-v1',
          'rightClipId': 'clip-v2',
          'before': Q.of(1, 2).toJson(),
          'after': Q.of(1, 2).toJson(),
        },
        assertAfter: (doc) {
          expect((doc.toJson()['transitions'] as List).length, 1);
        },
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(includeDissolve: true),
        planId: 'a2-remove-dissolve',
        capabilityId: 'timeline.transition.removeDissolve',
        args: {'transitionId': 'tr-dissolve-1'},
        assertAfter: (doc) {
          expect((doc.toJson()['transitions'] as List), isEmpty);
        },
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-set-wipe',
        capabilityId: 'timeline.transition.setWipe',
        args: {
          'leftClipId': 'clip-v1',
          'rightClipId': 'clip-v2',
          'before': Q.of(1, 2).toJson(),
          'after': Q.of(1, 2).toJson(),
          'direction': 'right',
        },
        assertAfter: (doc) {
          final fx = doc.toJson()['effects'] as List;
          expect(fx.any((e) => e['type'] == wipeTransitionEffectType), isTrue);
        },
      );

      var wipeVer = 10;
      final withWipe = applyEdit(
        buildA2Fixture(),
        SetWipeTransition(
          'clip-v1',
          'clip-v2',
          Q.of(1, 2),
          Q.of(1, 2),
          direction: 'left',
        ),
        nextVersion: (_) => '${++wipeVer}',
        newId: () => 'fx-wipe-1',
      );
      await verifyDryRunApplyAndUndoRedo(
        seed: withWipe,
        planId: 'a2-remove-wipe',
        capabilityId: 'timeline.transition.removeWipe',
        args: {'effectId': 'fx-wipe-1'},
        assertAfter: (doc) {
          final fx = doc.toJson()['effects'] as List;
          expect(fx.any((e) => e['id'] == 'fx-wipe-1'), isFalse);
        },
      );
    });

    test('timeline.clip.setOpacity and timeline.clip.setTransform', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-opacity',
        capabilityId: 'timeline.clip.setOpacity',
        args: {'clipId': 'clip-v1', 'value': 0.5},
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-transform',
        capabilityId: 'timeline.clip.setTransform',
        args: {
          'clipId': 'clip-pip-1',
          'scaleX': 0.75,
          'scaleY': 0.75,
          'translateX': 120.0,
        },
        assertAfter: (doc) {
          final fx = (doc.toJson()['effects'] as List)
              .singleWhere((e) => e['type'] == 'transform2d');
          final p = fx['parameters'] as Map;
          expect(p['scaleX'], 0.75);
          expect(p['translateX'], 120.0);
          expect(p['anchorX'], 0.5);
        },
      );
    });

    test('E7 timeline.caption.set enforces MANUAL_FIELD_LOCKED by default and allows explicit automatic:false', () async {
      final port = MemoryTimelineEditPort(buildA2Fixture(), supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      // Default automatic: true rejects overwriting manual caption text.
      final blocked = await router.execute(
        TimelineEditPlan(
          planId: 'cap-asr-blocked',
          expectedRevision: port.revision,
          mode: TimelinePlanMode.apply,
          steps: [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.caption.set',
              args: {
                'cues': [
                  {
                    'id': 'cap-manual-1',
                    'start': Q.of(0).toJson(),
                    'duration': Q.of(2).toJson(),
                    'text': 'ASR 尝试覆盖手改字幕',
                    'language': 'zh-CN',
                  },
                ],
              },
            ),
          ],
        ),
      );
      expect(blocked.ok, isFalse);
      expect(blocked.error!.code, 'MANUAL_FIELD_LOCKED');
      expect(port.commandCount, 0);

      // Appending a non-overlapping caption while preserving manual cue succeeds under default automatic: true.
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-caption-append',
        capabilityId: 'timeline.caption.set',
        args: {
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
              'id': 'cap-asr-2',
              'start': Q.of(3).toJson(),
              'duration': Q.of(2).toJson(),
              'text': '新增自动字幕',
              'language': 'zh-CN',
            },
          ],
        },
        assertAfter: (doc) {
          expect((doc.toJson()['captions'] as List).length, 2);
        },
      );

      // Explicit automatic: false allows forced overwrite.
      final forced = await router.execute(
        TimelineEditPlan(
          planId: 'cap-force',
          expectedRevision: port.revision,
          mode: TimelinePlanMode.apply,
          steps: [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.caption.set',
              args: {
                'automatic': false,
                'cues': [
                  {
                    'id': 'cap-manual-1',
                    'start': Q.of(0).toJson(),
                    'duration': Q.of(2).toJson(),
                    'text': '显式强制修改后的字幕',
                    'language': 'zh-CN',
                  },
                ],
              },
            ),
          ],
        ),
      );
      expect(forced.ok, isTrue);
      expect(port.current.toJson()['captions'][0]['text'], '显式强制修改后的字幕');
    });

    test('timeline.marker.set, timeline.audio.setClipGain, timeline.audio.setMaster', () async {
      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-marker',
        capabilityId: 'timeline.marker.set',
        args: {
          'markers': [
            {
              'id': 'mk-1',
              'label': '原始标记',
              'time': Q.of(1).toJson(),
            },
            {
              'id': 'mk-2',
              'label': '高潮卡点',
              'time': Q.of(4).toJson(),
            },
          ],
        },
        assertAfter: (doc) {
          expect((doc.toJson()['markers'] as List).length, 2);
        },
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-clip-gain',
        capabilityId: 'timeline.audio.setClipGain',
        args: {'clipId': 'clip-a1', 'gainDb': -6.0},
      );

      await verifyDryRunApplyAndUndoRedo(
        seed: buildA2Fixture(),
        planId: 'a2-master-audio',
        capabilityId: 'timeline.audio.setMaster',
        args: {'gainDb': -3.0, 'pan': 0.25, 'muted': false, 'solo': false},
        assertAfter: (doc) {
          final master = (doc.toJson()['audioBuses'] as List)
              .singleWhere((b) => b['id'] == 'bus-master');
          expect(master['gainDb'], -3.0);
          expect(master['pan'], 0.25);
        },
      );
    });
  });

  group('A2 E2-E6 Multi-step U1 CompoundEditOperation Atomic Commit, Rollback & Approval', () {
    test('E2 & E3: 3-step plan with \$stepId.field commits as ONE undo step via CompoundEditOperation and round-trips undo/redo', () async {
      final port = MemoryTimelineEditPort(buildA2Fixture(), supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );
      final hashBefore = documentContentHashWithoutClocks(port.current);
      final revBefore = port.revision;

      final plan = TimelineEditPlan(
        planId: 'multi-split-opacity-dissolve',
        expectedRevision: revBefore,
        mode: TimelinePlanMode.apply,
        label: '分割镜头并加透明度和叠化转场',
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.split',
            args: {'clipId': 'clip-v1', 'at': Q.of(2).toJson()},
          ),
          TimelinePlanStep(
            stepId: 's2',
            capabilityId: 'timeline.clip.setOpacity',
            args: {'clipId': r'$s1.rightClipId', 'value': 0.6},
          ),
          TimelinePlanStep(
            stepId: 's3',
            capabilityId: 'timeline.transition.setDissolve',
            args: {
              'leftClipId': 'clip-v1',
              'rightClipId': r'$s1.rightClipId',
              'before': Q.of(1, 2).toJson(),
              'after': Q.of(1, 2).toJson(),
            },
          ),
        ],
      );

      final res = await router.execute(plan);
      expect(res.ok, isTrue, reason: 'Multi-step apply failed: ${res.error?.toJson()}');
      expect(res.predictedRevision, revBefore + BigInt.one);
      expect(port.commandCount, 1);

      final rightClipId = res.steps[0].outputs['rightClipId'] as String;
      expect(rightClipId, 'agent-multi-split-opacity-dissolve-s1-1');

      final jsonAfter = port.current.toJson();
      final tracks = jsonAfter['sequences'][0]['tracks'] as List;
      final mainItems = tracks[0]['items'] as List;
      expect(mainItems.any((c) => c['id'] == rightClipId), isTrue);
      expect((jsonAfter['transitions'] as List).length, 1);
      expect(
        (jsonAfter['transitions'] as List).single['rightClipId'],
        rightClipId,
      );
      final hashAfter = documentContentHashWithoutClocks(port.current);

      // E3: Single undo reverts ALL 3 steps atomically!
      final undone = await port.undo(expectedRevision: port.revision);
      expect(documentContentHashWithoutClocks(undone), hashBefore);

      // Single redo reapplies ALL 3 steps atomically!
      final redone = await port.redo(expectedRevision: port.revision);
      expect(documentContentHashWithoutClocks(redone), hashAfter);
    });

    test('multi-step apply still returns TRANSACTION_UNAVAILABLE when port.supportsCompound == false', () async {
      final port = MemoryTimelineEditPort(buildA2Fixture(), supportsCompound: false);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );
      final hashBefore = port.current.hash;

      final res = await router.execute(
        TimelineEditPlan(
          planId: 'no-compound',
          expectedRevision: port.revision,
          mode: TimelinePlanMode.apply,
          steps: [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.clip.split',
              args: {'clipId': 'clip-v1', 'at': Q.of(2).toJson()},
            ),
            TimelinePlanStep(
              stepId: 's2',
              capabilityId: 'timeline.clip.setOpacity',
              args: {'clipId': r'$s1.rightClipId', 'value': 0.5},
            ),
          ],
        ),
      );
      expect(res.ok, isFalse);
      expect(res.error!.code, transactionUnavailable);
      expect(port.commandCount, 0);
      expect(port.current.hash, hashBefore);
    });

    test('E4: mid-plan failure rolls back atomically with zero writes and reports failing stepId', () async {
      final port = MemoryTimelineEditPort(buildA2Fixture(), supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );
      final hashBefore = port.current.hash;
      final revBefore = port.revision;

      final res = await router.execute(
        TimelineEditPlan(
          planId: 'mid-plan-fail',
          expectedRevision: revBefore,
          mode: TimelinePlanMode.apply,
          steps: [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.clip.split',
              args: {'clipId': 'clip-v1', 'at': Q.of(2).toJson()},
            ),
            const TimelinePlanStep(
              stepId: 's2',
              capabilityId: 'timeline.clip.setOpacity',
              args: {'clipId': 'clip-nonexistent', 'value': 0.5},
            ),
          ],
        ),
      );
      expect(res.ok, isFalse);
      expect(res.error!.stepId, 's2');
      expect(res.error!.code, refNotFound);
      expect(port.commandCount, 0);
      expect(port.revision, revBefore);
      expect(port.current.hash, hashBefore);
    });

    test('E5 & E6: multi-step plan with destructive step enforces bound approvalToken and rejects tampering', () async {
      final port = MemoryTimelineEditPort(buildA2Fixture(), supportsCompound: true);
      final router = TimelineCapabilityRouter(
        catalog: TimelineCapabilityCatalog.defaults(),
        port: port,
      );

      final plan = TimelineEditPlan(
        planId: 'split-and-delete',
        expectedRevision: port.revision,
        mode: TimelinePlanMode.apply,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.split',
            args: {'clipId': 'clip-v1', 'at': Q.of(2).toJson()},
          ),
          const TimelinePlanStep(
            stepId: 's2',
            capabilityId: 'timeline.clip.delete',
            args: {'clipId': r'$s1.rightClipId', 'ripple': false},
          ),
        ],
      );

      final unapproved = await router.execute(plan);
      expect(unapproved.ok, isFalse);
      expect(unapproved.error!.code, approvalRequired);
      expect(unapproved.diff, isNotNull);
      expect(port.commandCount, 0);

      final token = router.approvalTokenFor(plan);

      // Tampering plan invalidates token.
      final tampered = TimelineEditPlan(
        planId: plan.planId,
        expectedRevision: plan.expectedRevision,
        mode: TimelinePlanMode.apply,
        approvalToken: token,
        steps: [
          TimelinePlanStep(
            stepId: 's1',
            capabilityId: 'timeline.clip.split',
            args: {'clipId': 'clip-v1', 'at': Q.of(1).toJson()},
          ),
          plan.steps[1],
        ],
      );
      final tamperedRes = await router.execute(tampered);
      expect(tamperedRes.ok, isFalse);
      expect(tamperedRes.error!.code, approvalRequired);
      expect(port.commandCount, 0);

      // Exact approved plan commits as 1 compound undo step.
      final approved = TimelineEditPlan(
        planId: plan.planId,
        expectedRevision: plan.expectedRevision,
        mode: TimelinePlanMode.apply,
        approvalToken: token,
        steps: plan.steps,
      );
      final okRes = await router.execute(approved);
      expect(okRes.ok, isTrue);
      expect(port.commandCount, 1);
    });
  });

  group('A2 Pure-Dart Web-safe Closure Guard', () {
    test('timeline_capability_router.dart and all timeline_*.dart files remain Web-safe (zero dart:io/ffi/html/Flutter)', () {
      final libDir = Directory('lib');
      final timelineFiles = libDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.split(Platform.pathSeparator).last.startsWith('timeline_'))
          .toList();
      expect(timelineFiles, isNotEmpty);
      final forbidden = RegExp(
        r'''imports+['"](dart:io|dart:ffi|dart:html|package:flutter/)''',
      );
      for (final file in timelineFiles) {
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
