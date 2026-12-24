import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

const _maskBlobHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _maskBlob1 = <String, Object?>{
  'hash': _maskBlobHash,
  'bytes': '256',
  'mime': 'image/png',
  'packagePath': 'assets/mask-a.png',
  'role': 'mask',
};

ProjectDocument _seedDoc(Namespace ns, String projectId) {
  final raw =
      jsonDecode(
            (File('fixtures/project/local-video.json').existsSync()
                    ? File('fixtures/project/local-video.json')
                    : File('../../fixtures/project/local-video.json'))
                .readAsStringSync(),
          )
          as Map<String, dynamic>;
  raw['namespace'] = ns.toJson();
  raw['projectId'] = projectId;
  raw['revision'] = '0';
  final videoBlobHash = (raw['blobs'] as List).first['hash'] as String;
  (raw['fontRefs'] as List).add({
    'id': 'font-1',
    'family': 'DejaVu Sans',
    'style': 'Regular',
    'hash': videoBlobHash,
    'licenseRef': null,
    'embedAllowed': true,
    'fallbackFamilies': <String>[],
  });
  return ProjectDocument.fromJson(raw);
}

dynamic _stripVolatile(dynamic node) {
  if (node is Map) {
    final out = <String, dynamic>{};
    for (final entry in node.entries) {
      if (entry.key == 'revision' || entry.key == 'version') continue;
      out[entry.key.toString()] = _stripVolatile(entry.value);
    }
    return out;
  }
  if (node is List) {
    return [for (final item in node) _stripVolatile(item)];
  }
  return node;
}

String _semanticHash(ProjectDocument p) =>
    contentHash(_stripVolatile(p.toJson()));

Map<String, Object?> _textStyleParams() => {
  'fontRef': 'font-1',
  'fontSizePx': 48.0,
  'fillRGBA': [1.0, 1.0, 1.0, 1.0],
  'strokePx': 2.0,
  'shadow': {
    'offsetX': 0.0,
    'offsetY': 2.0,
    'blurPx': 4.0,
    'rgba': [0.0, 0.0, 0.0, 0.7],
  },
  'lineHeight': 1.2,
  'letterSpacing': 0.0,
  'alignment': 'center',
  'layoutRect': [0.1, 0.8, 0.8, 0.15],
};

