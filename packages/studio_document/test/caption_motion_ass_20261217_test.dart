import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;

var _seq = 100;
String nextVer(String _) => '${_seq++}';
String nextId() => 'id-${_seq++}';

AssFontLayoutPolicy defaultPolicy({
  String requested = 'Noto Sans',
  Set<String> available = const {'Noto Sans'},
  List<String> fallbacks = const ['DejaVu Sans'],
}) => AssFontLayoutPolicy(
  requestedFontFamily: requested,
  fallbackFontFamilies: fallbacks,
  availableFontFamilies: available,
  playResX: 1920,
  playResY: 1080,
);

ProjectDocument projectWithCues(List<CaptionCue> cues) {
  final (base, _, _) = src.linked();
  return applyEdit(
    base,
    SetCaptions(CaptionStore(cues)),
    nextVersion: nextVer,
    newId: nextId,
  );
}

void main() {
  test('static equivalence: no motion or all-none matches CaptionFormats.export byte-for-byte', () {
    final cue = CaptionCue(
      'cue-1',
      TimeRange(Q.of(1001, 30000), Q.of(2)),
      '你好🙂\nשלום {escaped}\\line',
      manualFields: const {'text', 'timing'},
    );
    final p0 = projectWithCues([cue]);
    final policy = defaultPolicy();
    final staticOut = CaptionFormats.export(
      CaptionStore([cue]),
      CaptionFormat.ass,
      fontPolicy: policy,
    );
    final animatedNoMotion = exportAnimatedAss(p0, fontPolicy: policy);
    expect(animatedNoMotion.text, staticOut.text);
    expect(animatedNoMotion.warnings, staticOut.warnings);

    // Explicit all-none spec also matches static ASS byte-for-byte.
    final pNone = applyEdit(
      p0,
      SetCaptionMotion(captionId: 'cue-1', spec: CaptionMotionSpec()),
      nextVersion: nextVer,
      newId: nextId,
    );
    final animatedNone = exportAnimatedAss(pNone, fontPolicy: policy);
    expect(animatedNone.text, staticOut.text);
  });

  test('safe override tags: fadeIn/fadeOut, slideIn, scaleIn, and duration scaling warning', () {
    final c1 = CaptionCue('c1', TimeRange(Q.of(0), Q.of(2)), 'Fade line');
    final c2 = CaptionCue('c2', TimeRange(Q.of(2), Q.of(2)), 'Slide line');
    final c3 = CaptionCue('c3', TimeRange(Q.of(4), Q.of(1, 2)), 'Scale short');
    var p = projectWithCues([c1, c2, c3]);

    p = applyEdit(
      p,
      SetCaptionMotion(
        captionId: 'c1',
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300),
          exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 250),
        ),
      ),
      nextVersion: nextVer,
      newId: nextId,
    );
    p = applyEdit(
      p,
      SetCaptionMotion(
        captionId: 'c2',
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(
            preset: 'slideIn',
            durationMs: 400,
            direction: 'left',
          ),
        ),
      ),
      nextVersion: nextVer,
      newId: nextId,
    );
    // c3 duration = 500ms, enter(400) + exit(400) = 800ms -> scaled to 250 + 250
    p = applyEdit(
      p,
      SetCaptionMotion(
        captionId: 'c3',
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'scaleIn', durationMs: 400),
          exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 400),
        ),
      ),
      nextVersion: nextVer,
      newId: nextId,
    );

    final res = exportAnimatedAss(p, fontPolicy: defaultPolicy());
    expect(res.text, contains(r'{\fad(300,250)}Fade line'));
    expect(res.text, contains(r'{\move(576,1070,960,1070,0,400)}Slide line'));
    expect(
      res.text,
      contains(r'{\fad(0,250)\fscx80\fscy80\t(0,250,\fscx100\fscy100)}Scale short'),
    );
    expect(res.warnings, contains(kCaptionMotionDurationScaled));
    expect(
      res.warnings.where((w) => w.startsWith(kAssMotionDegradedPrefix)),
      isEmpty,
    );
  });

  test('honest degradation warnings for bounceIn, typewriter, loop, dual slide, and orphan keys', () {
    final c1 = CaptionCue('c1', TimeRange(Q.of(0), Q.of(2)), 'Dual slide + loop');
    final c2 = CaptionCue('c2', TimeRange(Q.of(2), Q.of(2)), 'Typewriter');
    var p = projectWithCues([c1, c2]);

    p = applyEdit(
      p,
      SetCaptionMotion(
        captionId: 'c1',
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'slideIn', durationMs: 300, direction: 'up'),
          exit: CaptionMotionExit(preset: 'slideOut', durationMs: 300, direction: 'down'),
          loop: CaptionMotionLoop(preset: 'breathe', cycleMs: 800, amplitudePermille: 120),
        ),
      ),
      nextVersion: nextVer,
      newId: nextId,
    );
    p = applyEdit(
      p,
      SetCaptionMotion(
        captionId: 'c2',
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'typewriter', durationMs: 500),
          wordHighlight: CaptionWordHighlight(mode: 'karaoke'),
        ),
      ),
      nextVersion: nextVer,
      newId: nextId,
    );

    // Inject an orphan motion key directly via writeProjectCaptionMotion.
    final raw = p.toJson();
    final curDoc = readProjectCaptionMotion(raw);
    final withOrphan = ProjectDocument.fromJson(
      writeProjectCaptionMotion(
        raw,
        CaptionMotionDocument(
          byCaptionId: {
            ...curDoc.byCaptionId,
            'deleted-cue': CaptionMotionSpec(
              enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 200),
            ),
          },
        ),
      ),
    );

    final res = exportAnimatedAss(withOrphan, fontPolicy: defaultPolicy());
    expect(res.text, contains(r'{\move(960,935,960,1070,0,300)}Dual slide + loop'));
    expect(res.warnings, contains('${kAssMotionDegradedPrefix}c1:slideOut'));
    expect(res.warnings, contains('${kAssMotionDegradedPrefix}c1:breathe'));
    expect(res.warnings, contains('${kAssMotionDegradedPrefix}c2:typewriter'));
    expect(res.warnings, contains('${kAssMotionDegradedPrefix}c2:wordHighlight.karaoke'));
    expect(res.warnings, contains('${kCaptionMotionOrphanPrefix}deleted-cue'));
  });

  test('font policy required, font substitution warning, and muted caption track still exported', () {
    final cue = CaptionCue('c1', TimeRange(Q.of(0), Q.of(1)), 'Muted cue');
    var p = projectWithCues([cue]);

    // Missing font policy refused.
    expect(
      () => exportAnimatedAss(p, fontPolicy: null),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'ASS_EXPORT_FONT_POLICY_REQUIRED',
        ),
      ),
    );

    // Mute caption track -> sidecar export MUST still include the cue.
    final capTrackId = ((p.toJson()['sequences'] as List).first['tracks'] as List)
        .firstWhere((t) => t['kind'] == 'caption')['id'] as String;
    p = applyEdit(
      p,
      SetVisualTrackMuteSolo(capTrackId, muted: true, solo: false),
      nextVersion: nextVer,
      newId: nextId,
    );

    final res = exportAnimatedAss(
      p,
      fontPolicy: defaultPolicy(
        requested: 'MissingFont',
        available: const {'DejaVu Sans'},
        fallbacks: const ['DejaVu Sans'],
      ),
    );
    expect(res.text, contains('Muted cue'));
    expect(res.text, contains('Style: Default,DejaVu Sans,'));
    expect(
      res.warnings.any((w) => w.startsWith('ASS_FONT_SUBSTITUTED:')),
      isTrue,
    );
  });
}
