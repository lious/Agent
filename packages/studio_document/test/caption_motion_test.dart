import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

WordTimedCaption _cue({
  String id = 'c1',
  int startMs = 0,
  int endMs = 2000,
  String text = '你好世界',
  List<TimedWord>? words,
}) =>
    WordTimedCaption(
      id: id,
      startMs: startMs,
      endMs: endMs,
      text: text,
      words: words ??
          [
            TimedWord(text: '你好', startMs: startMs, endMs: startMs + 1000),
            TimedWord(text: '世界', startMs: startMs + 1000, endMs: endMs),
          ],
    );

CaptionMotionSpec _fullSpec() => CaptionMotionSpec(
      enter: CaptionMotionEnter(
        preset: 'fadeIn',
        durationMs: 400,
        easing: 'easeOut',
      ),
      exit: CaptionMotionExit(
        preset: 'fadeOut',
        durationMs: 300,
        easing: 'easeIn',
      ),
      loop: CaptionMotionLoop(
        preset: 'breathe',
        cycleMs: 1200,
        amplitudePermille: 60,
      ),
      wordHighlight: CaptionWordHighlight(mode: 'karaoke'),
    );

void main() {
  group('CaptionMotionSpec validation', () {
    test('accepts legal enter/exit/loop/wordHighlight', () {
      final spec = _fullSpec();
      expect(spec.enter.preset, 'fadeIn');
      expect(spec.exit.preset, 'fadeOut');
      expect(spec.loop.preset, 'breathe');
      expect(spec.wordHighlight.mode, 'karaoke');
    });

    test('allows all three slots set together including all none', () {
      final allNone = CaptionMotionSpec();
      expect(allNone.enter.preset, 'none');
      expect(allNone.exit.preset, 'none');
      expect(allNone.loop.preset, 'none');
      final all = _fullSpec();
      expect(all.enter.preset, isNot('none'));
      expect(all.exit.preset, isNot('none'));
      expect(all.loop.preset, isNot('none'));
    });

    test('rejects negative duration without clamping', () {
      expect(
        () => CaptionMotionEnter(preset: 'fadeIn', durationMs: -1),
        code('CAPTION_MOTION_INVALID'),
      );
    });

    test('rejects illegal preset and direction', () {
      expect(
        () => CaptionMotionEnter(preset: 'zoomIn', durationMs: 100),
        code('CAPTION_MOTION_INVALID'),
      );
      expect(
        () => CaptionMotionEnter(
          preset: 'slideIn',
          durationMs: 100,
          direction: 'diagonal',
        ),
        code('CAPTION_MOTION_INVALID'),
      );
      expect(
        () => CaptionMotionEnter(preset: 'fadeIn', durationMs: 100, direction: 'left'),
        code('CAPTION_MOTION_INVALID'),
      );
      expect(
        () => CaptionMotionExit(
          preset: 'slideOut',
          durationMs: 100,
          // missing direction
        ),
        code('CAPTION_MOTION_INVALID'),
      );
    });

    test('rejects illegal loop amplitude / cycle', () {
      expect(
        () => CaptionMotionLoop(
          preset: 'breathe',
          cycleMs: 0,
          amplitudePermille: 60,
        ),
        code('CAPTION_MOTION_INVALID'),
      );
      expect(
        () => CaptionMotionLoop(
          preset: 'breathe',
          cycleMs: 100,
          amplitudePermille: 900,
        ),
        code('CAPTION_MOTION_INVALID'),
      );
    });
  });

  group('legacy captionStyle mapping', () {
    test('karaoke → wordHighlight karaoke', () {
      final s = mapLegacyCaptionStyle('karaoke', captionDurationMs: 1500);
      expect(s.wordHighlight.mode, 'karaoke');
      expect(s.enter.preset, 'none');
      expect(s.exit.preset, 'none');
      expect(s.loop.preset, 'none');
    });

    test('bounce → wordHighlight bounce', () {
      final s = mapLegacyCaptionStyle('bounce', captionDurationMs: 1500);
      expect(s.wordHighlight.mode, 'bounce');
    });

    test('typewriter → enter typewriter for full D', () {
      final s = mapLegacyCaptionStyle('typewriter', captionDurationMs: 1500);
      expect(s.enter.preset, 'typewriter');
      expect(s.enter.durationMs, 1500);
      expect(s.exit.preset, 'none');
      expect(s.loop.preset, 'none');
      expect(s.wordHighlight.mode, 'none');
    });

    test('mapping does not mutate a professional map (no write-back)', () {
      final professional = <String, dynamic>{
        'clips': {
          'clipA': {'captionStyle': 'karaoke'},
        },
      };
      final before = Map<String, dynamic>.from(professional);
      mapLegacyCaptionStyle('karaoke', captionDurationMs: 1000);
      expect(professional, before);
      expect(professional.containsKey('captionMotion'), isFalse);
    });
  });

  group('JSON codec byCaptionId', () {
    test('roundtrips schema v2 and byCaptionId', () {
      final doc = CaptionMotionDocument(
        byCaptionId: {
          'cue-a': _fullSpec(),
          'cue-b': CaptionMotionSpec(
            enter: CaptionMotionEnter(
              preset: 'slideIn',
              durationMs: 200,
              direction: 'left',
            ),
          ),
        },
      );
      final json = doc.toJson();
      expect(json['schema'], 'studio.captionMotion.v2');
      expect(json.containsKey('byClipId'), isFalse);
      expect(json.containsKey('burnIn'), isFalse);
      final back = CaptionMotionDocument.fromJson(
        Map<String, dynamic>.from(json),
      );
      expect(back.byCaptionId.keys.toSet(), {'cue-a', 'cue-b'});
      expect(back.byCaptionId['cue-a']!.enter.preset, 'fadeIn');
      expect(back.byCaptionId['cue-b']!.enter.direction, 'left');
    });

    test('read/write under professional without byClipId or burnIn', () {
      final professional = <String, dynamic>{'clips': {}};
      final written = writeCaptionMotion(
        professional,
        CaptionMotionDocument(byCaptionId: {'x': _fullSpec()}),
      );
      expect(written['captionMotion'], isA<Map>());
      final motion = written['captionMotion'] as Map;
      expect(motion['schema'], 'studio.captionMotion.v2');
      expect(motion.containsKey('byClipId'), isFalse);
      expect(motion.containsKey('burnIn'), isFalse);
      final read = readCaptionMotion(written);
      expect(read.byCaptionId['x']!.loop.preset, 'breathe');
    });

    test('same clip multiple captions stay independent', () {
      final doc = CaptionMotionDocument(
        byCaptionId: {
          'clip1-cue1': CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 100),
          ),
          'clip1-cue2': CaptionMotionSpec(
            exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 200),
          ),
        },
      );
      expect(doc.byCaptionId['clip1-cue1']!.enter.preset, 'fadeIn');
      expect(doc.byCaptionId['clip1-cue1']!.exit.preset, 'none');
      expect(doc.byCaptionId['clip1-cue2']!.enter.preset, 'none');
      expect(doc.byCaptionId['clip1-cue2']!.exit.preset, 'fadeOut');
      final updated = doc.upsert(
        'clip1-cue1',
        CaptionMotionSpec(
          loop: CaptionMotionLoop(
            preset: 'sway',
            cycleMs: 500,
            amplitudePermille: 40,
          ),
        ),
      );
      expect(updated.byCaptionId['clip1-cue2']!.exit.preset, 'fadeOut');
      expect(updated.byCaptionId['clip1-cue1']!.loop.preset, 'sway');
    });

    test('rejects byClipId and burnIn keys', () {
      expect(
        () => CaptionMotionDocument.fromJson({
          'schema': 'studio.captionMotion.v2',
          'byClipId': {},
        }),
        code('CAPTION_MOTION_INVALID'),
      );
      expect(
        () => CaptionMotionDocument.fromJson({
          'schema': 'studio.captionMotion.v2',
          'byCaptionId': {},
          'burnIn': true,
        }),
        code('CAPTION_MOTION_INVALID'),
      );
    });
  });

  group('split inheritance and undo', () {
    test('right segment inherits a copy of left motion', () {
      final left = _fullSpec();
      final doc = CaptionMotionDocument(byCaptionId: {'left': left});
      final after = inheritMotionOnCaptionSplit(
        doc,
        leftId: 'left',
        rightId: 'right',
      );
      expect(after.byCaptionId['left']!.enter.preset, 'fadeIn');
      expect(after.byCaptionId['right']!.enter.preset, 'fadeIn');
      expect(after.byCaptionId['right']!.loop.amplitudePermille, 60);
      // Independent after inherit: changing right does not change left.
      final changed = after.upsert(
        'right',
        CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'scaleIn', durationMs: 50),
        ),
      );
      expect(changed.byCaptionId['left']!.enter.preset, 'fadeIn');
      expect(changed.byCaptionId['right']!.enter.preset, 'scaleIn');
    });

    test('undo split drops byCaptionId[rightId] without orphan left', () {
      final doc = inheritMotionOnCaptionSplit(
        CaptionMotionDocument(byCaptionId: {'left': _fullSpec()}),
        leftId: 'left',
        rightId: 'right',
      );
      final undone = undoMotionInheritanceOnCaptionSplit(
        doc,
        rightId: 'right',
      );
      expect(undone.byCaptionId.containsKey('right'), isFalse);
      expect(undone.byCaptionId['left']!.enter.preset, 'fadeIn');
      final orphans = diagnoseCaptionMotionOrphans(undone, ['left']);
      expect(orphans, isEmpty);
    });
  });

  group('orphan diagnostics', () {
    test('reports missing cue ids and does not delete', () {
      final doc = CaptionMotionDocument(
        byCaptionId: {
          'alive': _fullSpec(),
          'ghost': CaptionMotionSpec(),
        },
      );
      final tips = diagnoseCaptionMotionOrphans(doc, ['alive']);
      expect(tips, ['captionMotionOrphanCaption:ghost']);
      expect(doc.byCaptionId.containsKey('ghost'), isTrue);
    });
  });

  group('duration rules', () {
    test('Ein+Eout <= D keeps requested durations', () {
      final timing = resolveCaptionMotionTiming(
        CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 400),
          exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 300),
        ),
        1000,
      );
      expect(timing.enterMs, 400);
      expect(timing.exitMs, 300);
      expect(timing.holdMs, 300);
      expect(timing.scaled, isFalse);
      expect(timing.tips, isEmpty);
    });

    test('Ein+Eout > D scales with integer formula and tip', () {
      final timing = resolveCaptionMotionTiming(
        CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 600),
          exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 400),
        ),
        500,
      );
      // Ein = 600 * 500 ~/ 1000 = 300; Eout = 200
      expect(timing.enterMs, 300);
      expect(timing.exitMs, 200);
      expect(timing.holdMs, 0);
      expect(timing.scaled, isTrue);
      expect(timing.tips, ['captionMotionDurationScaled']);
    });

    test('none slots count as zero duration', () {
      final timing = resolveCaptionMotionTiming(
        CaptionMotionSpec(
          enter: CaptionMotionEnter.none(),
          exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 200),
        ),
        100,
      );
      // 0+200 > 100 → scale: Ein=0, Eout=100
      expect(timing.enterMs, 0);
      expect(timing.exitMs, 100);
      expect(timing.scaled, isTrue);
    });
  });

  group('CaptionMotionSampler', () {
    const sampler = CaptionMotionSampler();
    const canvas = CaptionCanvas(widthPx: 1920, heightPx: 1080, captionHeightPx: 48);

    test('window boundaries: 0 enter, Ein hold, exitStart exit, D after', () {
      final spec = CaptionMotionSpec(
        enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 400),
        exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 300),
      );
      final cue = _cue(endMs: 1000, words: const []);
      // D=1000ms → 1_000_000 us
      final at0 = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 0,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(at0.window, 'enter');
      expect(at0.opacityPermille, 0);

      final atEin = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 400000,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(atEin.window, 'hold');
      expect(atEin.opacityPermille, 1000);

      // exit window (D-Eout, D] → after 700ms
      final inExit = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 850000,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(inExit.window, 'exit');
      expect(inExit.opacityPermille, lessThan(1000));

      final atEnd = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 1000000,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(atEnd.window, 'exit');
      expect(atEnd.opacityPermille, 0);
    });

    test('loop only runs in hold window', () {
      final spec = CaptionMotionSpec(
        enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 200),
        exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 200),
        loop: CaptionMotionLoop(
          preset: 'sway',
          cycleMs: 400,
          amplitudePermille: 50,
        ),
      );
      final cue = _cue(endMs: 1000, words: const []);
      final hold = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 500000,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(hold.window, 'hold');
      // phase 300ms into cycle → non-zero rotation likely
      expect(hold.rotationMilliDeg, isNot(0));

      final enter = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 100000,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(enter.window, 'enter');
      expect(enter.rotationMilliDeg, 0);
    });

    test('same input twice yields identical integer frame', () {
      final spec = _fullSpec();
      final cue = _cue();
      CaptionMotionFrame once() => sampler.sample(
            spec: spec,
            caption: cue,
            localTimeUs: 750000,
            captionDurationUs: 2000000,
            canvas: canvas,
          );
      final a = once();
      final b = once();
      expect(a.toJson(), b.toJson());
    });

    test('bounce word highlight scales active word to 1200', () {
      final spec = mapLegacyCaptionStyle('bounce', captionDurationMs: 2000);
      final cue = _cue();
      final frame = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 500000, // in first word
        captionDurationUs: 2000000,
        canvas: canvas,
      );
      expect(frame.units[0].colorRole, 'highlight');
      expect(frame.units[0].scalePermille, 1200);
      expect(frame.units[1].colorRole, 'unread');
    });

    test('typewriter reveals units over enter window', () {
      final spec = mapLegacyCaptionStyle('typewriter', captionDurationMs: 1000);
      final cue = WordTimedCaption(
        id: 'tw',
        startMs: 0,
        endMs: 1000,
        text: 'ABCD',
        words: const [],
      );
      final early = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 100000,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(early.window, 'enter');
      expect(early.units.where((u) => u.visible).length, lessThan(4));
      final late = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 999000,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(late.units.where((u) => u.visible).length, 4);
    });

    test('scaled timing exposes tip via frame.timing', () {
      final spec = CaptionMotionSpec(
        enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 800),
        exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 800),
      );
      final cue = _cue(endMs: 500, words: const []);
      final frame = sampler.sample(
        spec: spec,
        caption: cue,
        localTimeUs: 0,
        captionDurationUs: 500000,
        canvas: canvas,
      );
      expect(frame.timing.scaled, isTrue);
      expect(frame.timing.tips, contains('captionMotionDurationScaled'));
      expect(frame.timing.holdMs, 0);
    });
  });
}
