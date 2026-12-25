import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/draft_bound_project_port.dart';
import 'package:studio_editor_ui/workbench_history_facade.dart';

File _resolveFixture() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('local-video.json fixture not found');
}

Map<String, dynamic> _loadSeedJson({bool lockAudioTrack = false}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  final videoClip =
      ((tracks.first as Map<String, dynamic>)['items'] as List).first
          as Map<String, dynamic>;
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final streams = asset['streams'] as List;
  final audioStreamId = '${asset['id']}:stream-1';
  streams.add({
    'channelLayout': 'stereo',
    'channels': 2,
    'codec': 'aac',
    'color': null,
    'duration': {'d': 1, 'n': '3'},
    'height': null,
    'id': audioStreamId,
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
  });
  final audioSource = Map<String, dynamic>.from(videoClip['source'] as Map)
    ..['streamId'] = audioStreamId;
  final audioClip = Map<String, dynamic>.from(videoClip)
    ..['id'] = 'clip-aud-1'
    ..['trackId'] = 't-aud-1'
    ..['name'] = 'voice.wav'
    ..['source'] = audioSource
    ..['effectIds'] = <Object>[];

  tracks.add({
    'id': 't-aud-1',
    'sequenceId': seq['id'],
    'name': 'Audio 1',
    'kind': 'audio',
    'order': tracks.length,
    'locked': lockAudioTrack,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'targeted': true,
    'busId': seq['masterBusId'],
    'items': <Object>[audioClip],
  });
  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });
  raw['captions'] = [
    doc.CaptionCue(
      'c-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '手改保留字幕',
      manualFields: const <String>{'text', 'timing'},
    ).toProjectJson('t-cap-1'),
  ];
  return Map<String, dynamic>.from(doc.ProjectDocument.fromJson(raw).toJson());
}

bool _audioTrackSyncLock(doc.ProjectDocument project) {
  final seq = (project.toJson()['sequences'] as List).first as Map;
  final tracks = seq['tracks'] as List;
  final audio = tracks.firstWhere((t) => (t as Map)['id'] == 't-aud-1') as Map;
  return audio['syncLock'] as bool;
}

({
  DraftBoundProjectPort port,
  MemoryPortHistoryFacade facade,
  int Function() writeCount,
}) _bindDraft({bool lockAudioTrack = false}) {
  var stored = _loadSeedJson(lockAudioTrack: lockAudioTrack);
  var writes = 0;
  final draft = CreationDraft(
    id: 'draft-u8b-wire2',
    title: 'U8b-wire-2 草稿',
    kind: CreationDraftKind.video,
    updatedAt: DateTime.utc(2026, 12, 25),
    project: stored,
  );
  final port = DraftBoundProjectPort.bind(
    draft: draft,
    readProject: () => stored,
    writeProject: (next) {
      writes++;
      stored = next;
    },
  );
  return (
    port: port,
    facade: MemoryPortHistoryFacade(port),
    writeCount: () => writes,
  );
}

