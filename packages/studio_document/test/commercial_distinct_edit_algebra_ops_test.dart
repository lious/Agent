import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0596 — distinct document EditOperation paths (Linux cloud).
/// One named test per op/refuse branch. No mega param grids.
ProjectDocument fixture() => ProjectDocument.fromJson(
  jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
      as Map<String, dynamic>,
);

ProjectDocument change(ProjectDocument p, EditOperation op) {
  var id = 0;
  String version(String id) {
    final s = p.toJson()['sequences'][0];
    if (id == s['id']) {
      return (int.parse(s['version'] as String) + 1).toString();
    }
    final c = (s['tracks'][0]['items'] as List).singleWhere(
      (v) => v['id'] == id,
    );
    return (int.parse(c['version'] as String) + 1).toString();
  }

  return applyEdit(
    p,
    op,
    nextVersion: version,
    newId: () => 'gap-${p.hash.substring(7, 15)}-${id++}',
  );
}

String firstId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

Matcher error(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

void main() {
  test('L0596 DOC SplitClip happy', () {
    final p = fixture();
    final id = firstId(p);
    final q = change(p, SplitClip(id, Q.of(1), 'b'));
    expect(q.hash, isNot(equals(p.hash)));
  });

  test('L0596 DOC SplitClip SPLIT_BOUNDARY start', () {
    final p = fixture();
    final id = firstId(p);
    expect(() => change(p, SplitClip(id, Q.of(0), 'x')), error('SPLIT_BOUNDARY'));
  });

  test('L0596 DOC SplitClip SPLIT_BOUNDARY end', () {
    final p = fixture();
    final id = firstId(p);
    expect(() => change(p, SplitClip(id, Q.of(3), 'x')), error('SPLIT_BOUNDARY'));
  });

  test('L0596 DOC DeleteClip lift keeps duration', () {
    final p = fixture();
    final id = firstId(p);
    // split to have trailing piece
    final three = change(change(p, SplitClip(id, Q.of(1), 'b')), SplitClip('b', Q.of(2), 'c'));
    final lift = change(three, const DeleteClip('c'));
    expect(Q.fromJson(lift.toJson()['sequences'][0]['duration']), Q.of(3));
  });

  test('L0596 DOC DeleteClip ripple shortens duration', () {
    final p = fixture();
    final id = firstId(p);
    final three = change(change(p, SplitClip(id, Q.of(1), 'b')), SplitClip('b', Q.of(2), 'c'));
    final rip = change(three, const DeleteClip('c', ripple: true));
    expect(Q.fromJson(rip.toJson()['sequences'][0]['duration']), Q.of(2));
  });

  test('L0596 DOC MoveClip COLLISION', () {
    final p = fixture();
    final id = firstId(p);
    final three = change(change(p, SplitClip(id, Q.of(1), 'b')), SplitClip('b', Q.of(2), 'c'));
    final a = firstId(three);
    expect(() => change(three, MoveClip(a, Q.of(1, 2))), error('COLLISION'));
  });

  test('L0596 DOC MoveClip INVALID_RANGE', () {
    final p = fixture();
    final id = firstId(p);
    expect(() => change(p, MoveClip(id, Q.of(-1))), error('INVALID_RANGE'));
  });

  test('L0596 DOC MoveClip CLIP_NOT_FOUND', () {
    final p = fixture();
    expect(() => change(p, MoveClip('missing', Q.of(1))), error('CLIP_NOT_FOUND'));
  });

  test('L0596 DOC TrimClip out shortens item', () {
    final p = fixture();
    final id = firstId(p);
    final three = change(change(p, SplitClip(id, Q.of(1), 'b')), SplitClip('b', Q.of(2), 'c'));
    final trim = change(three, TrimClip('c', 'out', Q.of(-1, 2)));
    expect(trim.hash, isNot(equals(three.hash)));
  });

  test('L0596 DOC SlipClip happy', () {
    final p = fixture();
    final id = firstId(p);
    final three = change(change(p, SplitClip(id, Q.of(1), 'b')), SplitClip('b', Q.of(2), 'c'));
    final slipped = change(three, SlipClip('b', Q.of(1, 30)));
    expect(slipped.hash, isNot(equals(three.hash)));
  });

  test('L0596 DOC RollCut happy', () {
    final p = fixture();
    final id = firstId(p);
    final three = change(change(p, SplitClip(id, Q.of(1), 'b')), SplitClip('b', Q.of(2), 'c'));
    final a = firstId(three);
    final rolled = change(three, RollCut(a, 'b', Q.of(1, 2)));
    expect(rolled.hash, isNot(equals(three.hash)));
  });

  test('L0596 DOC SlideClip happy', () {
    final p = fixture();
    final id = firstId(p);
    final three = change(change(p, SplitClip(id, Q.of(1), 'b')), SplitClip('b', Q.of(2), 'c'));
    final a = firstId(three);
    final slid = change(three, SlideClip(a, 'b', 'c', Q.of(1, 30)));
    expect(slid.hash, isNot(equals(three.hash)));
  });

  test('L0596 DOC RenameProject changes title', () {
    final p = fixture();
    final q = change(p, const RenameProject('ADR0596 Title'));
    expect(q.toJson()['title'], 'ADR0596 Title');
  });

  test('L0596 DOC SetMasterAudio validates bus params', () {
    final p = fixture();
    final q = change(p, const SetMasterAudio(gainDb: -3, pan: 0.2));
    expect(q.hash, isNot(equals(p.hash)));
  });
}

