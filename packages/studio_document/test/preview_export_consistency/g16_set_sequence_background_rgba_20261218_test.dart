import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import '../dissolve_test.dart' show dissolveFixture;
import '../persistent_audio_test.dart' show avFixture;

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

/// Snapshot history with the same restoreSnapshot semantics as the official
/// inverse patch: undo/redo restore whole documents byte-exactly.
final class History {
  History(this.current);
  ProjectDocument current;
  final _undo = <ProjectDocument>[];
  final _redo = <ProjectDocument>[];

  ProjectDocument apply(
    EditOperation op,
    ProjectDocument Function(ProjectDocument, EditOperation) edit,
  ) {
    final next = edit(current, op);
    if (!identical(next, current)) {
      _undo.add(current);
      _redo.clear();
      current = next;
    }
    return current;
  }

  ProjectDocument undo() {
    _redo.add(current);
    current = _undo.removeLast();
    return current;
  }

  ProjectDocument redo() {
    _undo.add(current);
    current = _redo.removeLast();
    return current;
  }
}

/// PEC G16: reversible SetSequenceBackgroundRgba(sequenceId, rgba).
/// Pure Dart, Linux local only.
void main() {
  var serial = 0;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'g16-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  Map seq(ProjectDocument d) => d.toJson()['sequences'][0] as Map;
  String seqId(ProjectDocument d) => seq(d)['id'] as String;

  void roundTrip(History h, ProjectDocument before, ProjectDocument after) {
    expect(identical(h.current, after), isTrue);
    final undone = h.undo();
    expect(before.hash, undone.hash);
    expect(before.toJson(), undone.toJson());
    final redone = h.redo();
    expect(after.hash, redone.hash);
    expect(after.toJson(), redone.toJson());
  }

  ProjectDocument captionFixture() {
    final d = dissolveFixture().toJson();
    final s = d['sequences'][0] as Map<String, dynamic>;
    (s['tracks'] as List).add({
      'id': 'track-caption-g16',
      'sequenceId': s['id'],
      'kind': 'caption',
      'name': 'C1',
      'order': 5,
      'locked': false,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': null,
      'items': <Object>[],
    });
    d['captions'] = [
      {
        'id': 'caption-g16',
        'trackId': 'track-caption-g16',
        'version': s['version'],
        'language': 'en',
        'text': 'Hello Studio',
        'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(1).toJson(),
        },
        'styleEffectId': null,
        'manualFields': <String>[],
        'words': <Object>[],
        'speakerId': null,
      },
    ];
    return ProjectDocument.fromJson(d);
  }

  ProjectDocument audioFixture() {
    final av = avFixture();
    final videoId =
        av.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
    final linked = edit(av, ExtractAudioClip(videoId, 'audio-stream'));
    expect(
      (linked.toJson()['sequences'][0]['tracks'] as List).any(
        (t) => t['kind'] == 'audio',
      ),
      isTrue,
    );
    return linked;
  }

  setUp(() => serial = 0);

  group('positive & reversible', () {
    test('opaque set writes raw rgba, bumps sequence version only; undo/redo byte-exact', () {
      final p0 = dissolveFixture();
      expect(seq(p0)['backgroundRGBA'], [0, 0, 0, 1]);
      final h = History(p0);
      final before = h.current;
      final after = h.apply(
        SetSequenceBackgroundRgba(seqId(p0), [0.25, 0.5, 1, 1]),
        edit,
      );
      expect(seq(after)['backgroundRGBA'], [0.25, 0.5, 1, 1]);
      expect(seq(after)['version'], isNot(seq(before)['version']));
      // Nothing else in the sequence changes besides background and version.
      final b = Map<String, dynamic>.from(seq(before))
        ..remove('backgroundRGBA')
        ..remove('version');
      final a = Map<String, dynamic>.from(seq(after))
        ..remove('backgroundRGBA')
        ..remove('version');
      expect(a, b);
      expect(after.toJson()['captions'], before.toJson()['captions']);
      expect(after.toJson()['effects'], before.toJson()['effects']);
      // Render admission (G15) sees the new opaque background.
      expect(parseOpaqueSequenceBackgroundRgba(seq(after)['backgroundRGBA']), [
        64,
        128,
        255,
        255,
      ]);
      roundTrip(h, before, after);
    });

    test(
      'integer components are preserved as given (no 8-bit quantization)',
      () {
        final p0 = dissolveFixture();
        final after = edit(
          p0,
          SetSequenceBackgroundRgba(seqId(p0), [1, 0, 0, 1]),
        );
        expect(seq(after)['backgroundRGBA'], [1, 0, 0, 1]);
      },
    );

    test('same value is idempotent: returns before, no version bump', () {
      final p0 = dissolveFixture();
      final same = edit(p0, SetSequenceBackgroundRgba(seqId(p0), [0, 0, 0, 1]));
      expect(identical(same, p0), isTrue);
      final blue = edit(p0, SetSequenceBackgroundRgba(seqId(p0), [0, 0, 1, 1]));
      final again = edit(
        blue,
        SetSequenceBackgroundRgba(seqId(blue), [0.0, 0.0, 1.0, 1.0]),
      );
      expect(identical(again, blue), isTrue);
    });

    test('caller list mutation after construction does not affect command', () {
      final p0 = dissolveFixture();
      final rgba = <num>[0, 1, 0, 1];
      final op = SetSequenceBackgroundRgba(seqId(p0), rgba);
      rgba[0] = 1;
      final after = edit(p0, op);
      expect(seq(after)['backgroundRGBA'], [0, 1, 0, 1]);
    });

    test('toJson kind is stable', () {
      final op = SetSequenceBackgroundRgba('sequence-main', [0, 0, 1, 1]);
      expect(op.toJson(), {
        'kind': 'setSequenceBackgroundRgba',
        'sequenceId': 'sequence-main',
        'rgba': [0, 0, 1, 1],
      });
    });

    test(
      'project with audio tracks: set, undo/redo byte-exact; audio untouched',
      () {
        final linked = audioFixture();
        final h = History(linked);
        final before = h.current;
        final after = h.apply(
          SetSequenceBackgroundRgba(seqId(linked), [1, 1, 1, 1]),
          edit,
        );
        expect(seq(after)['backgroundRGBA'], [1, 1, 1, 1]);
        List audioTracks(ProjectDocument d) => (seq(d)['tracks'] as List)
            .where((t) => t['kind'] == 'audio')
            .toList();
        expect(audioTracks(after), audioTracks(before));
        expect(after.toJson()['audioBuses'], before.toJson()['audioBuses']);
        roundTrip(h, before, after);
      },
    );

    test(
      'project with captions: set, undo/redo byte-exact; captions untouched',
      () {
        final cap = captionFixture();
        expect((cap.toJson()['captions'] as List), isNotEmpty);
        final h = History(cap);
        final before = h.current;
        final after = h.apply(
          SetSequenceBackgroundRgba(seqId(cap), [0, 0, 1, 1]),
          edit,
        );
        expect(seq(after)['backgroundRGBA'], [0, 0, 1, 1]);
        expect(after.toJson()['captions'], before.toJson()['captions']);
        roundTrip(h, before, after);
      },
    );
  });

  group('negative fail-closed matrix (document hash unchanged)', () {
    void refuses(ProjectDocument p, EditOperation op, String c) {
      final hash = p.hash;
      final json = jsonEncode(p.toJson());
      expect(() => edit(p, op), code(c));
      expect(p.hash, hash);
      expect(jsonEncode(p.toJson()), json);
    }

    test('transparent a != 1 refuses TIMELINE_BACKGROUND_UNSUPPORTED', () {
      final p = dissolveFixture();
      for (final bad in <List<num>>[
        [1, 0, 0, 0.5],
        [0, 0, 0, 0],
        [1, 1, 1, 0.999],
      ]) {
        refuses(
          p,
          SetSequenceBackgroundRgba(seqId(p), bad),
          'TIMELINE_BACKGROUND_UNSUPPORTED',
        );
      }
    });

    test('out-of-range refuses TIMELINE_BACKGROUND_UNSUPPORTED', () {
      final p = dissolveFixture();
      for (final bad in <List<num>>[
        [1.5, 0, 0, 1],
        [-0.2, 0, 0, 1],
        [0, 2, 0, 1],
        [0, 0, -1, 1],
      ]) {
        refuses(
          p,
          SetSequenceBackgroundRgba(seqId(p), bad),
          'TIMELINE_BACKGROUND_UNSUPPORTED',
        );
      }
    });

    test('non-finite refuses TIMELINE_BACKGROUND_UNSUPPORTED', () {
      final p = dissolveFixture();
      for (final bad in <List<num>>[
        [double.nan, 0, 0, 1],
        [0, double.infinity, 0, 1],
        [0, 0, double.negativeInfinity, 1],
      ]) {
        refuses(
          p,
          SetSequenceBackgroundRgba(seqId(p), bad),
          'TIMELINE_BACKGROUND_UNSUPPORTED',
        );
      }
    });

    test('wrong length refuses TIMELINE_BACKGROUND_UNSUPPORTED', () {
      final p = dissolveFixture();
      for (final bad in <List<num>>[
        [],
        [0, 0, 1],
        [0, 0, 0, 1, 1],
      ]) {
        refuses(
          p,
          SetSequenceBackgroundRgba(seqId(p), bad),
          'TIMELINE_BACKGROUND_UNSUPPORTED',
        );
      }
    });

    test('unknown / non-root sequenceId refuses PARENT_MISMATCH', () {
      final p = dissolveFixture();
      for (final id in ['no-such-sequence', '', '${seqId(p)}-nested']) {
        refuses(
          p,
          SetSequenceBackgroundRgba(id, [0, 0, 1, 1]),
          'PARENT_MISMATCH',
        );
      }
      // Invalid rgba is rejected before the sequence check as well.
      refuses(
        p,
        SetSequenceBackgroundRgba('no-such-sequence', [0, 0, 1, 0.5]),
        'TIMELINE_BACKGROUND_UNSUPPORTED',
      );
    });

    test('negative cases also fail closed on audio and caption projects', () {
      final linked = audioFixture();
      refuses(
        linked,
        SetSequenceBackgroundRgba(seqId(linked), [1, 0, 0, 0.5]),
        'TIMELINE_BACKGROUND_UNSUPPORTED',
      );
      final cap = captionFixture();
      refuses(
        cap,
        SetSequenceBackgroundRgba('missing', [1, 0, 0, 1]),
        'PARENT_MISMATCH',
      );
    });
  });

  test('fixture sanity', () {
    final raw = jsonDecode(
      File('fixtures/project/local-video.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(raw['sequences'][0]['backgroundRGBA'], [0, 0, 0, 1]);
  });
}
