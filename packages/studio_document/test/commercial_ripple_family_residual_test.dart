import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0585 — residual ripple/roll/slip/slide density via applyEdit.
/// Still document_algebra_surface; shell_gap_slip_slide_buttons remains.
File _fixtureFile() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
    '/workspace/agent-foundation-20261125/fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('fixture missing');
}

ProjectDocument fixture() => ProjectDocument.fromJson(
  jsonDecode(_fixtureFile().readAsStringSync()) as Map<String, dynamic>,
);

ProjectDocument change(ProjectDocument p, EditOperation op) {
  var id = 0;
  String version(String id) {
    final s = p.toJson()['sequences'][0];
    if (id == s['id']) return (int.parse(s['version'] as String) + 1).toString();
    for (final track in s['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['id'] == id) {
          return (int.parse(item['version'] as String) + 1).toString();
        }
      }
    }
    return '1';
  }
  return applyEdit(
    p,
    op,
    nextVersion: version,
    newId: () => 'r3-${p.hash.substring(7, 15)}-${id++}',
  );
}

String firstId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

ProjectDocument three() {
  var p = fixture();
  p = change(p, SplitClip(firstId(p), Q.of(1), 'b'));
  return change(p, SplitClip('b', Q.of(2), 'c'));
}

List items(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'] as List;
Map clip(ProjectDocument p, String id) =>
    items(p).singleWhere((v) => v['id'] == id) as Map;
Q time(ProjectDocument p, String id, String range, String field) =>
    Q.fromJson(clip(p, id)[range][field]);
Q seqDuration(ProjectDocument p) =>
    Q.fromJson(p.toJson()['sequences'][0]['duration']);

void main() {
  final a = firstId(three());

  // Slip deltas not used in dense1/dense2 lists.
  for (final frames in [-26, -16, -11, -7, 7, 11, 16, 26]) {
    test('residual slip mid frames=$frames/30 inverse', () {
      final p = three();
      final d = Q.of(frames, 30);
      final next = change(p, SlipClip('b', d));
      expect(seqDuration(next), Q.of(3));
      expect(time(next, 'b', 'timelineRange', 'start'), Q.of(1));
      final back = change(next, SlipClip('b', Q.of(0) - d));
      expect(
        time(back, 'b', 'sourceRange', 'start'),
        time(p, 'b', 'sourceRange', 'start'),
      );
    });
  }

  for (final frames in [-16, -7, 7, 16]) {
    test('residual roll a|b frames=$frames inverse', () {
      final p = three();
      final d = Q.of(frames, 30);
      final rolled = change(p, RollCut(a, 'b', d));
      expect(seqDuration(rolled), Q.of(3));
      final back = change(rolled, RollCut(a, 'b', Q.of(0) - d));
      expect(
        time(back, a, 'timelineRange', 'duration'),
        time(p, a, 'timelineRange', 'duration'),
      );
    });
    test('residual slide mid frames=$frames inverse', () {
      final p = three();
      final d = Q.of(frames, 30);
      final slid = change(p, SlideClip(a, 'b', 'c', d));
      expect(seqDuration(slid), Q.of(3));
      final back = change(slid, SlideClip(a, 'b', 'c', Q.of(0) - d));
      expect(
        time(back, 'b', 'timelineRange', 'start'),
        time(p, 'b', 'timelineRange', 'start'),
      );
    });
  }

  for (final id in ['b']) {
    test('residual ripple delete $id vs lift duration', () {
      final p = three();
      final lift = change(p, DeleteClip(id));
      final rip = change(p, DeleteClip(id, ripple: true));
      expect(seqDuration(lift), Q.of(3));
      expect(seqDuration(rip) < seqDuration(p), isTrue);
      expect(items(rip).any((x) => x['id'] == id), isFalse);
    });
  }

  test('residual honesty: document algebra ≠ commercial shell slip/slide buttons', () {
    expect(SlipClip('b', Q.of(1, 30)).toJson()['kind'], 'slipClip');
    expect(SlideClip(a, 'b', 'c', Q.of(1, 30)).toJson()['kind'], 'slideClip');
  });
}
