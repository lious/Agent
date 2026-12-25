import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/ai_project_writeback.dart';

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

doc.ProjectDocument _loadSeedDocument({bool lockFirstVideoTrack = false}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  if (lockFirstVideoTrack) {
    (tracks.first as Map<String, dynamic>)['locked'] = true;
  }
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
  return doc.ProjectDocument.fromJson(raw);
}

String _firstClipId(doc.ProjectDocument project) {
  final seq = (project.toJson()['sequences'] as List).first as Map;
  final track = (seq['tracks'] as List).first as Map;
  return ((track['items'] as List).first as Map)['id'] as String;
}

void main() {
  group('Slice U8b-wire: MemoryProjectCommandPort wired to PanelPreviewSession', () {
    test(
      'T1: 50 continuous lightweight previewEditSessionStep calls match sequential previewEditSession byte-for-byte',
      () {
        final seed = _loadSeedDocument();
        final clipId = _firstClipId(seed);
        final stepPort = MemoryProjectCommandPort(seed);
        final syncPort = MemoryProjectCommandPort(seed);

        stepPort.beginEditSession(label: '连续滑杆预览');
        syncPort.beginEditSession(label: '同步预览对照');

        for (var i = 1; i <= 50; i++) {
          final op = doc.SetClipOpacity(clipId, 0.2 + (i % 8) * 0.1);
          stepPort.previewEditSessionStep(op);
          syncPort.previewEditSession(op);
        }

        expect(stepPort.activeEditSessionOpCount, 50);
        expect(stepPort.activeEditSessionHasChanges, isTrue);

        final materializedA = stepPort.editSessionPreview;
        final materializedB = stepPort.editSessionPreview;
        expect(identical(materializedA, materializedB), isTrue);
        expect(
          doc.documentContentHashWithoutClocks(materializedA),
          doc.documentContentHashWithoutClocks(syncPort.editSessionPreview),
        );
      },
    );

    test(
      'T2: cancelEditSession discards preview with zero history mutation and preserves redo stack',
      () async {
        final seed = _loadSeedDocument();
        final clipId = _firstClipId(seed);
        final port = MemoryProjectCommandPort(seed);

        final edited = await port.edit(
          doc.SetClipOpacity(clipId, 0.5),
          expectedRevision: port.current.revision,
        );
        await port.undo(expectedRevision: edited.revision);
        expect(port.canRedo, isTrue);
        final beforeRev = port.current.revision;
        final beforeHash = port.current.hash;

        port.beginEditSession(label: '调参取消');
        for (var i = 1; i <= 10; i++) {
          port.previewEditSessionStep(doc.SetClipOpacity(clipId, 0.1 * i));
        }
        expect(port.hasActiveEditSession, isTrue);

        port.cancelEditSession();
        expect(port.hasActiveEditSession, isFalse);
        expect(port.current.revision, beforeRev);
        expect(port.current.hash, beforeHash);
        expect(port.canRedo, isTrue);
        expect(port.undoDepth, 0);
        expect(port.redoDepth, 1);
      },
    );

    test(
      'T3: commitEditSession commits single CompoundEditOperation (1-step Undo/Redo) and skips net no-op',
      () async {
        final seed = _loadSeedDocument();
        final clipId = _firstClipId(seed);
        final port = MemoryProjectCommandPort(seed);

        // Net no-op: adjust clip opacity from explicit 0.8 -> 0.4 -> 0.8.
        final baseWithOpacity = await port.edit(
          doc.SetClipOpacity(clipId, 0.8),
          expectedRevision: port.current.revision,
        );
        final undoBeforeNoOp = port.undoDepth;
        port.beginEditSession(label: '净无变更');
        port.previewEditSessionStep(doc.SetClipOpacity(clipId, 0.4));
        port.previewEditSessionStep(doc.SetClipOpacity(clipId, 0.8));
        expect(port.activeEditSessionHasChanges, isFalse);
        final noOpAfter = await port.commitEditSession();
        expect(noOpAfter.revision, baseWithOpacity.revision);
        expect(port.undoDepth, undoBeforeNoOp);

        // Real multi-step edit: commits as ONE undo step.
        port.beginEditSession(label: '多步不透明度');
        port.previewEditSessionStep(doc.SetClipOpacity(clipId, 0.7));
        port.previewEditSessionStep(doc.SetClipOpacity(clipId, 0.45));
        final committed = await port.commitEditSession();
        expect(committed.revision, baseWithOpacity.revision + BigInt.one);
        expect(port.undoDepth, undoBeforeNoOp + 1);

        final undone = await port.undo(expectedRevision: committed.revision);
        expect(
          doc.documentContentHashWithoutClocks(undone),
          doc.documentContentHashWithoutClocks(baseWithOpacity),
        );
        final redone = await port.redo(expectedRevision: undone.revision);
        expect(
          doc.documentContentHashWithoutClocks(redone),
          doc.documentContentHashWithoutClocks(committed),
        );
      },
    );

    test(
      'T4: previewEditSessionStep immediately rejects locked track FIELD_LOCKED & ASR MANUAL_FIELD_LOCKED atomically',
      () {
        // 1. ASR overwrite of manualFields rejected immediately with MANUAL_FIELD_LOCKED.
        final unlockedSeed = _loadSeedDocument(lockFirstVideoTrack: false);
        final clipId = _firstClipId(unlockedSeed);
        final port = MemoryProjectCommandPort(unlockedSeed);
        port.beginEditSession(label: '字幕手改保护');
        port.previewEditSessionStep(doc.SetClipOpacity(clipId, 0.6));
        final validHashBeforeFail = doc.documentContentHashWithoutClocks(
          port.editSessionPreview,
        );

        expect(
          () => port.previewEditSessionStep(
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
        expect(port.activeEditSessionOpCount, 1);
        expect(
          doc.documentContentHashWithoutClocks(port.editSessionPreview),
          validHashBeforeFail,
        );

        // 2. Locked track rejected immediately with FIELD_LOCKED.
        final lockedSeed = _loadSeedDocument(lockFirstVideoTrack: true);
        final lockedClipId = _firstClipId(lockedSeed);
        final lockedPort = MemoryProjectCommandPort(lockedSeed);
        lockedPort.beginEditSession(label: '锁轨拒绝');
        expect(
          () => lockedPort.previewEditSessionStep(
            doc.SetClipOpacity(lockedClipId, 0.3),
          ),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'FIELD_LOCKED'),
          ),
        );
        expect(lockedPort.activeEditSessionOpCount, 0);
      },
    );

    test(
      'T5: session lifecycle errors and static Web-safe PanelPreviewSession wiring guard',
      () {
        final port = MemoryProjectCommandPort(_loadSeedDocument());
        final clipId = _firstClipId(port.current);

        expect(
          () => port.previewEditSessionStep(doc.SetClipOpacity(clipId, 0.5)),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'EDIT_SESSION_NOT_ACTIVE',
            ),
          ),
        );

        port.beginEditSession(label: '活跃会话');
        expect(
          () => port.beginEditSession(label: '重入'),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'EDIT_SESSION_IN_PROGRESS',
            ),
          ),
        );

        File resolveWritebackFile() {
          for (final p in const [
            'lib/ai_project_writeback.dart',
            'packages/studio_editor_ui/lib/ai_project_writeback.dart',
          ]) {
            final f = File(p);
            if (f.existsSync()) return f;
          }
          throw StateError('ai_project_writeback.dart not found');
        }

        final src = resolveWritebackFile().readAsStringSync();
        expect(src, contains('PanelPreviewSession.open'));
        expect(src, contains('previewEditSessionStep'));
        expect(src, isNot(contains("import 'dart:io'")));
        expect(src, isNot(contains("import 'dart:ffi'")));
        expect(src, isNot(contains('package:flutter/material.dart')));
      },
    );
  });
}