void main() {
  group(
    'Slice U8b-wire-2: DraftBoundProjectPort + MemoryPortHistoryFacade previewEditSessionStep',
    () {
      test(
        'T1: 50 continuous lightweight previewEditStep calls (audio SetClipGain) cause 0 draft writes and 1 write on Apply',
        () async {
          final env = _bindDraft();
          const clipId = 'clip-aud-1';
          final initialSyncLock = _audioTrackSyncLock(env.port.current);
          expect(initialSyncLock, isFalse);

          env.facade.beginPanelSession(label: '音频增益连续滑杆');
          for (var i = 1; i <= 50; i++) {
            final gainDb = -12.0 + (i % 15) * 1.0;
            env.facade.previewEditStep(doc.SetClipGain(clipId, gainDb));
          }
          expect(env.facade.activePanelSessionOpCount, 50);
          expect(env.facade.activePanelSessionHasChanges, isTrue);
          expect(env.writeCount(), 0);

          final previewA = env.facade.editSessionPreview;
          final previewB = env.facade.editSessionPreview;
          expect(identical(previewA, previewB), isTrue);
          expect(_audioTrackSyncLock(previewA), initialSyncLock);

          final committed = await env.facade.applyPanelSession();
          expect(committed, isTrue);
          expect(env.writeCount(), 1);
          expect(env.facade.undoDepth, 1);
          expect(_audioTrackSyncLock(env.port.current), initialSyncLock);
        },
      );

      test(
        'T2: cancelPanelSession & net no-op applyPanelSession cause 0 draft writes and preserve redo stack',
        () async {
          final env = _bindDraft();
          const clipId = 'clip-aud-1';

          // Establish explicit baseline gain (-3 dB) and seed a redo entry.
          final afterSeed = await env.port.edit(
            const doc.SetClipGain(clipId, -3.0),
            expectedRevision: env.port.current.revision,
          );
          final afterEdit2 = await env.port.edit(
            const doc.SetClipGain(clipId, -6.0),
            expectedRevision: afterSeed.revision,
          );
          await env.port.undo(expectedRevision: afterEdit2.revision);
          final writesBefore = env.writeCount();
          expect(env.facade.canRedo, isTrue);

          // Cancel after continuous steps: 0 writes, redo intact.
          env.facade.beginPanelSession(label: '取消调参');
          for (var i = 1; i <= 10; i++) {
            env.port.previewEditSessionStep(
              doc.SetClipGain(clipId, -10.0 + i * 0.5),
            );
          }
          env.facade.cancelPanelSession();
          expect(env.writeCount(), writesBefore);
          expect(env.facade.canRedo, isTrue);
          expect(env.facade.redoDepth, 1);

          // Net no-op (-3.0 -> -9.0 -> -3.0): 0 writes, redo intact.
          env.facade.beginPanelSession(label: '净无变更');
          env.facade.previewEditStep(const doc.SetClipGain(clipId, -9.0));
          env.facade.previewEditStep(const doc.SetClipGain(clipId, -3.0));
          expect(env.facade.activePanelSessionHasChanges, isFalse);
          final committed = await env.facade.applyPanelSession();
          expect(committed, isFalse);
          expect(env.writeCount(), writesBefore);
          expect(env.facade.canRedo, isTrue);
        },
      );

      test(
        'T3: locked audio track FIELD_LOCKED & ASR MANUAL_FIELD_LOCKED reject atomically with 0 draft writes and unchanged syncLock',
        () {
          // 1. ASR overwrite rejected with MANUAL_FIELD_LOCKED, preserving prior valid preview.
          final unlocked = _bindDraft(lockAudioTrack: false);
          unlocked.facade.beginPanelSession(label: '手改字幕守卫');
          unlocked.facade.previewEditStep(
            const doc.SetClipGain('clip-aud-1', -4.0),
          );
          final validHash = doc.documentContentHashWithoutClocks(
            unlocked.facade.editSessionPreview,
          );

          expect(
            () => unlocked.facade.previewEditStep(
              doc.SetCaptions(
                doc.CaptionStore([
                  doc.CaptionCue(
                    'c-1',
                    doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
                    'ASR 覆盖手改',
                  ),
                ]),
                automatic: true,
              ),
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'MANUAL_FIELD_LOCKED',
              ),
            ),
          );
          expect(unlocked.writeCount(), 0);
          expect(unlocked.facade.activePanelSessionOpCount, 1);
          expect(
            doc.documentContentHashWithoutClocks(
              unlocked.facade.editSessionPreview,
            ),
            validHash,
          );

          // 2. Locked audio track rejected with FIELD_LOCKED, 0 draft writes, syncLock untouched.
          final locked = _bindDraft(lockAudioTrack: true);
          final lockedSyncLock = _audioTrackSyncLock(locked.port.current);
          expect(lockedSyncLock, isFalse);
          locked.facade.beginPanelSession(label: '锁轨音频拒绝');
          expect(
            () => locked.port.previewEditSessionStep(
              const doc.SetClipGain('clip-aud-1', -8.0),
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'FIELD_LOCKED',
              ),
            ),
          );
          expect(locked.writeCount(), 0);
          expect(locked.facade.activePanelSessionOpCount, 0);
          expect(_audioTrackSyncLock(locked.port.current), lockedSyncLock);
        },
      );

      test(
        'T4: static Web-safe and previewEditSessionStep passthrough guard on facade & draft port',
        () {
          File resolveLib(String rel) {
            for (final prefix in const [
              'lib/',
              'packages/studio_editor_ui/lib/',
            ]) {
              final f = File('$prefix$rel');
              if (f.existsSync()) return f;
            }
            throw StateError('$rel not found');
          }

          final draftSrc = resolveLib('draft_bound_project_port.dart')
              .readAsStringSync();
          final facadeSrc = resolveLib('workbench_history_facade.dart')
              .readAsStringSync();

          expect(draftSrc, contains('void previewEditSessionStep('));
          expect(facadeSrc, contains('void previewEditStep('));
          expect(facadeSrc, contains('editSessionPreview'));
          for (final src in [draftSrc, facadeSrc]) {
            expect(src, isNot(contains("import 'dart:io'")));
            expect(src, isNot(contains("import 'dart:ffi'")));
            expect(src, isNot(contains('package:flutter/material.dart')));
          }
        },
      );
    },
  );
}
