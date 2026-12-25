import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';

ProjectDocument _buildAg3Fixture({BigInt? revision, bool lockVideoTrack = false}) {
  final rev = (revision ?? BigInt.from(10)).toString();
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q0 = Q.of(0).toJson();
  final q1 = Q.of(1).toJson();
  final q3 = Q.of(3).toJson();
  final q4 = Q.of(4).toJson();
  final q5 = Q.of(5).toJson();
  final q8 = Q.of(8).toJson();
  final q12 = Q.of(12).toJson();
  final ns = Namespace('studio', 't1', 'w1');

  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-ag3-selected-clip',
    'namespace': ns.toJson(),
    'revision': rev,
    'title': 'AG3 Agent 选中片段优先测试工程',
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
        'duration': q8,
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
                'effectIds': <Object?>[],
                'shotId': null,
                'candidateId': null,
                'provenanceId': null,
              },
              {
                'id': 'pro-gap-v1',
                'trackId': 'track-video-main',
                'timelineRange': {'start': q4, 'duration': q1},
              },
              {
                'id': 'clip-v2',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '中段镜头',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q5, 'duration': q3},
                'sourceRange': {'start': q5, 'duration': q3},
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
            'id': 'track-audio-main',
            'sequenceId': 'sequence-main',
            'name': '主音频轨',
            'kind': 'audio',
            'order': 1,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': true,
            'busId': 'bus-master',
            'items': [
              {
                'id': 'clip-a1',
                'version': '1',
                'trackId': 'track-audio-main',
                'name': '人声一',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-a1',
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
              {
                'id': 'pro-gap-a1',
                'trackId': 'track-audio-main',
                'timelineRange': {'start': q4, 'duration': q1},
              },
              {
                'id': 'clip-a2',
                'version': '1',
                'trackId': 'track-audio-main',
                'name': '人声二',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-a1',
                  'version': '1',
                  'streamId': 'stream-a1',
                },
                'timelineRange': {'start': q5, 'duration': q3},
                'sourceRange': {'start': q5, 'duration': q3},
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
        ],
        'markerIds': <Object?>[],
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
    'assets': [
      {
        'contentFingerprint': blobHash,
        'externalLocator': null,
        'id': 'asset-v1',
        'kind': 'video',
        'name': 'sample.mp4',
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
            'duration': q12,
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
            'duration': q12,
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
    'effects': <Object?>[],
    'transitions': <Object?>[],
    'captions': <Object?>[],
    'markers': <Object?>[],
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router}) _createRouter({
  bool lockVideoTrack = false,
}) {
  final port = MemoryTimelineEditPort(
    _buildAg3Fixture(lockVideoTrack: lockVideoTrack),
    supportsCompound: true,
  );
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  return (port: port, router: router);
}

Q _q(Object? raw) => Q.fromJson(Map<String, dynamic>.from(raw as Map));

String _hash(ProjectDocument doc) => documentContentHashWithoutClocks(doc);

Future<dynamic> _apply(
  TimelineCapabilityRouter router,
  TimelineEditPlan plan,
) {
  return router.execute(
    TimelineEditPlan(
      planId: plan.planId,
      expectedRevision: plan.expectedRevision,
      mode: TimelinePlanMode.apply,
      label: plan.label,
      steps: plan.steps,
      approvalToken: router.approvalTokenFor(plan),
    ),
  );
}

void main() {
  group('Slice AG3: Agent selected-clip priority and split chip copy', () {
    test(
      'T1: delete and ripple delete prefer the single selected clip regardless of playhead, apply, and restore via single undo',
      () async {
        // Part A: delete. Playhead 6s is over clip-v2, selection is clip-v1.
        final envA = _createRouter();
        final hashA = _hash(envA.port.current);
        final delPlan = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: envA.port.current,
          sequence: 1,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1'],
        );
        expect(delPlan.steps.single.capabilityId, 'timeline.clip.delete');
        expect(delPlan.steps.single.args['clipId'], 'clip-v1');
        expect(delPlan.mode, TimelinePlanMode.dryRun);
        expect(delPlan.expectedRevision, envA.port.current.revision);
        final delDry = await envA.router.execute(delPlan);
        expect(delDry.ok, isTrue);
        expect(delDry.approvalRequired, isTrue);
        expect(_hash(envA.port.current), hashA);
        final delApply = await _apply(envA.router, delPlan);
        expect(delApply.ok, isTrue);
        expect(_hash(envA.port.current), isNot(hashA));
        await envA.port.undo(expectedRevision: envA.port.revision);
        expect(_hash(envA.port.current), hashA);

        // Part B: ripple delete under the same selection.
        final envB = _createRouter();
        final hashB = _hash(envB.port.current);
        final ripplePlan = buildAgentTimelinePlanFromIntent(
          prompt: '波纹删除当前片段',
          document: envB.port.current,
          sequence: 2,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1'],
        );
        expect(
          ripplePlan.steps.single.capabilityId,
          'timeline.clip.rippleDelete',
        );
        expect(ripplePlan.steps.single.args['clipIds'], ['clip-v1']);
        final rippleDry = await envB.router.execute(ripplePlan);
        expect(rippleDry.ok, isTrue);
        expect(rippleDry.approvalRequired, isTrue);
        final rippleApply = await _apply(envB.router, ripplePlan);
        expect(rippleApply.ok, isTrue);
        expect(_hash(envB.port.current), isNot(hashB));
        await envB.port.undo(expectedRevision: envB.port.revision);
        expect(_hash(envB.port.current), hashB);

        // Part C: a single selected audio clip is also deleted regardless of playhead.
        final envC = _createRouter();
        final audioDel = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: envC.port.current,
          sequence: 3,
          playhead: Q.of(2),
          selectedClipIds: ['clip-a2'],
        );
        expect(audioDel.steps.single.capabilityId, 'timeline.clip.delete');
        expect(audioDel.steps.single.args['clipId'], 'clip-a2');
      },
    );

    test(
      'T2: split cuts the selected clip only when it contains the playhead; otherwise fails closed without falling back',
      () async {
        final env = _createRouter();
        final doc = env.port.current;
        final initialHash = _hash(doc);

        // 1) Playhead 6s, selected clip-v2 -> split clip-v2 @ 6s.
        final hit = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头切分',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v2'],
        );
        expect(hit.steps.single.capabilityId, 'timeline.clip.split');
        expect(hit.steps.single.args['clipId'], 'clip-v2');
        expect(_q(hit.steps.single.args['at']), Q.of(6));
        final hitDry = await env.router.execute(hit);
        expect(hitDry.ok, isTrue);
        expect(_hash(env.port.current), initialHash);

        // 2) Playhead 2s (inside clip-v1), selected clip-v2 -> fail closed.
        final miss = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头切分',
          document: doc,
          sequence: 2,
          playhead: Q.of(2),
          selectedClipIds: ['clip-v2'],
        );
        expect(miss.steps.single.capabilityId, 'timeline.clip.split');
        expect(
          miss.steps.single.args['clipId'],
          'agent-selection-not-at-playhead',
        );
        expect(_q(miss.steps.single.args['at']), Q.of(2));
        final missDry = await env.router.execute(miss);
        expect(missDry.ok, isFalse);
        expect(missDry.error?.code, 'REF_NOT_FOUND');
        expect(_hash(env.port.current), initialHash);

        // 3) Playhead 6s, selected clip-v1 and clip-v2 -> exactly one candidate (clip-v2).
        final multi = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头切分',
          document: doc,
          sequence: 3,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1', 'clip-v2'],
        );
        expect(multi.steps.single.capabilityId, 'timeline.clip.split');
        expect(multi.steps.single.args['clipId'], 'clip-v2');
        expect(_q(multi.steps.single.args['at']), Q.of(6));

        // 4) Selected clip-v1 plus selected audio clip-a1, playhead 2s inside both:
        //    only the selected video clip is a split candidate.
        final withAudio = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头切分',
          document: doc,
          sequence: 4,
          playhead: Q.of(2),
          selectedClipIds: ['clip-a1', 'clip-v1'],
        );
        expect(withAudio.steps.single.capabilityId, 'timeline.clip.split');
        expect(withAudio.steps.single.args['clipId'], 'clip-v1');
      },
    );

    test(
      'T3: omitted, empty, or invalid selection and null playhead keep AG1 behavior exactly',
      () async {
        final env = _createRouter();
        final doc = env.port.current;

        final omitted = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
        );
        expect(omitted.steps.single.args['clipId'], 'clip-v2');

        final empty = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: doc,
          sequence: 2,
          playhead: Q.of(6),
          selectedClipIds: const [],
        );
        expect(empty.steps.single.args['clipId'], 'clip-v2');

        final invalid = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: doc,
          sequence: 3,
          playhead: Q.of(6),
          selectedClipIds: ['not-in-document'],
        );
        expect(invalid.steps.single.args['clipId'], 'clip-v2');

        // Gap ids are not valid selections.
        final gap = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: doc,
          sequence: 4,
          playhead: Q.of(6),
          selectedClipIds: ['pro-gap-v1'],
        );
        expect(gap.steps.single.args['clipId'], 'clip-v2');

        // Invalid id mixed with one valid id -> the valid id is the single selection.
        final mixed = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: doc,
          sequence: 5,
          playhead: Q.of(6),
          selectedClipIds: ['not-in-document', 'clip-v1', 'clip-v1'],
        );
        expect(mixed.steps.single.args['clipId'], 'clip-v1');

        // playhead == null keeps the legacy first-clip midpoint even with a selection.
        final legacy = buildAgentTimelinePlanFromIntent(
          prompt: '切分首个视频片段',
          document: doc,
          sequence: 6,
          selectedClipIds: ['clip-v2'],
        );
        expect(legacy.steps.single.capabilityId, 'timeline.clip.split');
        expect(legacy.steps.single.args['clipId'], 'clip-v1');
        expect(_q(legacy.steps.single.args['at']), Q.of(2));

        final legacyDelete = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: doc,
          sequence: 7,
          selectedClipIds: ['clip-v2'],
        );
        expect(legacyDelete.steps.single.args['clipId'], 'clip-v1');
      },
    );

    test(
      'T4: multi-selection fails closed; trim needs the selected video clip under the playhead; gain prefers a selected audio clip; locked track rejects FIELD_LOCKED',
      () async {
        final env = _createRouter();
        final doc = env.port.current;
        final initialHash = _hash(doc);

        // 1) Multi-selection delete -> unrecognized -> CAPABILITY_UNKNOWN, zero write.
        final multiDelete = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1', 'clip-v2'],
        );
        expect(
          multiDelete.steps.single.capabilityId,
          'timeline.intent.unrecognized',
        );
        final multiDry = await env.router.execute(multiDelete);
        expect(multiDry.ok, isFalse);
        expect(multiDry.error?.code, 'CAPABILITY_UNKNOWN');
        expect(_hash(env.port.current), initialHash);

        final multiRipple = buildAgentTimelinePlanFromIntent(
          prompt: '波纹删除当前片段',
          document: doc,
          sequence: 2,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1', 'clip-v2'],
        );
        expect(
          multiRipple.steps.single.capabilityId,
          'timeline.intent.unrecognized',
        );

        // 2) Playhead 2s, selected clip-v1, 剪掉前半段 -> trim in clip-v1 delta 2s.
        final trimOk = buildAgentTimelinePlanFromIntent(
          prompt: '剪掉前半段',
          document: doc,
          sequence: 3,
          playhead: Q.of(2),
          selectedClipIds: ['clip-v1'],
        );
        expect(trimOk.steps.single.capabilityId, 'timeline.clip.trim');
        expect(trimOk.steps.single.args['clipId'], 'clip-v1');
        expect(trimOk.steps.single.args['edge'], 'in');
        expect(trimOk.steps.single.args['ripple'], false);
        expect(_q(trimOk.steps.single.args['delta']), Q.of(2));
        final trimDry = await env.router.execute(trimOk);
        expect(trimDry.ok, isTrue);

        // 3) Playhead 6s, selected clip-v1 (not under playhead) -> unrecognized, zero write.
        final trimMiss = buildAgentTimelinePlanFromIntent(
          prompt: '剪掉前半段',
          document: doc,
          sequence: 4,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1'],
        );
        expect(
          trimMiss.steps.single.capabilityId,
          'timeline.intent.unrecognized',
        );
        final trimMissDry = await env.router.execute(trimMiss);
        expect(trimMissDry.ok, isFalse);
        expect(trimMissDry.error?.code, 'CAPABILITY_UNKNOWN');
        expect(_hash(env.port.current), initialHash);

        // 4) Selected clip-a2, playhead 2s not on clip-a2 -> gain targets clip-a2, -3 dB.
        final gain = buildAgentTimelinePlanFromIntent(
          prompt: '降低音频增益 -3dB',
          document: doc,
          sequence: 5,
          playhead: Q.of(2),
          selectedClipIds: ['clip-a2'],
        );
        expect(gain.steps.single.capabilityId, 'timeline.audio.setClipGain');
        expect(gain.steps.single.args['clipId'], 'clip-a2');
        expect(gain.steps.single.args['gainDb'], -3.0);

        // Only a video clip selected -> AG1 gain rule (playhead audio clip clip-a1).
        final gainVideoOnly = buildAgentTimelinePlanFromIntent(
          prompt: '降低音频增益 -3dB',
          document: doc,
          sequence: 6,
          playhead: Q.of(2),
          selectedClipIds: ['clip-v2'],
        );
        expect(gainVideoOnly.steps.single.args['clipId'], 'clip-a1');

        // Two selected audio clips -> unrecognized.
        final gainMulti = buildAgentTimelinePlanFromIntent(
          prompt: '降低音频增益 -3dB',
          document: doc,
          sequence: 7,
          playhead: Q.of(2),
          selectedClipIds: ['clip-a1', 'clip-a2'],
        );
        expect(
          gainMulti.steps.single.capabilityId,
          'timeline.intent.unrecognized',
        );

        // 5) Selected clip on a locked video track -> still targets it, FIELD_LOCKED, zero write.
        final locked = _createRouter(lockVideoTrack: true);
        final lockedHash = _hash(locked.port.current);
        final lockedDelete = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: locked.port.current,
          sequence: 8,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1'],
        );
        expect(lockedDelete.steps.single.capabilityId, 'timeline.clip.delete');
        expect(lockedDelete.steps.single.args['clipId'], 'clip-v1');
        final lockedDry = await locked.router.execute(lockedDelete);
        expect(lockedDry.ok, isFalse);
        expect(lockedDry.error?.code, 'FIELD_LOCKED');
        expect(_hash(locked.port.current), lockedHash);
      },
    );

    testWidgets(
      'T5: shell passes session.selected into the Agent plan and the split chip copy says 播放头切分',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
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

        session.selectClip('clip-v1');
        expect(session.selected.map((c) => c.id), ['clip-v1']);
        session.playheadUs = 6000000;

        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        // Chip copy.
        expect(find.byKey(const Key('agent-quick-intent-split')), findsOneWidget);
        expect(find.text('播放头切分'), findsOneWidget);
        expect(find.text('切分首个片段'), findsNothing);

        // Type 删除当前片段 and stage it.
        await tester.enterText(
          find.byKey(const Key('agent-input')),
          '删除当前片段',
        );
        final stage = find.byKey(const Key('shell-agent-stage-demo'));
        await tester.ensureVisible(stage);
        await tester.tap(stage);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.textContaining('clip-v1'), findsWidgets);
        expect(find.textContaining('clip-v2'), findsNothing);

        // Reject, then tap the split chip: input becomes 在播放头切分.
        final reject = find.byKey(const Key('agent-diff-reject'));
        if (reject.evaluate().isNotEmpty) {
          await tester.ensureVisible(reject);
          await tester.tap(reject);
          await tester.pumpAndSettle();
        }
        final splitChip = find.byKey(const Key('agent-quick-intent-split'));
        await tester.ensureVisible(splitChip);
        await tester.tap(splitChip);
        await tester.pumpAndSettle();
        final input = tester.widget<TextField>(
          find.byKey(const Key('agent-input')),
        );
        expect(input.controller!.text, '在播放头切分');
      },
    );

    test(
      'T6: static Web-safe and redline guard; caption, marker, rename ignore selection',
      () {
        for (final path in const [
          'lib/agent_approval_diff_card.dart',
          'lib/studio_desktop_shell_app.dart',
          'lib/art_reachability_surfaces.dart',
        ]) {
          final src = File(path).readAsStringSync();
          for (final forbidden in const [
            "import 'dart:io'",
            'dart:ffi',
            'dart:isolate',
            'dart:html',
            'showDialog(',
            'AlertDialog(',
            'Color(0x',
            'Timer.',
          ]) {
            expect(
              src.contains(forbidden),
              isFalse,
              reason: '$path contains $forbidden',
            );
          }
        }
        // DateTime.now already exists in the shell and reachability surfaces
        // before AG3; only the plan builder file is required to stay free of it.
        expect(
          File('lib/agent_approval_diff_card.dart')
              .readAsStringSync()
              .contains('DateTime.now'),
          isFalse,
        );
        final shell = File('lib/studio_desktop_shell_app.dart').readAsStringSync();
        expect(shell.contains('session.selected'), isTrue);
        // The new parameter is named selectedClipIds; the other model's
        // StudioWorkbenchController.selectedClipId must not be read.
        expect(shell.contains('StudioWorkbenchController'), isFalse);
        expect(RegExp(r'selectedClipId([^s]|$)').hasMatch(shell), isFalse);

        final doc = _buildAg3Fixture();
        final capPlan = buildAgentTimelinePlanFromIntent(
          prompt: '添加字幕：你好世界',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1'],
        );
        final capBase = buildAgentTimelinePlanFromIntent(
          prompt: '添加字幕：你好世界',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
        );
        expect(capPlan.steps.single.capabilityId, 'timeline.caption.set');
        expect(capPlan.steps.single.args['automatic'], isTrue);
        expect(
          capPlan.steps.single.args.toString(),
          capBase.steps.single.args.toString(),
        );

        final markerPlan = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头添加标记：高潮',
          document: doc,
          sequence: 2,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1', 'clip-v2'],
        );
        expect(markerPlan.steps.single.capabilityId, 'timeline.marker.set');

        final renamePlan = buildAgentTimelinePlanFromIntent(
          prompt: '重命名工程：新片名',
          document: doc,
          sequence: 3,
          playhead: Q.of(6),
          selectedClipIds: ['clip-v1'],
        );
        expect(renamePlan.steps.single.capabilityId, 'timeline.project.rename');
        expect(renamePlan.steps.single.args['title'], '新片名');
      },
    );
  });
}
