import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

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

ProjectDocument _fixture() => ProjectDocument.fromJson(
  jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>,
);

String _firstClipId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

String _firstTrackId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['id'] as String;

ProjectDocument _apply(ProjectDocument before, EditOperation op) {
  final versions = <String, BigInt>{};
  void collect(dynamic node) {
    if (node is Map) {
      if (node['id'] is String && node['version'] is String) {
        final v = BigInt.tryParse(node['version'] as String);
        if (v != null && v > (versions[node['id']] ?? BigInt.zero)) {
          versions[node['id'] as String] = v;
        }
      }
      for (final child in node.values) {
        collect(child);
      }
    } else if (node is List) {
      for (final child in node) {
        collect(child);
      }
    }
  }

  collect(before.toJson());
  final allocated = <String, String>{};
  var serial = 0;
  return applyEdit(
    before,
    op,
    nextVersion: (id) => allocated.putIfAbsent(
      id,
      () => ((versions[id] ?? BigInt.zero) + BigInt.one).toString(),
    ),
    newId: () => 'u1-id-${serial++}',
  );
}

Matcher _code(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void main() {
  group('U1 CompoundEditOperation (studio_document)', () {
    test('serializes with compoundEdit kind, transactionVersion 1, label, and flat steps', () {
      final op = CompoundEditOperation(
        [
          const RenameProject('Panel Commit'),
          SetSequenceBackgroundRgba('seq-1', const [0.1, 0.2, 0.3, 1.0]),
        ],
        label: 'Inspector Batch',
      );
      final json = op.toJson();
      expect(json['kind'], 'compoundEdit');
      expect(json['transactionVersion'], 1);
      expect(json['label'], 'Inspector Batch');
      final steps = json['steps'] as List;
      expect(steps.length, 2);
      expect((steps[0] as Map)['kind'], 'renameProject');
      expect((steps[1] as Map)['kind'], 'setSequenceBackgroundRgba');
    });

    test('applies multiple heterogeneous operations sequentially', () {
      final before = _fixture();
      final clipId = _firstClipId(before);
      final op = CompoundEditOperation(
        [
          SplitClip(clipId, Q.of(1), 'clip-right'),
          SetClipOpacity(clipId, 0.5),
          SetClipOpacity('clip-right', 0.8),
          const RenameProject('After Compound'),
        ],
        label: 'Split & Opacity',
      );
      final after = _apply(before, op);
      expect(after.title, 'After Compound');
      final items =
          after.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      expect(items.length, 2);
      expect(items[0]['id'], clipId);
      expect(items[1]['id'], 'clip-right');
      // Original immutable document untouched.
      expect(before.title, _fixture().title);
      expect(
        (before.toJson()['sequences'][0]['tracks'][0]['items'] as List).length,
        1,
      );
    });

    test('fails atomically when any child step fails and propagates error code', () {
      final before = _fixture();
      final clipId = _firstClipId(before);
      final op = CompoundEditOperation(
        [
          const RenameProject('Should Not Leak'),
          SetClipOpacity(clipId, 0.4),
          SplitClip(clipId, Q.of(0), 'bad-boundary'), // SPLIT_BOUNDARY
          const RenameProject('Never Reached'),
        ],
        label: 'Failing Batch',
      );
      expect(() => _apply(before, op), _code('SPLIT_BOUNDARY'));
      expect(before.hash, _fixture().hash);
    });

    test('preserves track admission redlines: disallowed AddTrack fails closed FEATURE_NOT_IMPLEMENTED and locked track refuses FIELD_LOCKED', () {
      final before = _fixture();
      final trackId = _firstTrackId(before);
      final badAddTrack = CompoundEditOperation([
        const RenameProject('Before Bad Track'),
        AddTrack({
          'id': 'extra-caption-track',
          'kind': 'caption',
          'locked': false,
          'muted': false,
          'solo': false,
          'syncLock': false,
          'items': const [],
        }),
      ]);
      expect(() => _apply(before, badAddTrack), _code('FEATURE_NOT_IMPLEMENTED'));

      final lockedBefore = _apply(before, SetTrackState(trackId, locked: true));
      final lockedMute = CompoundEditOperation([
        const RenameProject('Before Locked Visual Mute'),
        SetVisualTrackMuteSolo(trackId, muted: true, solo: false),
      ]);
      expect(() => _apply(lockedBefore, lockedMute), _code('FIELD_LOCKED'));
    });

    test('enforces SetCaptions(automatic: true) MANUAL_FIELD_LOCKED inside compound', () {
      final before = _fixture();
      final manualCue = CaptionCue(
        'cue-1',
        TimeRange(Q.of(0), Q.of(1)),
        'Hand edited',
        manualFields: const {'text'},
      );
      final seeded = _apply(before, SetCaptions(CaptionStore([manualCue])));
      final autoOverwrite = CaptionCue(
        'cue-1',
        TimeRange(Q.of(0), Q.of(1)),
        'ASR overwrite',
      );
      final op = CompoundEditOperation([
        const RenameProject('Before Auto Caption'),
        SetCaptions(CaptionStore([autoOverwrite]), automatic: true),
      ]);
      expect(() => _apply(seeded, op), _code('MANUAL_FIELD_LOCKED'));
    });

    test('empty compound edit and net no-op compound edit return unchanged document', () {
      final before = _fixture();
      final emptyAfter = _apply(before, CompoundEditOperation(const []));
      expect(emptyAfter.canonicalJson, before.canonicalJson);

      final noopAfter = _apply(
        before,
        CompoundEditOperation([
          const RenameProject('Temp'),
          RenameProject(before.title),
        ]),
      );
      expect(noopAfter.canonicalJson, before.canonicalJson);
    });

    test('flattens nested CompoundEditOperation cleanly', () {
      final before = _fixture();
      final inner = CompoundEditOperation([
        const RenameProject('Inner'),
        SetSequenceBackgroundRgba(before.toJson()['rootSequenceId'] as String, const [0.2, 0.3, 0.4, 1.0]),
      ], label: 'inner');
      final outer = CompoundEditOperation([
        inner,
        const RenameProject('Outer'),
      ], label: 'outer');
      expect(outer.operations.length, 3);
      expect((outer.toJson()['steps'] as List).length, 3);
      final after = _apply(before, outer);
      expect(after.title, 'Outer');
      expect(after.toJson()['sequences'][0]['backgroundRGBA'], const [0.2, 0.3, 0.4, 1.0]);
    });
  });
}
