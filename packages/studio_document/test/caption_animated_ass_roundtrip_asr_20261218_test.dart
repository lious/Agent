import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;

var _seq = 100;

ProjectDocument _baseProject() => src.linked().$1;

AssFontLayoutPolicy _policy() => AssFontLayoutPolicy(
  requestedFontFamily: 'StudioTestNoto',
  availableFontFamilies: const {'StudioTestNoto'},
  fallbackFontFamilies: const ['StudioTestNoto'],
  playResX: 1920,
  playResY: 1080,
);

bool _withinCentisecond(Q actual, Q expected) {
  final diff = actual - expected;
  return diff >= Q.of(-1, 100) && diff <= Q.of(1, 100);
}


ProjectDocument _apply(ProjectDocument d, EditOperation op) => applyEdit(
  d,
  op,
  newId: () => 'id-${_seq++}',
  nextVersion: (_) => '${_seq++}',
);

void main() {
  group(
    'Batch 2 Slice 2: animated ASS export -> re-import roundtrip & honest warnings',
    () {
      test(
        'preserves emoji, RTL, multiline, braces/backslashes, and non-integer 29.97fps timecodes while warning ASS_OVERRIDE_DROPPED and ASS_STYLE_FONT_NOT_RENDERED',
        () {
          final start1 = Q.of(1001, 1000);
          final dur1 = Q.of(25025, 10000);
          final start2 = Q.of(4004, 1000);
          final dur2 = Q.of(15015, 10000);
          final start3 = Q.of(6006, 1000);
          final dur3 = Q.of(2002, 1000);

          final cue1 = CaptionCue(
            'c-fade',
            TimeRange(start1, dur1),
            '你好🙂👨‍👩‍👧‍👦 مرحبا שלום\nline2',
            manualFields: {'text', 'timing'},
          );
          final cue2 = CaptionCue(
            'c-slide',
            TimeRange(start2, dur2),
            r'escape {braces} & \backslash',
            manualFields: {'text'},
          );
          final cue3 = CaptionCue(
            'c-scale',
            TimeRange(start3, dur3),
            '缩放动效\n第二行',
          );

          var doc = _apply(
            _baseProject(),
            SetCaptions(CaptionStore([cue1, cue2, cue3])),
          );
          doc = _apply(
            doc,
            SetCaptionMotion(
              captionId: 'c-fade',
              spec: CaptionMotionSpec(
                enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 250),
                exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 250),
              ),
            ),
          );
          doc = _apply(
            doc,
            SetCaptionMotion(
              captionId: 'c-slide',
              spec: CaptionMotionSpec(
                enter: CaptionMotionEnter(
                  preset: 'slideIn',
                  durationMs: 300,
                  direction: 'left',
                ),
              ),
            ),
          );
          doc = _apply(
            doc,
            SetCaptionMotion(
              captionId: 'c-scale',
              spec: CaptionMotionSpec(
                enter: CaptionMotionEnter(preset: 'scaleIn', durationMs: 300),
              ),
            ),
          );

          final exported = exportAnimatedAss(doc, fontPolicy: _policy());
          expect(exported.text, contains(r'{\fad(250,250)}'));
          expect(exported.text, contains(r'{\move('));
          expect(
            exported.text,
            contains(r'{\fscx80\fscy80\t(0,300,\fscx100\fscy100)}'),
          );

          // Re-import the animated ASS sidecar via CaptionFormats.decode.
          final decoded = CaptionFormats.decode(exported.text, CaptionFormat.ass);
          expect(decoded.warnings, contains('ASS_OVERRIDE_DROPPED'));
          expect(decoded.warnings, contains('ASS_STYLE_FONT_NOT_RENDERED'));

          final cues = decoded.captions.cues;
          expect(cues.length, 3);
          expect(cues[0].text, '你好🙂👨‍👩‍👧‍👦 مرحبا שלום\nline2');
          expect(cues[1].text, r'escape {braces} & \backslash');
          expect(cues[2].text, '缩放动效\n第二行');

          // ASS clock has centisecond (1/100 s) resolution: verify each non-integer
          // 29.97fps boundary roundtrips within 1 centisecond.
          expect(_withinCentisecond(cues[0].range.start, start1), isTrue);
          expect(_withinCentisecond(cues[0].range.end, start1 + dur1), isTrue);
          expect(_withinCentisecond(cues[1].range.start, start2), isTrue);
          expect(_withinCentisecond(cues[1].range.end, start2 + dur2), isTrue);
          expect(_withinCentisecond(cues[2].range.start, start3), isTrue);
          expect(_withinCentisecond(cues[2].range.end, start3 + dur3), isTrue);
        },
      );
    },
  );

  group(
    'Batch 2 Slice 2: ASR automatic update protection & motion preservation',
    () {
      test(
        'refuses automatic ASR overwrites on manualFields and preserves saved studio.caption_motion.v2 across caption edits',
        () {
          final manualCue = CaptionCue(
            'cap-manual',
            TimeRange(Q.of(1, 1), Q.of(2, 1)),
            '用户手改台词',
            manualFields: {'text', 'timing'},
          );
          final autoCue = CaptionCue(
            'cap-auto',
            TimeRange(Q.of(4, 1), Q.of(2, 1)),
            '初始自动识别',
          );

          var doc = _apply(
            _baseProject(),
            SetCaptions(CaptionStore([manualCue, autoCue])),
          );
          doc = _apply(
            doc,
            SetCaptionMotion(
              captionId: 'cap-manual',
              spec: CaptionMotionSpec(
                enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300),
                exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 300),
              ),
            ),
          );

          // Automatic ASR text and timing overwrites on manual cue are refused.
          expect(
            () => manualCue.editText('ASR 覆盖文本', automatic: true),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'MANUAL_FIELD_LOCKED',
              ),
            ),
          );
          expect(
            () => manualCue.trim(
              TimeRange(Q.of(1, 1), Q.of(1, 1)),
              automatic: true,
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'MANUAL_FIELD_LOCKED',
              ),
            ),
          );

          // Updating an unrelated automatic cue keeps both manual cue and its
          // studio.caption_motion.v2 specification intact.
          final updatedAuto = autoCue.editText('ASR 修订文本', automatic: true);
          expect(updatedAuto.text, 'ASR 修订文本');
          expect(updatedAuto.manualFields, isEmpty);

          final nextDoc = _apply(
            doc,
            SetCaptions(CaptionStore([manualCue, updatedAuto])),
          );
          final motion = readProjectCaptionMotion(nextDoc.toJson());
          expect(motion.byCaptionId.containsKey('cap-manual'), isTrue);
          expect(motion.byCaptionId['cap-manual']!.enter.preset, 'fadeIn');
          expect(motion.byCaptionId['cap-manual']!.exit.preset, 'fadeOut');

          final reExported = exportAnimatedAss(nextDoc, fontPolicy: _policy());
          expect(reExported.text, contains(r'{\fad(300,300)}用户手改台词'));
          expect(reExported.text, contains('ASR 修订文本'));
        },
      );
    },
  );
}
