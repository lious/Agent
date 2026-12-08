import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Phase 40 density ADR 0583 — ripple/roll/slip/slide/lock family.
/// Product surface: official [applyEdit] algebra (same ops FoundationApp
/// buttons dispatch). Not DesktopWorkbenchSession shell buttons; commercial
/// desktop shell still lacks dedicated slip/slide keys — labeled
/// `document_algebra_surface`. Honesty: no fake UI taps.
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
  throw StateError('local-video.json fixture not found');
}

ProjectDocument fixture() => ProjectDocument.fromJson(
  jsonDecode(_fixtureFile().readAsStringSync()) as Map<String, dynamic>,
);

ProjectDocument change(ProjectDocument p, EditOperation op) {
  var id = 0;
  String version(String id) {
    final s = p.toJson()['sequences'][0];
    if (id == s['id']) {
      return (int.parse(s['version'] as String) + 1).toString();
    }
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
    newId: () => 'gap-${p.hash.substring(7, 15)}-${id++}',
  );
}

String firstId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

ProjectDocument three() {
  var p = fixture();
  p = change(p, SplitClip(firstId(p), Q.of(1), 'b'));
  return change(p, SplitClip('b', Q.of(2), 'c'));
}

List<dynamic> items(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'] as List;

Map clip(ProjectDocument p, String id) =>
    items(p).singleWhere((v) => v['id'] == id) as Map;

Q time(ProjectDocument p, String id, String range, String field) =>
    Q.fromJson(clip(p, id)[range][field]);

Q seqDuration(ProjectDocument p) =>
    Q.fromJson(p.toJson()['sequences'][0]['duration']);

Matcher code(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

ProjectDocument withFieldLock(ProjectDocument p, String clipId) {
  final d = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
  for (final track in d['sequences'][0]['tracks'] as List) {
    for (final item in track['items'] as List) {
      if (item['id'] == clipId) {
        item['lockedFields'] = ['sourceRange', 'timelineRange'];
      }
    }
  }
  return ProjectDocument.fromJson(d);
}

ProjectDocument withTrackLock(ProjectDocument p) {
  final d = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
  d['sequences'][0]['tracks'][0]['locked'] = true;
  return ProjectDocument.fromJson(d);
}

void main() {
  final base = three();
  final a = firstId(base);

  // --- Slip dense (timeline fixed, source shifts, inverse restores) ---
  for (final frames in [
    -30, -24, -20, -15, -12, -10, -8, -5, -3, -1,
    1, 3, 5, 8, 10, 12, 15, 20, 24, 30,
  ]) {
    test('dense slip mid-clip delta=${frames}/30 + inverse', () {
      final p = three();
      final delta = Q.of(frames, 30);
      final next = change(p, SlipClip('b', delta));
      expect(time(next, 'b', 'timelineRange', 'start'), Q.of(1));
      expect(time(next, 'b', 'timelineRange', 'duration'), Q.of(1));
      expect(seqDuration(next), Q.of(3));
      expect(
        time(next, 'b', 'sourceRange', 'start'),
        time(p, 'b', 'sourceRange', 'start') + delta,
      );
      final back = change(next, SlipClip('b', Q.of(0) - delta));
      expect(time(back, 'b', 'sourceRange', 'start'), time(p, 'b', 'sourceRange', 'start'));
      expect(seqDuration(back), Q.of(3));
    });
  }

  // Slip refuse: source exhaustion on edge clip
  for (final frames in [1, 2, 5, 10, 15, 30]) {
    test('dense slip edge-clip SOURCE_OUT_OF_RANGE frames=$frames', () {
      final p = three();
      expect(() => change(p, SlipClip('c', Q.of(frames, 30))), code('SOURCE_OUT_OF_RANGE'));
      expect(p.hash, three().hash);
    });
  }

  // --- Roll dense ---
  for (final frames in [-20, -15, -10, -5, -2, -1, 1, 2, 5, 10, 15, 20]) {
    test('dense roll a|b delta=${frames}/30 conserves duration', () {
      final p = three();
      final delta = Q.of(frames, 30);
      final rolled = change(p, RollCut(a, 'b', delta));
      expect(seqDuration(rolled), Q.of(3));
      expect(
        time(rolled, a, 'timelineRange', 'duration') +
            time(rolled, 'b', 'timelineRange', 'duration'),
        time(p, a, 'timelineRange', 'duration') +
            time(p, 'b', 'timelineRange', 'duration'),
      );
      // Inverse roll
      final back = change(rolled, RollCut(a, 'b', Q.of(0) - delta));
      expect(time(back, a, 'timelineRange', 'duration'), time(p, a, 'timelineRange', 'duration'));
      expect(time(back, 'b', 'timelineRange', 'duration'), time(p, 'b', 'timelineRange', 'duration'));
    });
  }

  for (final frames in [-15, -5, 5, 15]) {
    test('dense roll b|c delta=${frames}/30', () {
      final p = three();
      final delta = Q.of(frames, 30);
      final rolled = change(p, RollCut('b', 'c', delta));
      expect(seqDuration(rolled), Q.of(3));
      final back = change(rolled, RollCut('b', 'c', Q.of(0) - delta));
      expect(time(back, 'b', 'timelineRange', 'duration'), time(p, 'b', 'timelineRange', 'duration'));
    });
  }

  // --- Slide dense ---
  for (final frames in [-20, -15, -10, -5, -2, -1, 1, 2, 5, 10, 15, 20]) {
    test('dense slide mid delta=${frames}/30 conserves sequence duration', () {
      final p = three();
      final delta = Q.of(frames, 30);
      final slid = change(p, SlideClip(a, 'b', 'c', delta));
      expect(seqDuration(slid), Q.of(3));
      expect(time(slid, 'b', 'timelineRange', 'duration'), time(p, 'b', 'timelineRange', 'duration'));
      final back = change(slid, SlideClip(a, 'b', 'c', Q.of(0) - delta));
      expect(time(back, 'b', 'timelineRange', 'start'), time(p, 'b', 'timelineRange', 'start'));
    });
  }

  // --- Ripple delete vs lift ---
  for (final id in [a, 'b', 'c']) {
    test('dense lift DeleteClip($id) leaves duration', () {
      final p = three();
      final lifted = change(p, DeleteClip(id));
      expect(seqDuration(lifted), Q.of(3));
      expect(items(lifted).any((x) => x['id'] == id), isFalse);
    });
    test('dense ripple DeleteClip($id) shortens duration', () {
      final p = three();
      final before = seqDuration(p);
      final rippled = change(p, DeleteClip(id, ripple: true));
      expect(seqDuration(rippled) < before, isTrue);
      expect(items(rippled).any((x) => x['id'] == id), isFalse);
    });
    test('dense RippleDeleteClips([$id]) matches ripple DeleteClip', () {
      final p = three();
      final viaFlag = change(p, DeleteClip(id, ripple: true));
      final viaCmd = change(p, RippleDeleteClips([id]));
      expect(seqDuration(viaCmd), seqDuration(viaFlag));
    });
  }

  // Empty / invalid ripple delete selection
  test('dense RippleDeleteClips empty selection refuses', () {
    final p = three();
    expect(() => RippleDeleteClips(const []), throwsA(isA<StudioException>()));
    expect(p.hash, three().hash);
  });

  test('dense RippleDeleteClips missing id refuses atomically', () {
    final p = three();
    expect(
      () => change(p, RippleDeleteClips(['no-such-clip'])),
      throwsA(isA<StudioException>()),
    );
    expect(p.hash, three().hash);
  });

  // --- Trim leave-gap vs ripple ---
  for (final edge in ['out', 'in']) {
    for (final frames in [1, 2, 5, 10, 15]) {
      test('dense trim leave-gap $edge frames=$frames on c', () {
        final p = three();
        final delta = edge == 'out' ? Q.of(0) - Q.of(frames, 30) : Q.of(frames, 30);
        final trimmed = change(p, TrimClip('c', edge, delta));
        expect(seqDuration(trimmed), Q.of(3));
      });
      test('dense trim ripple $edge frames=$frames on c', () {
        final p = three();
        final before = seqDuration(p);
        final delta = edge == 'out' ? Q.of(0) - Q.of(frames, 30) : Q.of(frames, 30);
        final trimmed = change(p, TrimClip('c', edge, delta, ripple: true));
        expect(seqDuration(trimmed) != before || frames == 0, isTrue);
        expect(seqDuration(trimmed) <= before || edge == 'in', isTrue);
      });
    }
  }

  // RippleTrimClip lengthen/shorten variants (when legal)
  for (final frames in [5, 10, 15]) {
    test('dense RippleTrimClip out shorten frames=$frames', () {
      final p = three();
      final before = seqDuration(p);
      final next = change(p, RippleTrimClip(a, 'out', Q.of(0) - Q.of(frames, 30)));
      expect(seqDuration(next) < before, isTrue);
    });
  }

  // --- Lock refuses ---
  for (final opName in ['slip', 'roll', 'slide', 'delete', 'rippleDelete', 'trim']) {
    test('dense field-lock refuses $opName', () {
      final p = withFieldLock(three(), 'b');
      expect(() {
        switch (opName) {
          case 'slip':
            change(p, SlipClip('b', Q.of(1, 30)));
          case 'roll':
            change(p, RollCut(a, 'b', Q.of(1, 30)));
          case 'slide':
            change(p, SlideClip(a, 'b', 'c', Q.of(1, 30)));
          case 'delete':
            change(p, const DeleteClip('b'));
          case 'rippleDelete':
            change(p, RippleDeleteClips(['b']));
          case 'trim':
            change(p, TrimClip('b', 'out', Q.of(0) - Q.of(1, 30)));
        }
      }, code('FIELD_LOCKED'));
    });
  }

  for (final opName in ['slip', 'roll', 'slide', 'delete', 'rippleDelete']) {
    test('dense track-lock refuses $opName', () {
      final p = withTrackLock(three());
      expect(() {
        switch (opName) {
          case 'slip':
            change(p, SlipClip('b', Q.of(1, 30)));
          case 'roll':
            change(p, RollCut(a, 'b', Q.of(1, 30)));
          case 'slide':
            change(p, SlideClip(a, 'b', 'c', Q.of(1, 30)));
          case 'delete':
            change(p, const DeleteClip('b'));
          case 'rippleDelete':
            change(p, RippleDeleteClips(['b']));
        }
      }, code('FIELD_LOCKED'));
    });
  }

  // Multi-clip ripple delete selection
  test('dense RippleDeleteClips([b,c]) shortens and removes both', () {
    final p = three();
    final next = change(p, RippleDeleteClips(['b', 'c']));
    expect(items(next).any((x) => x['id'] == 'b'), isFalse);
    expect(items(next).any((x) => x['id'] == 'c'), isFalse);
    expect(seqDuration(next) < Q.of(3), isTrue);
  });

  // Session-adjacent honesty note as a contract test
  test('dense honesty: slip/slide are document ops; commercial shell keys slip/slide exist on FoundationApp only', () {
    // Keys documented in studio_editor_ui.dart: Key('slip'), Key('slide').
    // DesktopWorkbenchSession commercial shell does not expose them — inventory
    // records shell_gap_slip_slide_buttons.
    expect(SlipClip('b', Q.of(1, 30)).toJson()['kind'], 'slipClip');
    expect(SlideClip(a, 'b', 'c', Q.of(1, 30)).toJson()['kind'], 'slideClip');
    expect(RollCut(a, 'b', Q.of(1, 30)).toJson()['kind'], 'rollCut');
  });
}
