import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;
import 'multi_move_test.dart' as move;

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

var _serial = 0;
String newId() => 'crop-right-${_serial++}';

(ProjectDocument, String) sourceCue({Q? duration}) {
  final (base, video, _) = src.linked();
  final p = src.attachSource(base, video, duration: duration ?? Q.of(1));
  return (p, video);
}

Q q(Object? json) => Q.fromJson(json as Map<String, dynamic>);

Q anchorStart(ProjectDocument p, [String id = 'cue-1']) =>
    q(src.cueOf(p, id)['anchor']['range']['start']);
Q anchorDur(ProjectDocument p, [String id = 'cue-1']) =>
    q(src.cueOf(p, id)['anchor']['range']['duration']);

List<String> captionIds(ProjectDocument p) => [
  for (final c in p.toJson()['captions'] as List) c['id'] as String,
];

String sidecar(ProjectDocument p, CaptionFormat format) {
  final cues = (p.toJson()['captions'] as List)
      .map(
        (c) => CaptionCue.fromProjectJson(Map<String, dynamic>.from(c as Map)),
      )
      .toList();
  return CaptionFormats.export(
    CaptionStore(cues),
    format,
    fontPolicy: format == CaptionFormat.ass
        ? AssFontLayoutPolicy(
            requestedFontFamily: 'Noto Sans',
            availableFontFamilies: {'Noto Sans'},
          )
        : null,
  ).text;
}

ExplicitSourceCaptionCropResult crop(
  ProjectDocument p, {
  String id = 'cue-1',
  required Q start,
  required Q duration,
  bool confirmed = true,
}) => applyExplicitSourceCaptionCrop(
  p,
  captionId: id,
  removeStart: start,
  removeDuration: duration,
  confirmed: confirmed,
  newId: newId,
);

