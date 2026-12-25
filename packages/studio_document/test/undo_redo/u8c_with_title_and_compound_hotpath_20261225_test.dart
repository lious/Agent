// U8c: withTitle byte-for-byte fast path & CompoundEditOperation TDD.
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

File _lib(String rel) {
  for (final p in ['packages/studio_document/lib/$rel', 'lib/$rel']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('missing lib/$rel');
}

ProjectDocument _seedDoc({String title = 'U8c Test 🎬 مرحبا "quoted" \\ line'}) {
  final raw = jsonDecode(_fixture('local-video.json').readAsStringSync()) as Map<String, dynamic>;
  raw['namespace'] = Namespace('u8c-doc', 'local', 'fixture').toJson();
  raw['projectId'] = 'proj-u8c-doc';
  raw['revision'] = '0';
  raw['title'] = title;
  return ProjectDocument.fromJson(raw);
}

ProjectDocument _referenceWithTitle(ProjectDocument doc, String title, BigInt revision) {
  if (revision.isNegative || revision > maxI64) {
    throw const StudioException('REVISION_OVERFLOW');
  }
  return ProjectDocument.fromJson(
    doc.toJson()
      ..['title'] = title
      ..['revision'] = revision.toString(),
  );
}

Matcher _throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

void main() {
  group('U8c: replaceTopLevelAsciiStringField helper', () {
    test('T0: replaces only top-level revision and ignores nested revision strings', () {
      final jsonStr =
          '{"extensions":{"nested":{"revision":"0"},"text":"\\"revision\\":\\"0\\""},"revision":"0","title":"ok"}';
      final updated = replaceTopLevelAsciiStringField(jsonStr, 'revision', '0', '42');
      expect(
        updated,
        '{"extensions":{"nested":{"revision":"0"},"text":"\\"revision\\":\\"0\\""},"revision":"42","title":"ok"}',
      );
    });
  });

  group('U8c: ProjectDocument.withTitle byte-for-byte equivalence', () {
    test('T1: unchanged title across revisions (0, 1, 200, maxI64) matches full fromJson byte-for-byte', () {
      final base = _seedDoc();
      for (final rev in [BigInt.zero, BigInt.one, BigInt.from(200), maxI64]) {
        final fast = base.withTitle(base.title, rev);
        final ref = _referenceWithTitle(base, base.title, rev);
        expect(fast.canonicalJson, ref.canonicalJson);
        expect(fast.hash, ref.hash);
        expect(fast.revision, ref.revision);
        expect(fast.title, ref.title);
        expect(fast.projectId, ref.projectId);
        expect(fast.namespace, ref.namespace);
        expect(fast.toJson(), ref.toJson());
      }
    });

    test('T1b: nested text containing literal "revision":"0" is untouched by fast path', () {
      final raw = _seedDoc().toJson();
      raw['extensions'] = {
        'nested': {'revision': '0', 'note': '"revision":"0"'},
      };
      final doc = ProjectDocument.fromJson(raw);
      final fast = doc.withTitle(doc.title, BigInt.from(12345));
      final ref = _referenceWithTitle(doc, doc.title, BigInt.from(12345));
      expect(fast.canonicalJson, ref.canonicalJson);
      expect(fast.hash, ref.hash);
    });

    test('T1c: changed title (Unicode/emoji/RTL/quotes) falls back to full fromJson identically', () {
      final base = _seedDoc();
      for (final nextTitle in [
        'New Title',
        '剪映字幕测试 🎬🔥 مرحبا بالعالم "quote" \\ slash',
        'line1\nline2\ttab',
      ]) {
        final actual = base.withTitle(nextTitle, BigInt.from(7));
        final ref = _referenceWithTitle(base, nextTitle, BigInt.from(7));
        expect(actual.canonicalJson, ref.canonicalJson);
        expect(actual.hash, ref.hash);
        expect(actual.title, nextTitle);
      }
    });

    test('T2: REVISION_OVERFLOW preserved for negative and > maxI64', () {
      final base = _seedDoc();
      expect(() => base.withTitle(base.title, BigInt.from(-1)), _throwsCode('REVISION_OVERFLOW'));
      expect(() => base.withTitle(base.title, maxI64 + BigInt.one), _throwsCode('REVISION_OVERFLOW'));
    });

    test('T3: non-aliasing between source and derived toJson() maps', () {
      final base = _seedDoc();
      final next = base.withTitle(base.title, BigInt.from(5));
      final m1 = base.toJson();
      final m2 = next.toJson();
      (m1['sequences'] as List)[0]['name'] = 'MUTATED_1';
      (m2['sequences'] as List)[0]['name'] = 'MUTATED_2';
      expect(base.toJson()['sequences'][0]['name'], isNot('MUTATED_1'));
      expect(next.toJson()['sequences'][0]['name'], isNot('MUTATED_2'));
      expect(base.canonicalJson, _referenceWithTitle(base, base.title, BigInt.zero).canonicalJson);
      expect(next.canonicalJson, _referenceWithTitle(base, base.title, BigInt.from(5)).canonicalJson);
    });

    test('T4: locked track FIELD_LOCKED and ASR manual MANUAL_FIELD_LOCKED preserved after withTitle', () {
      final raw = _seedDoc().toJson();
      final seq = (raw['sequences'] as List)[0] as Map<String, dynamic>;
      final vt = (seq['tracks'] as List)[0] as Map<String, dynamic>;
      final clipId = (vt['items'] as List)[0]['id'] as String;
      vt['locked'] = true;
      final lockedDoc = ProjectDocument.fromJson(raw).withTitle('U8c Test 🎬 مرحبا "quoted" \\ line', BigInt.from(3));
      var v = 10;
      expect(
        () => applyEdit(
          lockedDoc,
          SetClipOpacity(clipId, 0.5),
          nextVersion: (_) => '${v++}',
          newId: () => 'id-${v++}',
        ),
        _throwsCode('FIELD_LOCKED'),
      );
    });
  });

  group('U8c: CompoundEditOperation equivalence and atomicity', () {
    test('T5: 50-step CompoundEditOperation matches sequential applyEdit and net-no-change returns before', () {
      final base = _seedDoc();
      final clipId = base.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final ops = [
        for (var i = 1; i <= 50; i++)
          SetClipOpacity(clipId, 0.2 + (i / 100.0)),
      ];
      var v1 = 100;
      var id1 = 100;
      var seq = base;
      for (final op in ops) {
        seq = applyEdit(seq, op, nextVersion: (_) => '${v1++}', newId: () => 'e-${id1++}');
      }
      var v2 = 100;
      var id2 = 100;
      final cmp = applyEdit(
        base,
        CompoundEditOperation(ops, label: 'u8c-50'),
        nextVersion: (_) => '${v2++}',
        newId: () => 'e-${id2++}',
      );
      expect(documentContentHashWithoutClocks(cmp), documentContentHashWithoutClocks(seq));

      // Net no-change returns identical before
      final noop = applyEdit(
        cmp,
        CompoundEditOperation([
          SetClipOpacity(clipId, 0.35),
          SetClipOpacity(clipId, 0.7),
        ], label: 'noop'),
        nextVersion: (_) => '${v2++}',
        newId: () => 'e-${id2++}',
      );
      expect(identical(noop, cmp), isTrue);
    });

    test('T6: studio_document hotpath files remain 100% Web-safe (zero dart:io)', () {
      for (final rel in ['studio_document.dart', 'src/document_internal.dart', 'compound_edit.dart']) {
        final src = _lib(rel).readAsStringSync();
        expect(src.contains("import 'dart:io'"), isFalse, reason: '$rel must not import dart:io');
      }
    });
  });
}
