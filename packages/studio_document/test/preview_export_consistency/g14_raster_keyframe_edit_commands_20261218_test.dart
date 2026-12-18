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

/// PEC G14: reversible SetRasterEffectKeyframe / RemoveRasterEffectKeyframe.
/// Pure Dart, Linux local only.
void main() {
  var serial = 0;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'g14-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  const left = 'dissolve-left';

  Map clip(ProjectDocument d, String clipId) {
    for (final t in d.toJson()['sequences'][0]['tracks']) {
      for (final c in t['items']) {
        if (c['id'] == clipId) return c as Map;
      }
    }
    throw StateError('missing clip $clipId');
  }

  List<String> effectTypes(ProjectDocument d, String clipId) {
    final ids = clip(d, clipId)['effectIds'] as List;
    return [
      for (final i in ids)
        (d.toJson()['effects'] as List).singleWhere((e) => e['id'] == i)['type']
            as String,
    ];
  }

  Map? effectOf(ProjectDocument d, String clipId, String type) {
    final ids = clip(d, clipId)['effectIds'] as List;
    final m = (d.toJson()['effects'] as List)
        .where((e) => ids.contains(e['id']) && e['type'] == type)
        .toList();
    return m.isEmpty ? null : m.single as Map;
  }

  Map<String, Map<String, double>>? raster(
    ProjectDocument d,
    String clipId,
    Q t,
  ) => clipRasterEffects(d.toJson(), clip(d, clipId), t);

  void roundTrip(History h, ProjectDocument before, ProjectDocument after) {
    expect(identical(h.current, after), isTrue);
    final undone = h.undo();
    expect(before.hash, undone.hash);
    expect(before.toJson(), undone.toJson());
    final redone = h.redo();
    expect(after.hash, redone.hash);
    expect(after.toJson(), redone.toJson());
  }

  setUp(() => serial = 0);

  group('positive & reversible', () {
    test('crop first keyframe auto-creates effect; G13 sampling; undo/redo byte-exact', () {
      final h = History(dissolveFixture());
      final before = h.current;
      final after = h.apply(
        SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.25),
        edit,
      );
      expect(effectTypes(after, left), ['crop']);
      final e = effectOf(after, left, 'crop')!;
      expect(e['parameters'], identityCrop);
      expect((e['keyframes'] as List).length, 1);
      expect((e['keyframes'] as List).single['param'], 'left');
      expect(raster(after, left, Q.of(1, 2))!['crop']!['left'], 0.25);
      roundTrip(h, before, after);
    });

    test('colorBasic linear keyframes sample via G13; later crop sorts effectIds by visualEffectOrder', () {
      var p = dissolveFixture();
      p = edit(
        p,
        SetRasterEffectKeyframe(
          left,
          'colorBasic',
          Q.of(0),
          'exposureStops',
          -2,
        ),
      );
      expect(effectTypes(p, left), ['colorBasic']);
      p = edit(
        p,
        SetRasterEffectKeyframe(
          left,
          'colorBasic',
          Q.of(1),
          'exposureStops',
          2,
        ),
      );
      // Midpoint exposure is 0 (== identity), which G13 clipRasterEffects
      // omits as identity; sample at 1/4 s where exposure is -1.
      expect(
        raster(p, left, Q.of(1, 4))!['colorBasic']!['exposureStops'],
        closeTo(-1, 1e-12),
      );
      expect(
        raster(p, left, Q.of(3, 4))!['colorBasic']!['exposureStops'],
        closeTo(1, 1e-12),
      );
      final h = History(p);
      final before = h.current;
      final after = h.apply(
        SetRasterEffectKeyframe(left, 'crop', Q.of(1, 2), 'right', 0.5),
        edit,
      );
      expect(effectTypes(after, left), ['crop', 'colorBasic']);
      expect(raster(after, left, Q.of(1, 2))!['crop']!['right'], 0.5);
      roundTrip(h, before, after);
    });

    test('in-place update keeps keyframe id; same value+interpolation is idempotent no-op returning before', () {
      final p = edit(
        dissolveFixture(),
        SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'top', 0.1),
      );
      final kid =
          (effectOf(p, left, 'crop')!['keyframes'] as List).single['id'];
      final h = History(p);
      final before = h.current;
      final updated = h.apply(
        SetRasterEffectKeyframe(
          left,
          'crop',
          Q.of(0),
          'top',
          0.3,
          interpolation: 'hold',
        ),
        edit,
      );
      final k = (effectOf(updated, left, 'crop')!['keyframes'] as List).single;
      expect(k['id'], kid);
      expect(k['value'], 0.3);
      expect(k['interpolation'], 'hold');
      expect((effectOf(updated, left, 'crop')!['keyframes'] as List).length, 1);
      roundTrip(h, before, updated);
      final noop = edit(
        updated,
        SetRasterEffectKeyframe(
          left,
          'crop',
          Q.of(0),
          'top',
          0.3,
          interpolation: 'hold',
        ),
      );
      expect(identical(noop, updated), isTrue);
    });

    test('hold and linear removal; removing last key leaves effect; undo/redo byte-exact', () {
      var p = edit(
        dissolveFixture(),
        SetRasterEffectKeyframe(
          left,
          'colorBasic',
          Q.of(0),
          'contrast',
          0.5,
          interpolation: 'hold',
        ),
      );
      p = edit(
        p,
        SetRasterEffectKeyframe(left, 'colorBasic', Q.of(1), 'contrast', 1.5),
      );
      expect(raster(p, left, Q.of(1, 2))!['colorBasic']!['contrast'], 0.5);
      var h = History(p);
      var before = h.current;
      var after = h.apply(
        RemoveRasterEffectKeyframe(left, 'colorBasic', Q.of(0), 'contrast'),
        edit,
      );
      expect(
        (effectOf(after, left, 'colorBasic')!['keyframes'] as List).length,
        1,
      );
      expect(raster(after, left, Q.of(1, 2))!['colorBasic']!['contrast'], 1.5);
      roundTrip(h, before, after);
      h = History(after);
      before = h.current;
      after = h.apply(
        RemoveRasterEffectKeyframe(left, 'colorBasic', Q.of(1), 'contrast'),
        edit,
      );
      expect(
        effectOf(after, left, 'colorBasic')!['keyframes'] as List,
        isEmpty,
      );
      expect(raster(after, left, Q.of(0)), isNull);
      roundTrip(h, before, after);
    });

    test('toJson kinds are stable', () {
      expect(
        SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.2).toJson(),
        {
          'kind': 'setRasterEffectKeyframe',
          'clipId': left,
          'effectType': 'crop',
          'localTime': Q.of(0).toJson(),
          'param': 'left',
          'value': 0.2,
          'interpolation': 'linear',
        },
      );
      expect(
        RemoveRasterEffectKeyframe(left, 'crop', Q.of(0), 'left').toJson(),
        {
          'kind': 'removeRasterEffectKeyframe',
          'clipId': left,
          'effectType': 'crop',
          'localTime': Q.of(0).toJson(),
          'param': 'left',
        },
      );
    });

    test('multi-video-track upper PiP clip is editable without touching lower clip', () {
      final d = dissolveFixture().toJson();
      final seq = d['sequences'][0] as Map<String, dynamic>;
      final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
      final vi = tracks.indexWhere((t) => t['kind'] == 'video');
      final video = Map<String, dynamic>.from(tracks[vi]);
      final items = (video['items'] as List)
          .map((i) => Map<String, dynamic>.from(i as Map))
          .toList();
      final upper = jsonDecode(jsonEncode(video)) as Map<String, dynamic>;
      final upperItem =
          jsonDecode(jsonEncode(items[1])) as Map<String, dynamic>;
      upperItem['id'] = 'pip-upper';
      upperItem['trackId'] = 'track-video-upper';
      upperItem['timelineRange'] = {
        'start': Q.of(0).toJson(),
        'duration': items[1]['timelineRange']['duration'],
      };
      upper['id'] = 'track-video-upper';
      upper['name'] = 'Video 2';
      upper['order'] = (video['order'] as int) + 1;
      upper['targeted'] = false;
      upper['items'] = [upperItem];
      for (final t in tracks) {
        if ((t['order'] as int) > (video['order'] as int)) {
          t['order'] = (t['order'] as int) + 1;
        }
      }
      tracks.insert(vi + 1, upper);
      seq['tracks'] = tracks;
      final p = ProjectDocument.fromJson(d);
      final h = History(p);
      final before = h.current;
      final after = h.apply(
        SetRasterEffectKeyframe('pip-upper', 'crop', Q.of(0), 'bottom', 0.75),
        edit,
      );
      expect(raster(after, 'pip-upper', Q.of(0))!['crop']!['bottom'], 0.75);
      expect(effectTypes(after, left), isEmpty);
      roundTrip(h, before, after);
    });
  });

  group('negative fail-closed matrix', () {
    test('CLIP_NOT_FOUND', () {
      expect(
        () => edit(
          dissolveFixture(),
          SetRasterEffectKeyframe('nope', 'crop', Q.of(0), 'left', 0.1),
        ),
        code('CLIP_NOT_FOUND'),
      );
      expect(
        () => edit(
          dissolveFixture(),
          RemoveRasterEffectKeyframe('nope', 'crop', Q.of(0), 'left'),
        ),
        code('CLIP_NOT_FOUND'),
      );
    });

    test('audio track clip refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
      final av = avFixture();
      final videoId =
          av.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final linked = edit(av, ExtractAudioClip(videoId, 'audio-stream'));
      final audioTrack = (linked.toJson()['sequences'][0]['tracks'] as List)
          .firstWhere((t) => t['kind'] == 'audio');
      final audioClip = audioTrack['items'][0]['id'] as String;
      expect(
        () => edit(
          linked,
          SetRasterEffectKeyframe(audioClip, 'crop', Q.of(0), 'left', 0.1),
        ),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => edit(
          linked,
          RemoveRasterEffectKeyframe(
            audioClip,
            'colorBasic',
            Q.of(0),
            'contrast',
          ),
        ),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      // Video clip in the same audio-bearing project still works.
      final ok = edit(
        linked,
        SetRasterEffectKeyframe(videoId, 'crop', Q.of(0), 'left', 0.1),
      );
      expect(effectTypes(ok, videoId), ['crop']);
    });

    test('caption track refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
      final d = dissolveFixture().toJson();
      final seq = d['sequences'][0] as Map<String, dynamic>;
      (seq['tracks'] as List).add({
        'id': 'track-caption-g14',
        'sequenceId': seq['id'],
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
          'id': 'caption-item',
          'trackId': 'track-caption-g14',
          'version': seq['version'],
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
      final cap = ProjectDocument.fromJson(d);
      expect(
        () => edit(
          cap,
          SetRasterEffectKeyframe('caption-item', 'crop', Q.of(0), 'left', 0.1),
        ),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => edit(
          cap,
          RemoveRasterEffectKeyframe('caption-item', 'crop', Q.of(0), 'left'),
        ),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });

    test('locked track and lockedFields refuse FIELD_LOCKED', () {
      for (final field in [
        '*',
        'effects',
        'effectIds',
        'effects.crop',
        'effectIds.x',
      ]) {
        final d = dissolveFixture().toJson();
        d['sequences'][0]['tracks'][0]['items'][0]['lockedFields'] = [field];
        final p = ProjectDocument.fromJson(d);
        expect(
          () => edit(
            p,
            SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.1),
          ),
          code('FIELD_LOCKED'),
          reason: field,
        );
      }
      final d = dissolveFixture().toJson();
      d['sequences'][0]['tracks'][0]['locked'] = true;
      final p = ProjectDocument.fromJson(d);
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.1),
        ),
        code('FIELD_LOCKED'),
      );
      final q = edit(
        dissolveFixture(),
        SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.1),
      );
      final dl = q.toJson();
      dl['sequences'][0]['tracks'][0]['locked'] = true;
      expect(
        () => edit(
          ProjectDocument.fromJson(dl),
          RemoveRasterEffectKeyframe(left, 'crop', Q.of(0), 'left'),
        ),
        code('FIELD_LOCKED'),
      );
    });

    test('time bounds and frame grid', () {
      final p = dissolveFixture(); // 1 s, 30 fps
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(-1, 30), 'left', 0.1),
        ),
        code('KEYFRAME_OUT_OF_RANGE'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(31, 30), 'left', 0.1),
        ),
        code('KEYFRAME_OUT_OF_RANGE'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(1, 60), 'left', 0.1),
        ),
        code('KEYFRAME_NOT_ON_FRAME'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(1), 'left', 0.1),
        ),
        returnsNormally,
      );
    });

    test('unsupported effectType / param / interpolation', () {
      final p = dissolveFixture();
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'opacity', Q.of(0), 'opacity', 0.5),
        ),
        code('RASTER_ANIMATION_NOT_IMPLEMENTED'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'transform2d', Q.of(0), 'scaleX', 1),
        ),
        code('RASTER_ANIMATION_NOT_IMPLEMENTED'),
      );
      expect(
        () => edit(p, RemoveRasterEffectKeyframe(left, 'lut', Q.of(0), 'left')),
        code('RASTER_ANIMATION_NOT_IMPLEMENTED'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'exposureStops', 0.5),
        ),
        code('RASTER_ANIMATION_NOT_IMPLEMENTED'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'colorBasic', Q.of(0), 'left', 0.5),
        ),
        code('RASTER_ANIMATION_NOT_IMPLEMENTED'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(
            left,
            'colorBasic',
            Q.of(0),
            'temperature',
            0.5,
          ),
        ),
        code('RASTER_ANIMATION_NOT_IMPLEMENTED'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(
            left,
            'crop',
            Q.of(0),
            'left',
            0.5,
            interpolation: 'bezier',
          ),
        ),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });

    test('value ranges and crossing crop edges', () {
      final p = dissolveFixture();
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 1.5),
        ),
        code('CROP_RANGE'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', -0.1),
        ),
        code('CROP_RANGE'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', double.nan),
        ),
        code('CROP_RANGE'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(
            left,
            'colorBasic',
            Q.of(0),
            'exposureStops',
            9,
          ),
        ),
        code('COLOR_BASIC_RANGE'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(left, 'colorBasic', Q.of(0), 'contrast', -1),
        ),
        code('COLOR_BASIC_RANGE'),
      );
      expect(
        () => edit(
          p,
          SetRasterEffectKeyframe(
            left,
            'colorBasic',
            Q.of(0),
            'saturation',
            double.infinity,
          ),
        ),
        code('COLOR_BASIC_RANGE'),
      );
      // left 0.6 against static right 0.5
      final q0 = edit(p, SetClipCrop(left, {...identityCrop, 'right': 0.5}));
      expect(
        () => edit(
          q0,
          SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.6),
        ),
        code('CROP_RANGE'),
      );
      // independent curves crossing at a keyframe time
      var q = edit(
        p,
        SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.1),
      );
      q = edit(q, SetRasterEffectKeyframe(left, 'crop', Q.of(1), 'left', 0.8));
      q = edit(q, SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'right', 0.9));
      final beforeHash = q.hash;
      expect(
        () => edit(
          q,
          SetRasterEffectKeyframe(left, 'crop', Q.of(1), 'right', 0.5),
        ),
        code('CROP_RANGE'),
      );
      expect(q.hash, beforeHash);
    });

    test('RASTER_KEYFRAME_LIMIT above 256', () {
      final raw = jsonDecode(
        File('fixtures/project/local-video.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      var p = ProjectDocument.fromJson(raw);
      final id =
          p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final dur = Q.fromJson(clip(p, id)['timelineRange']['duration']); // 3 s
      var count = 0;
      Object? err;
      outer:
      for (final prm in ['left', 'top', 'right', 'bottom']) {
        for (var f = 0; f <= 90; f++) {
          final t = Q.of(f, 30);
          if (t > dur) break;
          try {
            p = edit(
              p,
              SetRasterEffectKeyframe(
                id,
                'crop',
                t,
                prm,
                prm == 'right' || prm == 'bottom' ? 1 : 0,
              ),
            );
            count++;
          } on StudioException catch (e) {
            err = e.code;
            break outer;
          }
        }
      }
      expect(count, 256);
      expect(err, 'RASTER_KEYFRAME_LIMIT');
    });

    test('KEYFRAME_NOT_FOUND on remove', () {
      final p = dissolveFixture();
      expect(
        () =>
            edit(p, RemoveRasterEffectKeyframe(left, 'crop', Q.of(0), 'left')),
        code('KEYFRAME_NOT_FOUND'),
      );
      final q = edit(
        p,
        SetRasterEffectKeyframe(left, 'crop', Q.of(0), 'left', 0.2),
      );
      expect(
        () => edit(
          q,
          RemoveRasterEffectKeyframe(left, 'crop', Q.of(1, 2), 'left'),
        ),
        code('KEYFRAME_NOT_FOUND'),
      );
      expect(
        () => edit(q, RemoveRasterEffectKeyframe(left, 'crop', Q.of(0), 'top')),
        code('KEYFRAME_NOT_FOUND'),
      );
      expect(
        () => edit(
          q,
          RemoveRasterEffectKeyframe(left, 'colorBasic', Q.of(0), 'contrast'),
        ),
        code('KEYFRAME_NOT_FOUND'),
      );
    });
  });
}
