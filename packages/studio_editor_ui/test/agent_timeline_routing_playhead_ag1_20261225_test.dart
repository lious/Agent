import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';

ProjectDocument _buildAg1Fixture({BigInt? revision}) {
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
    'projectId': 'proj-ag1-playhead-routing',
    'namespace': ns.toJson(),
    'revision': rev,
    'title': 'AG1 Agent 播放头路由测试工程',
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

({MemoryTimelineEditPort port, TimelineCapabilityRouter router})
_createRouter() {
  final port = MemoryTimelineEditPort(
    _buildAg1Fixture(),
    supportsCompound: true,
  );
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  return (port: port, router: router);
}

void main() {
  group('Slice AG1: Agent timeline routing playhead target resolution', () {
    test(
      'T1: split resolves playhead-hit clip and exact playhead time, rejects gap/edge fail-closed, preserves null playhead legacy midpoint',
      () async {
        final env = _createRouter();
        final doc = env.port.current;
        final initialHash = documentContentHashWithoutClocks(doc);

        // 1) Playhead at 6s -> clip-v2 @ 6s
        final planAt6 = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头切分',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
        );
        expect(planAt6.steps.single.capabilityId, 'timeline.clip.split');
        expect(planAt6.steps.single.args['clipId'], 'clip-v2');
        expect(
          Q.fromJson(
            Map<String, dynamic>.from(planAt6.steps.single.args['at'] as Map),
          ),
          Q.of(6),
        );
        final dry6 = await env.router.execute(planAt6);
        expect(dry6.ok, isTrue);

        // 2) Playhead at 2.5s -> clip-v1 @ 2.5s (exact Q(5, 2))
        final q25 = Q(BigInt.from(5), BigInt.from(2));
        final planAt25 = buildAgentTimelinePlanFromIntent(
          prompt: '切分当前视频',
          document: doc,
          sequence: 2,
          playhead: q25,
        );
        expect(planAt25.steps.single.capabilityId, 'timeline.clip.split');
        expect(planAt25.steps.single.args['clipId'], 'clip-v1');
        expect(
          Q.fromJson(
            Map<String, dynamic>.from(planAt25.steps.single.args['at'] as Map),
          ),
          q25,
        );
        final dry25 = await env.router.execute(planAt25);
        expect(dry25.ok, isTrue);

        // 3) Playhead at 4.5s (gap between clip-v1 [0,4) and clip-v2 [5,8)) -> REF_NOT_FOUND, zero write
        final planAtGap = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头切分',
          document: doc,
          sequence: 3,
          playhead: Q(BigInt.from(9), BigInt.from(2)),
        );
        expect(planAtGap.steps.single.capabilityId, 'timeline.clip.split');
        expect(planAtGap.steps.single.args['clipId'], isNot('clip-v1'));
        final dryGap = await env.router.execute(planAtGap);
        expect(dryGap.ok, isFalse);
        expect(dryGap.error?.code, 'REF_NOT_FOUND');
        expect(documentContentHashWithoutClocks(env.port.current), initialHash);

        // 4) Playhead at 5s (clip-v2 start edge) -> SPLIT_BOUNDARY, zero write
        final planAtEdge = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头切分',
          document: doc,
          sequence: 4,
          playhead: Q.of(5),
        );
        expect(planAtEdge.steps.single.args['clipId'], 'clip-v2');
        final dryEdge = await env.router.execute(planAtEdge);
        expect(dryEdge.ok, isFalse);
        expect(dryEdge.error?.code, 'INVALID_SPLIT');
        expect(documentContentHashWithoutClocks(env.port.current), initialHash);

        // 5) playhead == null -> backward-compatible first video clip midpoint (2s)
        final planLegacy = buildAgentTimelinePlanFromIntent(
          prompt: '切分首个视频片段',
          document: doc,
          sequence: 5,
        );
        expect(planLegacy.steps.single.capabilityId, 'timeline.clip.split');
        expect(planLegacy.steps.single.args['clipId'], 'clip-v1');
        expect(
          Q.fromJson(
            Map<String, dynamic>.from(
              planLegacy.steps.single.args['at'] as Map,
            ),
          ),
          Q.of(2),
        );
      },
    );

    test(
      'T2: delete and rippleDelete target playhead clip-v2, require approval, apply, and restore via single undo',
      () async {
        // Part A: normal delete at playhead 6s
        final envA = _createRouter();
        final hashA = documentContentHashWithoutClocks(envA.port.current);

        final delPlan = buildAgentTimelinePlanFromIntent(
          prompt: '删除当前片段',
          document: envA.port.current,
          sequence: 1,
          playhead: Q.of(6),
        );
        expect(delPlan.steps.single.capabilityId, 'timeline.clip.delete');
        expect(delPlan.steps.single.args['clipId'], 'clip-v2');
        final delDry = await envA.router.execute(delPlan);
        expect(delDry.ok, isTrue);
        expect(delDry.approvalRequired, isTrue);

        final delApply = await envA.router.execute(
          TimelineEditPlan(
            planId: delPlan.planId,
            expectedRevision: delPlan.expectedRevision,
            mode: TimelinePlanMode.apply,
            label: delPlan.label,
            steps: delPlan.steps,
            approvalToken: envA.router.approvalTokenFor(delPlan),
          ),
        );
        expect(delApply.ok, isTrue);
        expect(documentContentHashWithoutClocks(envA.port.current), isNot(hashA));

        await envA.port.undo(expectedRevision: envA.port.revision);
        expect(documentContentHashWithoutClocks(envA.port.current), hashA);

        // Part B: ripple delete at playhead 6s (must match BEFORE normal delete)
        final envB = _createRouter();
        final hashB = documentContentHashWithoutClocks(envB.port.current);

        final ripplePlan = buildAgentTimelinePlanFromIntent(
          prompt: '波纹删除当前片段',
          document: envB.port.current,
          sequence: 2,
          playhead: Q.of(6),
        );
        expect(
          ripplePlan.steps.single.capabilityId,
          'timeline.clip.rippleDelete',
        );
        expect(ripplePlan.steps.single.args['clipIds'], ['clip-v2']);
        final rippleDry = await envB.router.execute(ripplePlan);
        expect(rippleDry.ok, isTrue);
        expect(rippleDry.approvalRequired, isTrue);

        final rippleApply = await envB.router.execute(
          TimelineEditPlan(
            planId: ripplePlan.planId,
            expectedRevision: ripplePlan.expectedRevision,
            mode: TimelinePlanMode.apply,
            label: ripplePlan.label,
            steps: ripplePlan.steps,
            approvalToken: envB.router.approvalTokenFor(ripplePlan),
          ),
        );
        expect(rippleApply.ok, isTrue);
        expect(documentContentHashWithoutClocks(envB.port.current), isNot(hashB));

        await envB.port.undo(expectedRevision: envB.port.revision);
        expect(documentContentHashWithoutClocks(envB.port.current), hashB);
      },
    );

    test(
      'T3: trim routes front/back to timeline.clip.trim with exact Q delta and rejects ambiguous direction fail-closed',
      () async {
        final env = _createRouter();
        final doc = env.port.current;
        final initialHash = documentContentHashWithoutClocks(doc);

        // 1) 剪掉前半段 @ 6s on clip-v2 [5, 8) -> edge=in, delta=+1s
        final trimIn = buildAgentTimelinePlanFromIntent(
          prompt: '剪掉前半段',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
        );
        expect(trimIn.steps.single.capabilityId, 'timeline.clip.trim');
        expect(trimIn.steps.single.args['clipId'], 'clip-v2');
        expect(trimIn.steps.single.args['edge'], 'in');
        expect(trimIn.steps.single.args['ripple'], false);
        expect(
          Q.fromJson(
            Map<String, dynamic>.from(trimIn.steps.single.args['delta'] as Map),
          ),
          Q.of(1),
        );
        final dryIn = await env.router.execute(trimIn);
        expect(dryIn.ok, isTrue);

        // 2) 剪掉后半段 @ 6s on clip-v2 [5, 8) -> edge=out, delta=-2s
        final trimOut = buildAgentTimelinePlanFromIntent(
          prompt: '剪掉后半段',
          document: doc,
          sequence: 2,
          playhead: Q.of(6),
        );
        expect(trimOut.steps.single.capabilityId, 'timeline.clip.trim');
        expect(trimOut.steps.single.args['clipId'], 'clip-v2');
        expect(trimOut.steps.single.args['edge'], 'out');
        expect(trimOut.steps.single.args['ripple'], false);
        expect(
          Q.fromJson(
            Map<String, dynamic>.from(
              trimOut.steps.single.args['delta'] as Map,
            ),
          ),
          Q.of(-2),
        );
        final dryOut = await env.router.execute(trimOut);
        expect(dryOut.ok, isTrue);

        // 3) Ambiguous direction -> timeline.intent.unrecognized -> CAPABILITY_UNKNOWN, zero write
        final ambiguous = buildAgentTimelinePlanFromIntent(
          prompt: '修剪到播放头',
          document: doc,
          sequence: 3,
          playhead: Q.of(6),
        );
        expect(
          ambiguous.steps.single.capabilityId,
          'timeline.intent.unrecognized',
        );
        final dryAmb = await env.router.execute(ambiguous);
        expect(dryAmb.ok, isFalse);
        expect(dryAmb.error?.code, 'CAPABILITY_UNKNOWN');
        expect(documentContentHashWithoutClocks(env.port.current), initialHash);
      },
    );

    test(
      'T4: audio gain targets playhead audio clip, parses +-N dB, rejects out-of-range fail-closed, and safely falls back when playhead misses audio',
      () async {
        final env = _createRouter();
        final doc = env.port.current;
        final initialHash = documentContentHashWithoutClocks(doc);

        // 1) 降低音频增益 -3dB @ 6s -> clip-a2, -3.0
        final g1 = buildAgentTimelinePlanFromIntent(
          prompt: '降低音频增益 -3dB',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
        );
        expect(g1.steps.single.capabilityId, 'timeline.audio.setClipGain');
        expect(g1.steps.single.args['clipId'], 'clip-a2');
        expect(g1.steps.single.args['gainDb'], -3.0);
        expect((await env.router.execute(g1)).ok, isTrue);

        // 2) 音量 +2.5 dB @ 6s -> clip-a2, +2.5
        final g2 = buildAgentTimelinePlanFromIntent(
          prompt: '音量 +2.5 dB',
          document: doc,
          sequence: 2,
          playhead: Q.of(6),
        );
        expect(g2.steps.single.args['clipId'], 'clip-a2');
        expect(g2.steps.single.args['gainDb'], 2.5);
        expect((await env.router.execute(g2)).ok, isTrue);

        // 3) 降低音频增益 (no explicit number) @ 6s -> clip-a2, default -6.0
        final g3 = buildAgentTimelinePlanFromIntent(
          prompt: '降低音频增益',
          document: doc,
          sequence: 3,
          playhead: Q.of(6),
        );
        expect(g3.steps.single.args['clipId'], 'clip-a2');
        expect(g3.steps.single.args['gainDb'], -6.0);
        expect((await env.router.execute(g3)).ok, isTrue);

        // 4) 增益 -80dB (out of [-60, +20]) -> TOOL_SCHEMA_INVALID, zero write
        final gOut = buildAgentTimelinePlanFromIntent(
          prompt: '增益 -80dB',
          document: doc,
          sequence: 4,
          playhead: Q.of(6),
        );
        expect(gOut.steps.single.capabilityId, 'timeline.audio.setClipGain');
        final dryOut = await env.router.execute(gOut);
        expect(dryOut.ok, isFalse);
        expect(dryOut.error?.code, 'TOOL_SCHEMA_INVALID');
        expect(documentContentHashWithoutClocks(env.port.current), initialHash);

        // 5) Playhead in gap (4.5s) -> safe fallback to first audio clip (clip-a1)
        final gFallback = buildAgentTimelinePlanFromIntent(
          prompt: '降低音量 4dB',
          document: doc,
          sequence: 5,
          playhead: Q(BigInt.from(9), BigInt.from(2)),
        );
        expect(gFallback.steps.single.args['clipId'], 'clip-a1');
        expect(gFallback.steps.single.args['gainDb'], -4.0);
        expect((await env.router.execute(gFallback)).ok, isTrue);
      },
    );

    test(
      'T5: static Web-safe & redline guard on agent_approval_diff_card.dart and baseline parity for caption/marker/rename/unrecognized',
      () {
        final src = File('lib/agent_approval_diff_card.dart').readAsStringSync();
        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'showDialog(',
          'AlertDialog(',
          'Color(0x',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(src.contains(forbidden), isFalse, reason: 'Found $forbidden');
        }

        final doc = _buildAg1Fixture();
        final capPlan = buildAgentTimelinePlanFromIntent(
          prompt: '添加字幕：你好世界',
          document: doc,
          sequence: 1,
          playhead: Q.of(6),
        );
        expect(capPlan.steps.single.capabilityId, 'timeline.caption.set');
        expect(capPlan.steps.single.args['automatic'], isTrue);

        final markerPlan = buildAgentTimelinePlanFromIntent(
          prompt: '在播放头添加标记：高潮',
          document: doc,
          sequence: 2,
          playhead: Q.of(6),
        );
        expect(markerPlan.steps.single.capabilityId, 'timeline.marker.set');

        final renamePlan = buildAgentTimelinePlanFromIntent(
          prompt: '重命名工程：新片名',
          document: doc,
          sequence: 3,
          playhead: Q.of(6),
        );
        expect(renamePlan.steps.single.capabilityId, 'timeline.project.rename');
        expect(renamePlan.steps.single.args['title'], '新片名');

        final unknownPlan = buildAgentTimelinePlanFromIntent(
          prompt: '帮我随机加个炫酷特效',
          document: doc,
          sequence: 4,
          playhead: Q.of(6),
        );
        expect(
          unknownPlan.steps.single.capabilityId,
          'timeline.intent.unrecognized',
        );
      },
    );
  });
}