void main() {
  test('trimming the start keeps the end and reprojects the timeline', () {
    final (p, _) = sourceCue();
    final before = src.content(p);
    final r = crop(p, start: Q.of(0), duration: Q.of(1, 4));
    expect(r.applied, isTrue);
    expect(r.shape, ExplicitSourceCaptionCropShape.trimmedStart);
    expect(anchorStart(r.document), Q.of(1, 4));
    expect(anchorDur(r.document), Q.of(3, 4));
    expect(src.cueStart(r.document), Q.of(1, 4));
    expect(src.cueDur(r.document), Q.of(3, 4));
    expect(src.cueOf(r.document)['id'], 'cue-1');
    expect(src.cueOf(r.document)['text'], 'hello');
    expect(src.cueOf(r.document)['anchor']['kind'], 'source');
    expect(src.content(p), before);
  });

  test('trimming the end keeps the start', () {
    final (p, _) = sourceCue();
    final r = crop(p, start: Q.of(3, 4), duration: Q.of(1, 4));
    expect(r.shape, ExplicitSourceCaptionCropShape.trimmedEnd);
    expect(anchorStart(r.document), Q.of(0));
    expect(anchorDur(r.document), Q.of(3, 4));
    expect(src.cueStart(r.document), Q.of(0));
    expect(src.cueDur(r.document), Q.of(3, 4));
    expect(src.cueOf(r.document)['text'], 'hello');
  });

  test(
    'a removed interval past the caption window only counts its overlap',
    () {
      final (p, _) = sourceCue();
      final r = crop(p, start: Q.of(3, 4), duration: Q.of(2));
      expect(r.shape, ExplicitSourceCaptionCropShape.trimmedEnd);
      expect(anchorDur(r.document), Q.of(3, 4));
    },
  );

  test(
    'middle removal splits: left keeps id, right gets a new id, both keep text',
    () {
      final (p, _) = sourceCue();
      final r = crop(p, start: Q.of(1, 4), duration: Q.of(1, 4));
      expect(r.shape, ExplicitSourceCaptionCropShape.split);
      expect(captionIds(r.document), ['cue-1', r.rightCaptionId]);
      expect(r.rightCaptionId, isNot('cue-1'));
      expect(anchorStart(r.document), Q.of(0));
      expect(anchorDur(r.document), Q.of(1, 4));
      expect(src.cueStart(r.document), Q.of(0));
      expect(src.cueDur(r.document), Q.of(1, 4));
      final right = r.rightCaptionId!;
      expect(anchorStart(r.document, right), Q.of(1, 2));
      expect(anchorDur(r.document, right), Q.of(1, 2));
      expect(src.cueStart(r.document, right), Q.of(1, 2));
      expect(src.cueDur(r.document, right), Q.of(1, 2));
      for (final id in ['cue-1', right]) {
        final c = src.cueOf(r.document, id);
        expect(c['text'], 'hello');
        expect(c['language'], 'und');
        expect(c['manualFields'], ['text', 'timing']);
        expect(c['anchor']['kind'], 'source');
        expect(c['anchor']['clipId'], src.cueOf(p)['anchor']['clipId']);
      }
    },
  );

  test('covering the whole caption source window deletes it, and the input is the undo', () {
    final (p, _) = sourceCue();
    final before = src.content(p);
    final r = crop(p, start: Q.of(0), duration: Q.of(1));
    expect(r.shape, ExplicitSourceCaptionCropShape.croppedEmpty);
    expect(captionIds(r.document), isEmpty);
    expect(src.content(p), before);
    expect(captionIds(p), ['cue-1']);
  });

  test('undo of a split is the unchanged input: right piece absent, original restored', () {
    final (p, _) = sourceCue();
    final snapshot = jsonEncode(p.toJson());
    final r = crop(p, start: Q.of(1, 4), duration: Q.of(1, 4));
    expect(captionIds(r.document).length, 2);
    expect(jsonEncode(p.toJson()), snapshot);
  });

  test('no explicit confirmation is refused without writing', () {
    final (p, _) = sourceCue();
    final before = src.content(p);
    final r = crop(p, start: Q.of(0), duration: Q.of(1, 4), confirmed: false);
    expect(r.applied, isFalse);
    expect(r.refusal, ExplicitSourceCaptionCropRefusal.notConfirmed);
    expect(src.content(r.document), before);
  });

  test('a caption that is not source-anchored is refused', () {
    final (base, video, _) = src.linked();
    final p = move.change(
      base,
      SetCaptions(
        CaptionStore([
          CaptionCue('cue-abs', TimeRange(Q.of(0), Q.of(1, 2)), 'plain'),
        ]),
      ),
    );
    expect(src.cueOf(p, 'cue-abs')['anchor']['kind'], isNot('source'));
    final before = src.content(p);
    final r = crop(p, id: 'cue-abs', start: Q.of(0), duration: Q.of(1, 4));
    expect(r.applied, isFalse);
    expect(r.refusal, ExplicitSourceCaptionCropRefusal.notSourceAnchored);
    expect(src.content(r.document), before);
  });

  test('a non-linear host time map is refused with TIME_MAP_MISMATCH', () {
    final (p, video) = sourceCue();
    final d = p.toJson();
    final clip = src.clipOf(p, video);
    src.clipOf(ProjectDocument.fromJson(d), video);
    final tlDur = q(clip['timelineRange']['duration']);
    final srcDur = q(clip['sourceRange']['duration']);
    (d['sequences'][0]['tracks'] as List)
        .expand((t) => t['items'] as List)
        .singleWhere((c) => c['id'] == video)['timeMap'] = {
      'kind': 'piecewise',
      'interpolation': 'linear',
      'knots': [
        {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
        {'u': tlDur.toJson(), 'v': srcDur.toJson()},
      ],
    };
    final nonlinear = ProjectDocument.fromJson(d);
    final before = src.content(nonlinear);
    expect(
      () => crop(nonlinear, start: Q.of(0), duration: Q.of(1, 4)),
      code('TIME_MAP_MISMATCH'),
    );
    expect(src.content(nonlinear), before);
  });

  test(
    'a removed interval with non-positive duration is INVALID_TIME_RANGE',
    () {
      final (p, _) = sourceCue();
      final before = src.content(p);
      expect(
        () => crop(p, start: Q.of(0), duration: Q.of(0)),
        code('INVALID_TIME_RANGE'),
      );
      expect(
        () => crop(p, start: Q.of(1, 2), duration: Q.of(-1, 4)),
        code('INVALID_TIME_RANGE'),
      );
      expect(src.content(p), before);
    },
  );

  test(
    'no intersection is refused, unchanged, and not ANCHOR_OUT_OF_RANGE',
    () {
      final (p, _) = sourceCue();
      final before = src.content(p);
      final r = crop(p, start: Q.of(2), duration: Q.of(1, 2));
      expect(r.applied, isFalse);
      expect(r.refusal, ExplicitSourceCaptionCropRefusal.noSourceIntersection);
      expect(src.content(r.document), before);
      // Touching the window edge is still no intersection.
      final edge = crop(p, start: Q.of(1), duration: Q.of(1, 2));
      expect(
        edge.refusal,
        ExplicitSourceCaptionCropRefusal.noSourceIntersection,
      );
      Object? thrown;
      try {
        crop(p, start: Q.of(2), duration: Q.of(1, 2));
      } catch (e) {
        thrown = e;
      }
      expect(thrown, isNull);
    },
  );

  test('a locked caption track refuses with FIELD_LOCKED', () {
    final (p, _) = sourceCue();
    final d = p.toJson();
    for (final t in d['sequences'][0]['tracks'] as List) {
      if (t['kind'] == 'caption') t['locked'] = true;
    }
    final locked = ProjectDocument.fromJson(d);
    final before = src.content(locked);
    expect(
      () => crop(locked, start: Q.of(0), duration: Q.of(1, 4)),
      code('FIELD_LOCKED'),
    );
    expect(src.content(locked), before);
  });

  test('ordinary interval edit still refuses uncovering a source cue', () {
    final (base, video, _) = src.linked();
    final p = src.attachSource(base, video, start: Q.of(0), duration: Q.of(2));
    expect(
      () => move.change(
        p,
        RippleDeleteClips(const [], range: TimeRange(Q.of(1), Q.of(1))),
      ),
      code('ANCHOR_OUT_OF_RANGE'),
    );
  });

  test('sidecars follow the cropped timeline and drop a cropped-empty cue; input restores them', () {
    final (p, _) = sourceCue();
    final formats = [CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass];
    final original = {for (final f in formats) f: sidecar(p, f)};
    final trimmed = crop(p, start: Q.of(0), duration: Q.of(1, 2));
    expect(src.cueStart(trimmed.document), Q.of(1, 2));
    for (final f in formats) {
      final text = sidecar(trimmed.document, f);
      expect(text, contains('hello'));
      expect(text, isNot(original[f]));
    }
    expect(
      sidecar(trimmed.document, CaptionFormat.srt),
      contains('00:00:00,500 --> 00:00:01,000'),
    );
    expect(
      sidecar(trimmed.document, CaptionFormat.vtt),
      contains('00:00:00.500 --> 00:00:01.000'),
    );
    expect(
      sidecar(trimmed.document, CaptionFormat.ass),
      contains('0:00:00.50,0:00:01.00'),
    );

    final split = crop(p, start: Q.of(1, 4), duration: Q.of(1, 4));
    final srt = sidecar(split.document, CaptionFormat.srt);
    expect(srt, contains('00:00:00,000 --> 00:00:00,250'));
    expect(srt, contains('00:00:00,500 --> 00:00:01,000'));
    expect('hello'.allMatches(srt).length, 2);

    final empty = crop(p, start: Q.of(0), duration: Q.of(1));
    for (final f in formats) {
      expect(sidecar(empty.document, f), isNot(contains('hello')));
      expect(sidecar(p, f), original[f]);
    }
  });

  test('host rate 2 reprojects source offsets by dividing by the rate', () {
    final (base, video, _) = src.linked();
    final d = base.toJson();
    final clip = (d['sequences'][0]['tracks'] as List)
        .expand((t) => t['items'] as List)
        .singleWhere((c) => c['id'] == video);
    // Keep the source window inside the 3 s asset: timeline 3/2 s at rate 2.
    clip['timelineRange']['duration'] = Q.of(3, 2).toJson();
    clip['sourceRange']['duration'] = Q.of(3).toJson();
    clip['timeMap']['rate'] = Q.of(2).toJson();
    final fast = ProjectDocument.fromJson(d);
    final p = src.attachSource(fast, video, duration: Q.of(1));
    expect(anchorDur(p), Q.of(2));
    final r = crop(p, start: Q.of(0), duration: Q.of(1, 2));
    expect(r.shape, ExplicitSourceCaptionCropShape.trimmedStart);
    expect(anchorStart(r.document), Q.of(1, 2));
    expect(anchorDur(r.document), Q.of(3, 2));
    expect(src.cueStart(r.document), Q.of(1, 4));
    expect(src.cueDur(r.document), Q.of(3, 4));
  });

  test('host carrying studio.fx/speedCurve refuses SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE without mutating', () {
    final (p, video) = sourceCue();
    final hostClip = (p.toJson()['sequences'][0]['tracks'] as List)
        .expand((t) => t['items'] as List)
        .singleWhere((c) => c['id'] == video) as Map;
    final trDur = Q.fromJson(hostClip['timelineRange']['duration']);
    final withCurve = applyEdit(
      p,
      SetSpeedCurve(video, [
        SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
        SpeedCurvePoint(trDur, Q.of(1)),
      ]),
      nextVersion: (_) => '2',
      newId: newId,
    );
    final beforeJson = jsonEncode(withCurve.toJson());
    expect(
      () => crop(withCurve, start: Q.of(0), duration: Q.of(1, 4)),
      code(speedCurveEditRequiresConstantRate),
    );
    expect(
      () => applyEdit(
        withCurve,
        ExplicitSourceCaptionCrop(
          captionId: 'cue-1',
          removeStart: Q.of(0),
          removeDuration: Q.of(1, 4),
          confirmed: true,
        ),
        nextVersion: (_) => '3',
        newId: newId,
      ),
      code(speedCurveEditRequiresConstantRate),
    );
    expect(jsonEncode(withCurve.toJson()), beforeJson);

    // Clearing the speed curve restores constant-rate source crop.
    final curveFxId = ((withCurve.toJson()['effects'] as List).cast<Map>())
        .singleWhere((e) => e['type'] == speedCurveEffectType)['id'] as String;
    final cleared = applyEdit(
      withCurve,
      RemoveSpeedCurve(curveFxId),
      nextVersion: (_) => '4',
      newId: newId,
    );
    final res = crop(cleared, start: Q.of(0), duration: Q.of(1, 4));
    expect(res.applied, isTrue);
    expect(res.shape, ExplicitSourceCaptionCropShape.trimmedStart);
  });
}
