import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

Uint8List _makeWavBytes({int payloadLen = 64}) {
  final out = Uint8List(44 + payloadLen);
  final bd = ByteData.sublistView(out);
  out.setRange(0, 4, ascii.encode('RIFF'));
  bd.setUint32(4, 36 + payloadLen, Endian.little);
  out.setRange(8, 12, ascii.encode('WAVE'));
  out.setRange(12, 16, ascii.encode('fmt '));
  bd.setUint32(16, 16, Endian.little);
  bd.setUint16(20, 1, Endian.little);
  bd.setUint16(22, 2, Endian.little);
  bd.setUint32(24, 48000, Endian.little);
  bd.setUint32(28, 48000 * 4, Endian.little);
  bd.setUint16(32, 4, Endian.little);
  bd.setUint16(34, 16, Endian.little);
  out.setRange(36, 40, ascii.encode('data'));
  bd.setUint32(40, payloadLen, Endian.little);
  for (var i = 0; i < payloadLen; i++) {
    out[44 + i] = (i * 7 + 3) & 0xff;
  }
  return out;
}

Uint8List _makeMp3Bytes() => Uint8List.fromList([
  ...ascii.encode('ID3'),
  3, 0, 0, 0, 0, 0, 10,
  0xff, 0xfb, 0x90, 0x64, 0, 0, 0, 0,
]);

Uint8List _makeM4aBytes() => Uint8List.fromList([
  0, 0, 0, 20,
  ...ascii.encode('ftyp'),
  ...ascii.encode('M4A '),
  0, 0, 0, 0,
  ...ascii.encode('isom'),
]);

Uint8List _makeOggBytes() => Uint8List.fromList([
  ...ascii.encode('OggS'),
  0, 2, 0, 0, 0, 0, 0, 0, 0, 0,
  ...ascii.encode('OpusHead'),
]);

Uint8List _makeFlacBytes() => Uint8List.fromList([
  ...ascii.encode('fLaC'),
  0x80, 0, 0, 34, 0, 0, 0, 0,
]);

Uint8List _makeUnknownBytes() => Uint8List.fromList([
  0xde, 0xad, 0xbe, 0xef, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08,
]);

MediaBinEntry _makeAudioEntry({
  required String id,
  required String name,
  required Uint8List bytes,
  String? uri,
  int durationUs = 3000000,
  int sampleRate = 48000,
  int channels = 2,
  bool offline = false,
  MediaBinType type = MediaBinType.audio,
}) {
  final hash = exchange.sha256Hex(bytes);
  return MediaBinEntry(
    source: MediaCacheSource(
      assetId: id,
      sourceHash: hash,
      uri: uri ?? '/sandbox/originals/$hash.wav',
      durationUs: durationUs,
      sampleRate: sampleRate,
      channels: channels,
    ),
    name: name,
    type: type,
    offline: offline,
  );
}

DesktopWorkbenchSession _newSessionWithAudioTrack({
  String draftId = 'draft-audio-append',
}) {
  final session = DesktopWorkbenchSession();
  session.boundDraftId = draftId;
  return session;
}

