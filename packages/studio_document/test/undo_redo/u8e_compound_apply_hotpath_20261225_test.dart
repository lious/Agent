// U8e: CompoundEditOperation B-3 hotpath (exclusive working tree + path copy
// + incremental local admission fast path) TDD suite.
import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/src/document_internal.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

File _fixture(String name) {
  for (final p in ['fixtures/project/$name', '../../fixtures/project/$name']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('missing fixture $name');
}

ProjectDocument _seedDoc() {
  final raw =
      jsonDecode(_fixture('local-video.json').readAsStringSync())
          as Map<String, dynamic>;
  raw['namespace'] = Namespace('u8e-doc', 'local', 'fixture').toJson();
  raw['projectId'] = 'proj-u8e-doc';
  raw['revision'] = '0';
  return ProjectDocument.fromJson(raw);
}

String _firstVideoClipId(ProjectDocument doc) {
  final tracks = doc.toJson()['sequences'][0]['tracks'] as List;
  for (final t in tracks) {
    if (t['kind'] == 'video') {
      for (final c in t['items'] as List) {
        if (c['source'] != null) return c['id'] as String;
      }
    }
  }
  throw StateError('no video clip in fixture');
}

List<EditOperation> _panelOps(String clipId, int steps) => [
  for (var i = 0; i < steps; i++)
    SetClipOpacity(clipId, 0.25 + (i % 10) * 0.05 + i * 0.001),
];

ProjectDocument _sequentialReference(
  ProjectDocument before,
  List<EditOperation> ops,
) {
  var v = 1;
  var id = 1;
  var current = before;
  for (final op in ops) {
    current = applyEdit(
      current,
      op,
      nextVersion: (_) => '${v++}',
      newId: () => 'id-${id++}',
    );
  }
  return current;
}

Matcher _throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

void main() {
  group('U8e Task 1: compound batch path copy & batch-owned map reuse', () {
    test('T1: 50-step SetClipOpacity compound Apply matches sequential reference byte-for-byte and uses path copy', () {
      final before = _seedDoc();
      final clipId = _firstVideoClipId(before);
      final ops = _panelOps(clipId, 50);

      final ref = _sequentialReference(before, ops);

      resetU8eHotpathDiagnostics();
      var v = 1;
      var id = 1;
      final actual = applyEdit(
        before,
        CompoundEditOperation(ops, label: 'Panel Apply'),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );

      expect(actual.canonicalJson, ref.canonicalJson);
      expect(actual.hash, ref.hash);
      expect(actual.toJson(), ref.toJson());
      expect(internalDeferredFlag[actual], isNot(true));
      expect(u8eSetOpacityPathCopies, 50);
      expect(u8eBatchOwnedMapSkips, 50);
    });

    test('T2: before.toJson() is unchanged and mutating result.toJson() does not alias document', () {
      final before = _seedDoc();
      final beforeSnapshot = jsonEncode(before.toJson());
      final clipId = _firstVideoClipId(before);
      final ops = _panelOps(clipId, 50);

      var v = 1;
      var id = 1;
      final result = applyEdit(
        before,
        CompoundEditOperation(ops, label: 'Panel Apply'),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );

      expect(jsonEncode(before.toJson()), beforeSnapshot);

      final resultJson = result.toJson();
      final resultBeforeMutation = jsonEncode(resultJson);
      (resultJson['effects'] as List).clear();
      (resultJson['sequences'] as List)[0]['name'] = 'MUTATED';
      expect(jsonEncode(result.toJson()), resultBeforeMutation);
      expect(jsonEncode(before.toJson()), beforeSnapshot);
    });

    test('T3: mid-batch failures preserve exact error codes and leave before unchanged', () {
      final before = _seedDoc();
      final beforeSnapshot = jsonEncode(before.toJson());
      final clipId = _firstVideoClipId(before);

      // OPACITY_RANGE
      expect(
        () => applyEdit(
          before,
          CompoundEditOperation([
            SetClipOpacity(clipId, 0.5),
            SetClipOpacity(clipId, 1.5),
          ]),
          nextVersion: (_) => '1',
          newId: () => 'id-1',
        ),
        _throwsCode('OPACITY_RANGE'),
      );
      expect(jsonEncode(before.toJson()), beforeSnapshot);

      // CLIP_NOT_FOUND
      expect(
        () => applyEdit(
          before,
          CompoundEditOperation([
            SetClipOpacity(clipId, 0.5),
            const SetClipOpacity('no-such-clip', 0.4),
          ]),
          nextVersion: (_) => '1',
          newId: () => 'id-1',
        ),
        _throwsCode('CLIP_NOT_FOUND'),
      );
      expect(jsonEncode(before.toJson()), beforeSnapshot);

      // FIELD_LOCKED (locked track)
      final lockedRaw = before.toJson();
      (lockedRaw['sequences'][0]['tracks'] as List)[0]['locked'] = true;
      final lockedDoc = ProjectDocument.fromJson(lockedRaw);
      final lockedSnapshot = jsonEncode(lockedDoc.toJson());
      expect(
        () => applyEdit(
          lockedDoc,
          CompoundEditOperation([SetClipOpacity(clipId, 0.5)]),
          nextVersion: (_) => '1',
          newId: () => 'id-1',
        ),
        _throwsCode('FIELD_LOCKED'),
      );
      expect(jsonEncode(lockedDoc.toJson()), lockedSnapshot);

      // ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT
      var v = 1;
      var id = 1;
      final animatedDoc = applyEdit(
        before,
        SetOpacityKeyframe(
          clipId,
          Q.of(0),
          0.4,
          interpolation: 'linear',
        ),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );
      final animatedSnapshot = jsonEncode(animatedDoc.toJson());
      expect(
        () => applyEdit(
          animatedDoc,
          CompoundEditOperation([SetClipOpacity(clipId, 0.6)]),
          nextVersion: (_) => '${v++}',
          newId: () => 'id-${id++}',
        ),
        _throwsCode('ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT'),
      );
      expect(jsonEncode(animatedDoc.toJson()), animatedSnapshot);
    });

    test('T4: net no-op compound operation returns before identically', () {
      final before = _seedDoc();
      final clipId = _firstVideoClipId(before);
      var v = 1;
      var id = 1;
      final withOpacity = applyEdit(
        before,
        SetClipOpacity(clipId, 0.5),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );

      final result = applyEdit(
        withOpacity,
        CompoundEditOperation([
          SetClipOpacity(clipId, 0.2),
          SetClipOpacity(clipId, 0.8),
          SetClipOpacity(clipId, 0.5),
        ]),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );

      expect(identical(result, withOpacity), isTrue);
    });

    test('T5: mixed operators (unregistered + SetClipOpacity) match sequential reference', () {
      final before = _seedDoc();
      final clipId = _firstVideoClipId(before);
      final ops = <EditOperation>[
        SetClipOpacity(clipId, 0.3),
        const SetMasterAudio(gainDb: -3.0, pan: 0.1, muted: false, solo: false),
        SetClipOpacity(clipId, 0.6),
        SetClipOpacity(clipId, 0.85),
      ];

      final ref = _sequentialReference(before, ops);

      var v = 1;
      var id = 1;
      final actual = applyEdit(
        before,
        CompoundEditOperation(ops, label: 'Mixed'),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );

      expect(actual.canonicalJson, ref.canonicalJson);
      expect(actual.hash, ref.hash);
    });

    test('T6: PanelPreviewSession 50-step preview, materialize, cancel, and buildApplyOperation match reference', () {
      final before = _seedDoc();
      final beforeSnapshot = jsonEncode(before.toJson());
      final clipId = _firstVideoClipId(before);
      final ops = _panelOps(clipId, 50);

      final ref = _sequentialReference(before, ops);

      final session = PanelPreviewSession.open(before);
      var v = 1;
      var id = 1;
      for (final op in ops) {
        session.previewStep(
          op,
          nextVersion: (_) => '${v++}',
          newId: () => 'id-${id++}',
        );
      }

      final materialized = session.materialize();
      expect(materialized.canonicalJson, ref.canonicalJson);
      expect(materialized.hash, ref.hash);
      expect(internalDeferredFlag[materialized], isNot(true));

      final compound = session.buildApplyOperation(label: 'Panel Apply');
      expect(compound, isNotNull);
      expect(compound!.operations.length, 50);

      final cancelled = session.cancel();
      expect(identical(cancelled, before), isTrue);
      expect(jsonEncode(before.toJson()), beforeSnapshot);
    });
  });

  group('U8e Task 2: incremental local admission fast path & fail-closed fallback', () {
    test('T7: 50-step compound Apply invokes requireLocalEditingWritable on every step (never skipped)', () {
      final before = _seedDoc();
      // Pre-verify before so we isolate the 50 compound steps.
      requireLocalEditingWritable(before);
      final clipId = _firstVideoClipId(before);
      final ops = _panelOps(clipId, 50);

      resetU8eHotpathDiagnostics();
      var v = 1;
      var id = 1;
      final result = applyEdit(
        before,
        CompoundEditOperation(ops, label: 'Panel Apply'),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );

      expect(result.hash, isNot(before.hash));
      // 1 entry check on before (already cached) + 50 per-step calls inside _setOpacity.
      expect(u8eAdmissionCalls, greaterThanOrEqualTo(50));
      expect(u8eAdmissionFastPathHits, 50);
    });

    test('T8: invalid states inside compound batch match full scan error codes identically', () {
      final base = _seedDoc();
      requireLocalEditingWritable(base);

      // 1) Non-empty modelRefs -> FEATURE_NOT_IMPLEMENTED
      final badModelRefs = base.toJson()
        ..['modelRefs'] = [
          {
            'id': 'm1',
            'kind': 'asr',
            'uri': 'model://test',
            'sha256': 'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          },
        ];
      runCompoundBatch(() {
        final deferred = ProjectDocument.fromJson(badModelRefs);
        expect(
          () => requireLocalEditingWritable(deferred),
          _throwsCode('FEATURE_NOT_IMPLEMENTED'),
        );
      });

      // 2) Unadmitted effect -> UNSUPPORTED_EDIT_TECHNIQUE
      final badEffect = base.toJson();
      (badEffect['effects'] as List).add({
        'id': 'fx-unknown',
        'version': '1',
        'owner': {'kind': 'sequence', 'id': 'sequence-main'},
        'type': 'unknown.custom.fx',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': <String, dynamic>{},
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
      });
      runCompoundBatch(() {
        final deferred = ProjectDocument.fromJson(badEffect);
        expect(
          () => requireLocalEditingWritable(deferred),
          _throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
      });

      // 3) Audio bus with effectIds -> AUDIO_EFFECT_NOT_IMPLEMENTED
      final badBus = base.toJson();
      ((badBus['audioBuses'] as List)[0] as Map)['effectIds'] = ['fx-bus'];
      runCompoundBatch(() {
        final deferred = ProjectDocument.fromJson(badBus);
        expect(
          () => requireLocalEditingWritable(deferred),
          _throwsCode('AUDIO_EFFECT_NOT_IMPLEMENTED'),
        );
      });
    });

    test('T9: mixed/unknown-footprint operators fall back fail-closed to full scan', () {
      final before = _seedDoc();
      requireLocalEditingWritable(before);
      final clipId = _firstVideoClipId(before);

      resetU8eHotpathDiagnostics();
      var v = 1;
      var id = 1;
      applyEdit(
        before,
        CompoundEditOperation([
          SetClipOpacity(clipId, 0.35),
          const SetMasterAudio(gainDb: -2.0, pan: 0, muted: false, solo: false),
          SetClipOpacity(clipId, 0.75),
        ]),
        nextVersion: (_) => '${v++}',
        newId: () => 'id-${id++}',
      );

      // SetMasterAudio has no registered footprint -> falls back to full scan.
      expect(u8eAdmissionFullScans, greaterThanOrEqualTo(1));
      // The two SetClipOpacity steps use the fast path.
      expect(u8eAdmissionFastPathHits, 2);
    });

    test('T10: requireLocalEditingWritable outside compound batch never uses fast path', () {
      final before = _seedDoc();
      resetU8eHotpathDiagnostics();
      requireLocalEditingWritable(before);
      expect(u8eAdmissionCalls, 1);
      expect(u8eAdmissionFastPathHits, 0);
      expect(u8eAdmissionFullScans, 1);
    });

    test('T11: modified studio_document lib files remain 100% Web-safe (zero dart:io/ffi/isolate)', () {
      final files = [
        'lib/src/document_internal.dart',
        'lib/studio_document.dart',
        'lib/compound_edit.dart',
        'lib/edit_algebra.dart',
        'lib/local_admission.dart',
      ];
      for (final rel in files) {
        final f = File(rel).existsSync()
            ? File(rel)
            : File('packages/studio_document/$rel');
        final src = f.readAsStringSync();
        expect(src.contains("import 'dart:io'"), isFalse, reason: '$rel imports dart:io');
        expect(src.contains("import 'dart:ffi'"), isFalse, reason: '$rel imports dart:ffi');
        expect(src.contains("import 'dart:isolate'"), isFalse, reason: '$rel imports dart:isolate');
      }
    });
  });
}