void main() {
  final ns = Namespace('u3-store', 'local', 'fixture');
  late Directory dir;
  late String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  var serial = 0;
  String nextCmdId() => 'u3-cmd-${serial++}';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u3_store_');
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, ns);
    repo.create(_seedDoc(ns, 'proj-u3'));
    writer = repo.acquireWriter('proj-u3', 'owner-1', expectedEpoch: 0);
  });

  tearDown(() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  /// Applies [op], asserts undo restores exact pre-edit semantic hash,
  /// and asserts redo restores exact post-edit semantic hash.
  ProjectDocument verifyRoundtrip(EditOperation op, {String? label}) {
    final before = repo.read('proj-u3')!;
    final beforeHash = _semanticHash(before);
    final cmdId = nextCmdId();
    final receipt = repo.edit(
      writer: writer,
      commandId: cmdId,
      receiptKey: cmdId,
      expectedRevision: before.revision,
      operation: op,
    );
    expect(
      receipt.disposition,
      'applied',
      reason: 'Expected applied for ${label ?? op.runtimeType}',
    );
    final after = repo.read('proj-u3')!;
    final afterHash = _semanticHash(after);
    expect(
      afterHash,
      isNot(equals(beforeHash)),
      reason: 'Expected state change for ${label ?? op.runtimeType}',
    );

    final undoId = nextCmdId();
    repo.undoCommand(
      writer: writer,
      commandId: undoId,
      receiptKey: undoId,
      expectedRevision: after.revision,
      targetCommandId: cmdId,
    );
    final undone = repo.read('proj-u3')!;
    expect(
      _semanticHash(undone),
      equals(beforeHash),
      reason: 'Undo parity failed for ${label ?? op.runtimeType}',
    );

    final redoId = nextCmdId();
    repo.redoCommand(
      writer: writer,
      commandId: redoId,
      receiptKey: redoId,
      expectedRevision: undone.revision,
      undoCommandId: undoId,
    );
    final redone = repo.read('proj-u3')!;
    expect(
      _semanticHash(redone),
      equals(afterHash),
      reason: 'Redo parity failed for ${label ?? op.runtimeType}',
    );
    return redone;
  }

  group('U3 C2: M-1..M-5 persistent SQLite undo/redo roundtrip', () {
    test('SetClipMask, SetClipMaskTransform, Keyframes, SetEffectEnabled, RemoveClipMask roundtrip', () {
      final clipId =
          repo.read('proj-u3')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
              as String;
      final fpsJson = repo.read('proj-u3')!.toJson()['sequences'][0]['frameRate'];
      final fps = FrameRate(fpsJson['n'] as int, fpsJson['d'] as int);
      final frame1 = fps.frameTime(BigInt.one);

      // M-1: SetClipMask
      var doc = verifyRoundtrip(
        SetClipMask(clipId, blobHash: _maskBlobHash, blob: _maskBlob1, invert: true),
        label: 'M-1 SetClipMask',
      );
      final maskEffectId = (doc.toJson()['effects'] as List).single['id'] as String;

      // M-2: SetClipMaskTransform
      verifyRoundtrip(
        SetClipMaskTransform(clipId, const [1.5, 0.0, 0.0, 1.5, 16.0, 8.0]),
        label: 'M-2 SetClipMaskTransform',
      );

      // M-3: SetClipMaskTransformKeyframe & RemoveClipMaskTransformKeyframe
      verifyRoundtrip(
        SetClipMaskTransformKeyframe(
          clipId,
          frame1,
          const [2.0, 0.0, 0.0, 2.0, 24.0, 12.0],
          interpolation: 'linear',
        ),
        label: 'M-3 SetClipMaskTransformKeyframe',
      );
      verifyRoundtrip(
        RemoveClipMaskTransformKeyframe(clipId, frame1),
        label: 'M-3 RemoveClipMaskTransformKeyframe',
      );

      // M-5: SetEffectEnabled
      verifyRoundtrip(
        SetEffectEnabled(effectId: maskEffectId, enabled: false),
        label: 'M-5 SetEffectEnabled',
      );

      // M-1: RemoveClipMask
      verifyRoundtrip(
        RemoveClipMask(clipId),
        label: 'M-1 RemoveClipMask',
      );
    });

    test('M-4 SetCaptionStyle & RemoveCaptionStyle roundtrip', () {
      verifyRoundtrip(
        SetCaptions(
          CaptionStore([
            CaptionCue('cap1', TimeRange(Q.of(0), Q.of(1)), 'Hello U3'),
          ]),
        ),
        label: 'SetCaptions',
      );
      verifyRoundtrip(
        SetCaptionStyle(captionId: 'cap1', parameters: _textStyleParams()),
        label: 'M-4 SetCaptionStyle',
      );
      verifyRoundtrip(
        const RemoveCaptionStyle(captionId: 'cap1'),
        label: 'M-4 RemoveCaptionStyle',
      );
    });

    test('CompoundEditOperation combining M-1..M-5 rolls back in 1 step', () {
      final clipId =
          repo.read('proj-u3')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
              as String;
      // Seed caption first
      final seedCmd = nextCmdId();
      repo.edit(
        writer: writer,
        commandId: seedCmd,
        receiptKey: seedCmd,
        expectedRevision: repo.read('proj-u3')!.revision,
        operation: SetCaptions(
          CaptionStore([
            CaptionCue('cap1', TimeRange(Q.of(0), Q.of(1)), 'Panel Cap'),
          ]),
        ),
      );
      final beforeDepth = repo.commandHistory('proj-u3').undoDepth;
      verifyRoundtrip(
        CompoundEditOperation(
          [
            SetClipMask(clipId, blobHash: _maskBlobHash, blob: _maskBlob1),
            SetClipMaskTransform(clipId, const [1.25, 0, 0, 1.25, 4, 4]),
            SetClipMaskTransformKeyframe(
              clipId,
              Q.of(0),
              const [1.25, 0, 0, 1.25, 4, 4],
            ),
            SetCaptionStyle(captionId: 'cap1', parameters: _textStyleParams()),
            const RenameProject('U3 Compound Panel'),
          ],
          label: 'U3 Mask + Caption Panel Apply',
        ),
        label: 'U3 CompoundEditOperation (M-1..M-5)',
      );
      expect(repo.commandHistory('proj-u3').undoDepth, beforeDepth + 1);
    });
  });

  group('U3 C1: Core EditOperation roundtrip coverage matrix', () {
    test('timeline, track, opacity, transform, raster, transition, LUT, audio, caption & marker ops roundtrip', () {
      final initial = repo.read('proj-u3')!;
      final seqId = initial.toJson()['sequences'][0]['id'] as String;
      final trackId = initial.toJson()['sequences'][0]['tracks'][0]['id'] as String;
      final clipId = initial.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

      verifyRoundtrip(const RenameProject('U3 Matrix'));
      verifyRoundtrip(SetSequenceBackgroundRgba(seqId, const [0.1, 0.2, 0.3, 1.0]));
      verifyRoundtrip(SetClipOpacity(clipId, 0.5));
      verifyRoundtrip(SetOpacityKeyframe(clipId, Q.of(0), 0.25));
      verifyRoundtrip(RemoveOpacityKeyframe(clipId, Q.of(0)));
      verifyRoundtrip(
        SetClipTransform(clipId, {
          ...identityTransform2d,
          'translateX': 10.0,
          'translateY': 5.0,
          'scaleX': 1.1,
          'scaleY': 1.1,
        }),
      );
      verifyRoundtrip(SetTransformKeyframe(clipId, Q.of(0), 'translateX', 20.0));
      verifyRoundtrip(RemoveTransformKeyframe(clipId, Q.of(0), 'translateX'));
      verifyRoundtrip(
        SetClipCrop(clipId, const {
          'left': 0.05,
          'top': 0.05,
          'right': 0.95,
          'bottom': 0.95,
        }),
      );
      verifyRoundtrip(
        SetClipColorBasic(clipId, const {
          'exposureStops': 0.2,
          'contrast': 1.1,
          'saturation': 1.05,
        }),
      );
      verifyRoundtrip(SetRasterEffectKeyframe(clipId, 'crop', Q.of(0), 'left', 0.1));
      verifyRoundtrip(RemoveRasterEffectKeyframe(clipId, 'crop', Q.of(0), 'left'));
      verifyRoundtrip(
        SetMarkers(
          MarkerStore([
            TimelineMarker(
              'm1',
              sequenceId: seqId,
              label: 'Chapter 1',
              time: Q.of(1),
            ),
          ]),
        ),
      );
      verifyRoundtrip(
        AddTrack({
          'id': 'v2',
          'sequenceId': seqId,
          'name': 'Video 2',
          'kind': 'video',
          'order': (initial.toJson()['sequences'][0]['tracks'] as List).length,
          'locked': false,
          'muted': false,
          'solo': false,
          'syncLock': true,
          'targeted': false,
          'busId': null,
          'items': <Object>[],
        }),
      );
      verifyRoundtrip(const SetTrackState('v2', locked: true));
      verifyRoundtrip(const SetTrackState('v2', locked: false));
      verifyRoundtrip(const RemoveTrack('v2'));
      verifyRoundtrip(SplitClip(clipId, Q.of(1), 'clip-right'));
      verifyRoundtrip(MoveClips({'clip-right'}, Q.of(1)));
      verifyRoundtrip(GroupClips([clipId, 'clip-right']));
      final groupId =
          (repo.read('proj-u3')!.toJson()['selectionGroups'] as List)
                  .single['id']
              as String;
      verifyRoundtrip(UngroupClips([groupId]));
      verifyRoundtrip(const DeleteClip('clip-right'));
      verifyRoundtrip(SetTrackState(trackId, locked: true));
    });
  });

  group('U3 Storage Bypass Write Guard', () {
    test('every revision increment maps 1-to-1 to a commands row including compoundEdit; bypass tamper throws HISTORY_INTEGRITY', () {
      final clipId =
          repo.read('proj-u3')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
              as String;
      final cmdId = nextCmdId();
      repo.edit(
        writer: writer,
        commandId: cmdId,
        receiptKey: cmdId,
        expectedRevision: repo.read('proj-u3')!.revision,
        operation: CompoundEditOperation(
          [
            SetClipOpacity(clipId, 0.8),
            const RenameProject('Guarded Compound'),
          ],
          label: 'Guard Check',
        ),
      );

      final cursor = repo.commandHistory('proj-u3');
      expect(cursor.undoDepth, 1);
      expect(repo.listCommands('proj-u3').single['kind'], 'compoundEdit');

      // Direct SQLite bypass tamper: mutate payload_json without matching input_hash
      repo.close();
      final rawDb = sqlite3.open(dbPath);
      try {
        rawDb.execute(
          "UPDATE commands SET payload_json = '{\"kind\":\"renameProject\",\"title\":\"bypass\"}' WHERE id = ?",
          [cmdId],
        );
      } finally {
        rawDb.dispose();
      }

      repo = DocumentRepository.open(dbPath, ns);
      expect(
        () => repo.commandHistory('proj-u3'),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'HISTORY_INTEGRITY',
          ),
        ),
      );
    });
  });
}