String _firstAudioTrackId(ProjectDocument doc) {
  final tracks = (doc.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  return tracks.firstWhere((t) => t['kind'] == 'audio')['id'] as String;
}

String _firstVideoTrackId(ProjectDocument doc) {
  final tracks = (doc.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  return tracks.firstWhere((t) => t['kind'] == 'video')['id'] as String;
}

Q _trackTail(ProjectDocument doc, String trackId) {
  final tracks = (doc.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  final track = tracks.singleWhere((t) => t['id'] == trackId);
  var tail = Q.of(0);
  for (final item in (track['items'] as List).cast<Map>()) {
    final end =
        Q.fromJson(item['timelineRange']['start']) +
        Q.fromJson(item['timelineRange']['duration']);
    if (end > tail) tail = end;
  }
  return tail;
}

void main() {
  group('Group A #2: timeline.audio.appendAsset (T1-T9)', () {
    test('T1: online standalone audio + real bytes + rights attested routes to timeline.audio.appendAsset', () async {
      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final wav = _makeWavBytes();
      final entry = _makeAudioEntry(
        id: 'bgm-intro',
        name: '开场配乐.wav',
        bytes: wav,
        durationUs: 3000000,
      );
      session.putMedia(entry);
      session.agentOriginalMediaByteReader = ({
        required String draftId,
        required String mediaBinId,
        required String sourceHash,
        required String uri,
      }) async => mediaBinId == entry.id ? wav : null;

      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);
      final audioTrackId = _firstAudioTrackId(port.current);

      final hostCtx = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        projectGeneration: session.projectGeneration,
        mediaBinEntries: session.media,
        originalMediaByteReader: session.agentOriginalMediaByteReader,
        audioRightsAttested: true,
        hasActivePanelSession: session.hasActivePanelSession,
      );

      final prepared = await prepareAgentAudioAppendPlan(
        prompt: '追加音频素材 开场配乐.wav 到 $audioTrackId',
        document: port.current,
        sequence: 1,
        hostContext: hostCtx,
      );

      expect(prepared.plan.steps, hasLength(1));
      expect(prepared.plan.steps.single.capabilityId, 'timeline.audio.appendAsset');
      expect(prepared.plan.steps.single.args['targetTrackId'], audioTrackId);
      expect(prepared.plan.steps.single.args.containsKey('newClipId'), isFalse);
      expect(prepared.binding, isNotNull);
      expect(prepared.binding!.mediaBinId, entry.id);
      expect(prepared.binding!.targetTrackId, audioTrackId);

      final preview = await harness.previewTimelinePlan(prepared.plan);
      expect(preview.ok, isTrue, reason: preview.error?.message);
    });

    test('T2: payload derives from real bytes, detects MIME by signature, and rejects tampered bytes with AUDIO_BYTES_HASH_MISMATCH', () async {
      expect(detectAgentAudioSignature(_makeWavBytes())?.mime, 'audio/wav');
      expect(detectAgentAudioSignature(_makeMp3Bytes())?.mime, 'audio/mpeg');
      expect(detectAgentAudioSignature(_makeM4aBytes())?.mime, 'audio/mp4');
      expect(detectAgentAudioSignature(_makeOggBytes())?.mime, 'audio/ogg');
      expect(detectAgentAudioSignature(_makeFlacBytes())?.mime, 'audio/flac');
      expect(detectAgentAudioSignature(_makeUnknownBytes()), isNull);

      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final mp3 = _makeMp3Bytes();
      final entry = _makeAudioEntry(
        id: 'bgm-mp3',
        name: '旁白.txt',
        bytes: mp3,
        uri: '/sandbox/originals/misleading.txt',
        durationUs: 2500000,
      );
      session.putMedia(entry);
      final port = WorkbenchTimelineEditPort(session);
      final audioTrackId = _firstAudioTrackId(port.current);

      final ctx = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        projectGeneration: session.projectGeneration,
        mediaBinEntries: session.media,
        mediaBytesByBinId: {entry.id: mp3},
        audioRightsAttested: true,
      );

      final plan = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材 旁白.txt 到 $audioTrackId',
        document: port.current,
        sequence: 2,
        hostContext: ctx,
      );
      expect(plan.steps.single.capabilityId, 'timeline.audio.appendAsset');
      final args = plan.steps.single.args;
      final blob = args['blob'] as Map<String, dynamic>;
      final asset = args['asset'] as Map<String, dynamic>;
      final rights = args['rights'] as Map<String, dynamic>;
      final expectedHash = exchange.sha256Hex(mp3);

      expect(blob['hash'], 'sha256:$expectedHash');
      expect(blob['bytes'], '${mp3.length}');
      expect(blob['mime'], 'audio/mpeg');
      expect(blob['role'], 'original');
      expect(blob['packagePath'], 'originals/$expectedHash');

      expect(asset['id'], 'asset-${entry.id}');
      expect(asset['kind'], 'audio');
      expect(asset['originalBlobHash'], 'sha256:$expectedHash');
      expect(asset['contentFingerprint'], 'sha256:$expectedHash');
      expect(asset['status'], 'ready');
      expect(asset['externalLocator'], isNull);
      expect(asset['proxyRefs'], isEmpty);

      expect(rights['id'], 'right-agent-append-${entry.id}');
      expect(rights['kind'], 'userAttestation');
      expect(rights['assetIds'], ['asset-${entry.id}']);
      expect(rights['holder'], '');
      expect(rights['statement'], agentAudioAppendRightsAttestationStatement);
      expect(rights['allowedUses'], ['edit', 'export']);
      expect(rights['verified'], isFalse);
      expect(rights['evidenceBlobHash'], isNull);
      expect(rights['providerTermsRef'], isNull);
      expect(rights['consentId'], isNull);
      expect(rights['expiresAt'], isNull);
      expect(rights['territories'], isEmpty);

      final tampered = Uint8List.fromList(mp3);
      tampered[tampered.length - 1] ^= 0xff;
      final tamperedPlan = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材 旁白.txt 到 $audioTrackId',
        document: port.current,
        sequence: 3,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: true,
          projectGeneration: session.projectGeneration,
          mediaBinEntries: session.media,
          mediaBytesByBinId: {entry.id: tampered},
          audioRightsAttested: true,
        ),
      );
      expect(tamperedPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      expect(tamperedPlan.label, contains('AUDIO_BYTES_HASH_MISMATCH'));
    });

    test('T3: refuses missing/empty bytes, unrecognized signature, and forged JSON payloads without mutating document or undoDepth', () async {
      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final unknownBytes = _makeUnknownBytes();
      final wavBytes = _makeWavBytes();
      final entryUnknown = _makeAudioEntry(
        id: 'bad-sig',
        name: '损坏音频.wav',
        bytes: unknownBytes,
      );
      final entryGood = _makeAudioEntry(
        id: 'good-wav',
        name: '背景音乐.wav',
        bytes: wavBytes,
      );
      session.putMedia(entryUnknown);
      session.putMedia(entryGood);

      final port = WorkbenchTimelineEditPort(session);
      final audioTrackId = _firstAudioTrackId(port.current);
      final beforeDoc = port.current.canonicalJson;
      final beforeUndo = session.undoDepth;

      final missingPlan = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材 背景音乐.wav 到 $audioTrackId',
        document: port.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: true,
          mediaBinEntries: session.media,
          audioRightsAttested: true,
        ),
      );
      expect(missingPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      expect(missingPlan.label, contains('AUDIO_BYTES_UNAVAILABLE'));

      final emptyPlan = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材 背景音乐.wav 到 $audioTrackId',
        document: port.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: true,
          mediaBinEntries: session.media,
          mediaBytesByBinId: {entryGood.id: Uint8List(0)},
          audioRightsAttested: true,
        ),
      );
      expect(emptyPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      expect(emptyPlan.label, contains('AUDIO_BYTES_UNAVAILABLE'));

      final badSigPlan = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材 损坏音频.wav 到 $audioTrackId',
        document: port.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: true,
          mediaBinEntries: session.media,
          mediaBytesByBinId: {entryUnknown.id: unknownBytes},
          audioRightsAttested: true,
        ),
      );
      expect(badSigPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      expect(badSigPlan.label, contains('AUDIO_MIME_UNRECOGNIZED'));

      final forgedPlan = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材 背景音乐.wav {"asset":{"id":"fake"},"blob":{"bytes":"10"},"rights":{"verified":true}}',
        document: port.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: true,
          mediaBinEntries: session.media,
          mediaBytesByBinId: {entryGood.id: wavBytes},
          audioRightsAttested: true,
        ),
      );
      expect(forgedPlan.steps.single.capabilityId, 'timeline.intent.unrecognized');
      expect(forgedPlan.label, contains('AUDIO_FORGED_PAYLOAD'));

      expect(port.current.canonicalJson, beforeDoc);
      expect(session.undoDepth, beforeUndo);
    });

    test('T4: appends strictly at target audio track tail (not playhead) and refuses playhead requests', () async {
      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final wav = _makeWavBytes();
      final entry = _makeAudioEntry(
        id: 'tail-bgm',
        name: '尾奏.wav',
        bytes: wav,
        durationUs: 2000000,
      );
      session.putMedia(entry);
      session.scrubTo(500000);

      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);
      final audioTrackId = _firstAudioTrackId(port.current);
      final tailBefore = _trackTail(port.current, audioTrackId);

      final ctx = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        projectGeneration: session.projectGeneration,
        mediaBinEntries: session.media,
        mediaBytesByBinId: {entry.id: wav},
        originalMediaByteReader: ({
          required String draftId,
          required String mediaBinId,
          required String sourceHash,
          required String uri,
        }) async => wav,
        audioRightsAttested: true,
      );

      final playheadRefusal = buildAgentTimelinePlanFromIntent(
        prompt: '追加音频素材 尾奏.wav 到播放头',
        document: port.current,
        playhead: Q.of(1, 2),
        hostContext: ctx,
      );
      expect(playheadRefusal.steps.single.capabilityId, 'timeline.intent.unrecognized');
      expect(playheadRefusal.label, contains('AUDIO_APPEND_TAIL_ONLY'));

      final prepared = await prepareAgentAudioAppendPlan(
        prompt: '追加音频素材 尾奏.wav 到 $audioTrackId',
        document: port.current,
        sequence: 10,
        playhead: Q.of(1, 2),
        hostContext: ctx,
      );
      expect(prepared.binding, isNotNull);
      expect(prepared.binding!.appendStart, tailBefore);

      final preview = await harness.previewTimelinePlan(prepared.plan);
      expect(preview.ok, isTrue, reason: preview.error?.message);

      final approvalErr = await verifyAgentAudioAppendHostApproval(
        plan: prepared.plan,
        hostContext: ctx,
        audioAppendBinding: prepared.binding,
      );
      expect(approvalErr, isNull);

      final token = harness.approveTimelinePlan(prepared.plan.planId);
      final applied = await harness.applyTimelinePlan(prepared.plan, approvalToken: token);
      expect(applied.ok, isTrue, reason: applied.error?.message);

      final afterTracks = (port.current.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
      final audioTrack = afterTracks.singleWhere((t) => t['id'] == audioTrackId);
      final addedClip = (audioTrack['items'] as List).cast<Map>().last;
      expect(Q.fromJson(addedClip['timelineRange']['start']), tailBefore);
      expect(addedClip['linkGroupId'], isNull);
    });

    test('T5: apply adds exactly 1 undo step; single undo restores document; redo restores applied result', () async {
      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final wav = _makeWavBytes();
      final entry = _makeAudioEntry(
        id: 'undo-bgm',
        name: '撤销测试.wav',
        bytes: wav,
        durationUs: 2000000,
      );
      session.putMedia(entry);

      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);
      final audioTrackId = _firstAudioTrackId(port.current);
      final beforeJson = jsonEncode(port.current.toJson()..remove('revision'));
      final beforeUndoDepth = session.undoDepth;

      final ctx = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        projectGeneration: session.projectGeneration,
        mediaBinEntries: session.media,
        mediaBytesByBinId: {entry.id: wav},
        audioRightsAttested: true,
      );
      final prepared = await prepareAgentAudioAppendPlan(
        prompt: '追加音频素材 撤销测试.wav 到 $audioTrackId',
        document: port.current,
        sequence: 20,
        hostContext: ctx,
      );
      final preview = await harness.previewTimelinePlan(prepared.plan);
      expect(preview.ok, isTrue, reason: preview.error?.message);
      final token = harness.approveTimelinePlan(prepared.plan.planId);
      final applied = await harness.applyTimelinePlan(prepared.plan, approvalToken: token);
      expect(applied.ok, isTrue, reason: applied.error?.message);

      final afterJson = jsonEncode(port.current.toJson()..remove('revision'));
      expect(afterJson, isNot(equals(beforeJson)));
      expect(session.undoDepth, beforeUndoDepth + 1);

      await harness.undoTimeline();
      final undoneJson = jsonEncode(port.current.toJson()..remove('revision'));
      expect(undoneJson, equals(beforeJson));

      session.redo();
      final redoneJson = jsonEncode(port.current.toJson()..remove('revision'));
      expect(redoneJson, equals(afterJson));
    });

    test('T6: approval drift (hash change, draft switch, track change, rights unattested, byte re-read tamper) refuses apply', () async {
      final session = _newSessionWithAudioTrack(draftId: 'draft-1');
      addTearDown(session.dispose);
      final wav = _makeWavBytes();
      final entry = _makeAudioEntry(
        id: 'drift-bgm',
        name: '漂移测试.wav',
        bytes: wav,
        durationUs: 2000000,
      );
      session.putMedia(entry);

      final port = WorkbenchTimelineEditPort(session);
      final audioTrackId = _firstAudioTrackId(port.current);
      final beforeDoc = port.current.canonicalJson;

      var bytesToReturn = wav;
      final baseCtx = AgentWorkbenchHostContext(
        draftId: 'draft-1',
        usesWorkbenchPort: true,
        projectGeneration: session.projectGeneration,
        mediaBinEntries: session.media,
        originalMediaByteReader: ({
          required String draftId,
          required String mediaBinId,
          required String sourceHash,
          required String uri,
        }) async => bytesToReturn,
        audioRightsAttested: true,
      );
      final prepared = await prepareAgentAudioAppendPlan(
        prompt: '追加音频素材 漂移测试.wav 到 $audioTrackId',
        document: port.current,
        sequence: 30,
        hostContext: baseCtx,
      );
      final binding = prepared.binding!;

      final errDraft = await verifyAgentAudioAppendHostApproval(
        plan: prepared.plan,
        hostContext: AgentWorkbenchHostContext(
          draftId: 'draft-2',
          usesWorkbenchPort: true,
          projectGeneration: session.projectGeneration,
          mediaBinEntries: session.media,
          originalMediaByteReader: baseCtx.originalMediaByteReader,
          audioRightsAttested: true,
        ),
        audioAppendBinding: binding,
      );
      expect(errDraft, contains('AUDIO_APPROVAL_DRIFT'));

      final errRights = await verifyAgentAudioAppendHostApproval(
        plan: prepared.plan,
        hostContext: AgentWorkbenchHostContext(
          draftId: 'draft-1',
          usesWorkbenchPort: true,
          projectGeneration: session.projectGeneration,
          mediaBinEntries: session.media,
          originalMediaByteReader: baseCtx.originalMediaByteReader,
          audioRightsAttested: false,
        ),
        audioAppendBinding: binding,
      );
      expect(errRights, contains('AUDIO_RIGHTS_UNATTESTED'));

      final mutatedPlan = TimelineEditPlan(
        planId: prepared.plan.planId,
        expectedRevision: prepared.plan.expectedRevision,
        mode: prepared.plan.mode,
        label: prepared.plan.label,
        steps: [
          TimelinePlanStep(
            stepId: prepared.plan.steps.single.stepId,
            capabilityId: prepared.plan.steps.single.capabilityId,
            args: {
              ...prepared.plan.steps.single.args,
              'targetTrackId': 'track-other-audio',
            },
          ),
        ],
      );
      final errTrack = await verifyAgentAudioAppendHostApproval(
        plan: mutatedPlan,
        hostContext: baseCtx,
        audioAppendBinding: binding,
      );
      expect(errTrack, contains('AUDIO_APPROVAL_DRIFT'));

      final wav2 = _makeWavBytes(payloadLen: 80);
      final entryChanged = _makeAudioEntry(
        id: 'drift-bgm',
        name: '漂移测试.wav',
        bytes: wav2,
        durationUs: 2000000,
      );
      final errHash = await verifyAgentAudioAppendHostApproval(
        plan: prepared.plan,
        hostContext: AgentWorkbenchHostContext(
          draftId: 'draft-1',
          usesWorkbenchPort: true,
          projectGeneration: session.projectGeneration,
          mediaBinEntries: [entryChanged],
          originalMediaByteReader: baseCtx.originalMediaByteReader,
          audioRightsAttested: true,
        ),
        audioAppendBinding: binding,
      );
      expect(errHash, contains('AUDIO_APPROVAL_DRIFT'));

      bytesToReturn = Uint8List.fromList(wav)..[wav.length - 1] ^= 0x55;
      final errReread = await verifyAgentAudioAppendHostApproval(
        plan: prepared.plan,
        hostContext: baseCtx,
        audioAppendBinding: binding,
      );
      expect(errReread, contains('AUDIO_BYTES_HASH_MISMATCH'));

      expect(port.current.canonicalJson, beforeDoc);
    });

    test('T7: refusal matrix (offline, non-audio, ambiguous, locked track, DUPLICATE_ID, external port, panel session, nested stack, Web 1s placeholder)', () async {
      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final wav = _makeWavBytes();
      final wavAlt = _makeWavBytes(payloadLen: 96);
      final audio1 = _makeAudioEntry(id: 'a1', name: '配乐一.wav', bytes: wav);
      final audio2 = _makeAudioEntry(id: 'a2', name: '配乐二.wav', bytes: wavAlt);
      final offlineEntry = _makeAudioEntry(
        id: 'a-off',
        name: '离线音乐.wav',
        bytes: wav,
        offline: true,
      );
      final videoEntry = _makeAudioEntry(
        id: 'v1',
        name: '片头视频.mp4',
        bytes: wav,
        type: MediaBinType.video,
      );
      final webPlaceholderEntry = _makeAudioEntry(
        id: 'web-1s',
        name: '网页占位.wav',
        bytes: wav,
        uri: 'blob:https://studio.local/1234',
        durationUs: 1000000,
      );
      for (final e in [audio1, audio2, offlineEntry, videoEntry, webPlaceholderEntry]) {
        session.putMedia(e);
      }

      final port = WorkbenchTimelineEditPort(session);
      final audioTrackId = _firstAudioTrackId(port.current);
      final videoTrackId = _firstVideoTrackId(port.current);
      final bytesMap = {
        audio1.id: wav,
        audio2.id: wavAlt,
        offlineEntry.id: wav,
        videoEntry.id: wav,
        webPlaceholderEntry.id: wav,
      };

      TimelineEditPlan run(
        String prompt, {
        bool usesWorkbenchPort = true,
        bool hasActivePanelSession = false,
        AgentNestedHostState? nestedState,
        bool isWebOrigin = false,
        ProjectDocument? doc,
      }) => buildAgentTimelinePlanFromIntent(
        prompt: prompt,
        document: doc ?? port.current,
        hostContext: AgentWorkbenchHostContext(
          draftId: session.boundDraftId,
          usesWorkbenchPort: usesWorkbenchPort,
          projectGeneration: session.projectGeneration,
          mediaBinEntries: session.media,
          mediaBytesByBinId: bytesMap,
          audioRightsAttested: true,
          hasActivePanelSession: hasActivePanelSession,
          nestedState: nestedState,
          isWebOrigin: isWebOrigin,
        ),
      );

      expect(run('追加音频素材 离线音乐.wav 到 $audioTrackId').label, contains('AUDIO_ASSET_OFFLINE'));
      expect(run('追加音频素材 片头视频.mp4 到 $audioTrackId').label, contains('AUDIO_ASSET_KIND_INVALID'));
      final amb = run('追加音频素材 配乐 到 $audioTrackId');
      expect(amb.label, contains('AUDIO_ASSET_AMBIGUOUS'));
      expect(amb.label, contains('配乐一.wav'));
      expect(amb.label, contains('配乐二.wav'));
      expect(run('追加音频素材 配乐一.wav 到 $audioTrackId', usesWorkbenchPort: false).label, contains('WORKBENCH_PORT_REQUIRED'));
      expect(run('追加音频素材 配乐一.wav 到 $audioTrackId', hasActivePanelSession: true).label, contains('PANEL_SESSION_ACTIVE'));
      final nested = AgentNestedHostState(
        draftId: session.boundDraftId,
        layers: const [
          AgentNestedLayerSnapshot(
            nestClipId: 'nest-1',
            pinnedVersion: '1',
            sequenceId: 'seq-sub',
          ),
        ],
        durationChanged: false,
        editedChildSequence: const {'id': 'seq-sub'},
        contentHash: 'hash-sub',
      );
      expect(run('追加音频素材 配乐一.wav 到 $audioTrackId', nestedState: nested).label, contains('NESTED_SEQUENCE_ACTIVE'));
      expect(run('追加音频素材 网页占位.wav 到 $audioTrackId', isWebOrigin: true).label, contains('AUDIO_DURATION_UNVERIFIED'));
      expect(run('追加音频素材 配乐一.wav 到 $videoTrackId').label, contains('TRACK_KIND_MISMATCH'));
      final lockedJson = port.current.toJson();
      final audioTrackMap = (lockedJson['sequences'][0]['tracks'] as List)
          .cast<Map>()
          .firstWhere((t) => t['id'] == audioTrackId);
      audioTrackMap['locked'] = true;
      final lockedDoc = ProjectDocument.fromJson(lockedJson);
      expect(run('追加音频素材 配乐一.wav 到 $audioTrackId', doc: lockedDoc).label, contains('FIELD_LOCKED'));
      final dupJson = port.current.toJson();
      (dupJson['rightsRecords'] as List).add({
        'id': 'right-existing',
        'kind': 'userAttestation',
        'assetIds': ['asset-${audio1.id}'],
        'holder': '',
        'statement': 'existing',
        'evidenceBlobHash': null,
        'providerTermsRef': null,
        'allowedUses': const <String>[],
        'territories': const <String>[],
        'expiresAt': null,
        'consentId': null,
        'verified': false,
      });
      (dupJson['assets'] as List).add({
        'id': 'asset-${audio1.id}',
        'version': '1',
        'name': audio1.name,
        'kind': 'audio',
        'originalBlobHash': null,
        'externalLocator': null,
        'streams': const [],
        'proxyRefs': const [],
        'rightsId': 'right-existing',
        'contentFingerprint': 'sha256:${audio1.source.sourceHash}',
        'status': 'missing',
      });
      final dupDoc = ProjectDocument.fromJson(dupJson);
      expect(run('追加音频素材 配乐一.wav 到 $audioTrackId', doc: dupDoc).label, contains('DUPLICATE_ID'));
    });

    test('T8: capability display state classifies timeline.audio.appendAsset as conversationWired, explicitSourceCrop as closed, appendVideo as exempt', () async {
      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);

      final queryPlan = buildAgentTimelinePlanFromIntent(
        prompt: '查看所有能力列表',
        document: port.current,
      );
      final res = await harness.previewTimelinePlan(queryPlan);
      expect(res.ok, isTrue);
      final caps = (res.steps.first.data!['capabilities'] as List)
          .cast<Map<String, Object?>>();
      AgentCapabilityDisplayState stateOf(String id) =>
          classifyAgentTimelineCapability(
            caps.firstWhere((c) => c['capabilityId'] == id),
          );

      expect(stateOf('timeline.audio.appendAsset'), AgentCapabilityDisplayState.conversationWired);
      expect(stateOf('timeline.audio.appendAsset').label, '已接对话');
      expect(stateOf('timeline.caption.explicitSourceCrop'), AgentCapabilityDisplayState.closed);
      expect(stateOf('timeline.asset.appendVideo'), AgentCapabilityDisplayState.exempt);
    });

    testWidgets('T9: approval card renders inline rights attestation (>=48x48dp), blocks confirm until attested, zero overflow at 390x844 & 1280x800, zero modal dialogs', (tester) async {
      final session = _newSessionWithAudioTrack();
      addTearDown(session.dispose);
      final wav = _makeWavBytes();
      final entry = _makeAudioEntry(
        id: 'ui-bgm',
        name: '工作台配乐.wav',
        bytes: wav,
        durationUs: 2000000,
      );
      session.putMedia(entry);
      final port = WorkbenchTimelineEditPort(session);
      final harness = createWorkbenchAgentHarness(port: port);
      final audioTrackId = _firstAudioTrackId(port.current);

      final ctx = AgentWorkbenchHostContext(
        draftId: session.boundDraftId,
        usesWorkbenchPort: true,
        projectGeneration: session.projectGeneration,
        mediaBinEntries: session.media,
        mediaBytesByBinId: {entry.id: wav},
        audioRightsAttested: true,
      );
      final prepared = await prepareAgentAudioAppendPlan(
        prompt: '追加音频素材 工作台配乐.wav 到 $audioTrackId',
        document: port.current,
        sequence: 90,
        hostContext: ctx,
      );
      final preview = await harness.previewTimelinePlan(prepared.plan);
      expect(preview.ok, isTrue);

      for (final size in [const Size(390, 844), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var confirmedCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: AgentTimelinePlanApprovalCard(
                  key: ValueKey(size),
                  plan: prepared.plan,
                  result: preview,
                  audioAppendBinding: prepared.binding,
                  onConfirm: () => confirmedCount++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byKey(const Key('agent-audio-append-summary')), findsOneWidget);
        expect(find.byKey(const Key('agent-audio-rights-attestation')), findsOneWidget);
        expect(find.textContaining(agentAudioAppendRightsAttestationStatement), findsOneWidget);

        final attestationBox = tester.getSize(find.byKey(const Key('agent-audio-rights-attestation')));
        expect(attestationBox.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(attestationBox.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        final confirmBtnBefore = tester.widget<FilledButton>(
          find.byKey(const Key('agent-diff-confirm')),
        );
        expect(confirmBtnBefore.onPressed, isNull);

        await tester.tap(find.byKey(const Key('agent-audio-rights-attestation')));
        await tester.pumpAndSettle();

        final confirmBtnAfter = tester.widget<FilledButton>(
          find.byKey(const Key('agent-diff-confirm')),
        );
        expect(confirmBtnAfter.onPressed, isNotNull);

        await tester.tap(find.byKey(const Key('agent-diff-confirm')));
        await tester.pumpAndSettle();
        expect(confirmedCount, 1);
      }
    });
  });
}
