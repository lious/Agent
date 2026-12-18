import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;

var _seq = 500;

ProjectDocument _baseProject() => src.linked().$1;

ProjectDocument _apply(ProjectDocument d, EditOperation op) => applyEdit(
  d,
  op,
  newId: () => 'id-${_seq++}',
  nextVersion: (_) => '${_seq++}',
);

AssFontLayoutPolicy _policy({
  String requested = 'StudioTestNoto',
  Set<String> available = const {'StudioTestNoto'},
  List<String> fallbacks = const ['StudioTestNoto'],
  Map<String, Set<String>> scriptCoverage = const {},
}) => AssFontLayoutPolicy(
  requestedFontFamily: requested,
  availableFontFamilies: available,
  fallbackFontFamilies: fallbacks,
  scriptCoverage: scriptCoverage,
  playResX: 1920,
  playResY: 1080,
);

void main() {
  group(
    'Batch 3: SRT/VTT/ASS sidecar degradation warnings, font fallback, and overlap diagnostics',
    () {
      test(
        'exportCaptionSidecar emits honest motion and font-policy drop warnings for SRT, VTT, and static ASS, while animated ASS delegates to exportAnimatedAss',
        () {
          final cue1 = CaptionCue(
            'c-1',
            TimeRange(Q.of(1, 1), Q.of(2, 1)),
            'Hello 🙂',
          );
          final cue2 = CaptionCue(
            'c-2',
            TimeRange(Q.of(4, 1), Q.of(2, 1)),
            'Plain line',
          );
          var doc = _apply(
            _baseProject(),
            SetCaptions(CaptionStore([cue1, cue2])),
          );
          doc = _apply(
            doc,
            SetCaptionMotion(
              captionId: 'c-1',
              spec: CaptionMotionSpec(
                enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300),
              ),
            ),
          );

          final policy = _policy();

          // 1) SRT with motion + explicit fontPolicy
          final srt = exportCaptionSidecar(
            doc,
            CaptionFormat.srt,
            fontPolicy: policy,
          );
          expect(srt.text, contains('Hello 🙂'));
          expect(srt.text, contains('00:00:01,000 --> 00:00:03,000'));
          expect(
            srt.warnings,
            contains('${kCaptionMotionDroppedForFormatPrefix}srt:c-1'),
          );
          expect(
            srt.warnings,
            contains('${kCaptionStyleFontDroppedForFormatPrefix}srt'),
          );
          expect(
            srt.warnings.any((w) => w.endsWith(':c-2')),
            isFalse,
            reason: 'c-2 has no motion preset and must not emit motion drop',
          );

          // 2) VTT without fontPolicy
          final vtt = exportCaptionSidecar(doc, CaptionFormat.vtt);
          expect(vtt.text, startsWith('WEBVTT'));
          expect(
            vtt.warnings,
            contains('${kCaptionMotionDroppedForFormatPrefix}vtt:c-1'),
          );
          expect(
            vtt.warnings.any(
              (w) => w.startsWith(kCaptionStyleFontDroppedForFormatPrefix),
            ),
            isFalse,
          );

          // 3) Static ASS (includeMotion: false) warns motion dropped
          final staticAss = exportCaptionSidecar(
            doc,
            CaptionFormat.ass,
            fontPolicy: policy,
            includeMotion: false,
          );
          expect(staticAss.text, contains('[V4+ Styles]'));
          expect(staticAss.text, isNot(contains(r'\fad(')));
          expect(
            staticAss.warnings,
            contains('${kCaptionMotionDroppedForFormatPrefix}ass_static:c-1'),
          );

          // 4) Animated ASS (includeMotion: true) matches exportAnimatedAss
          final animAss = exportCaptionSidecar(
            doc,
            CaptionFormat.ass,
            fontPolicy: policy,
            includeMotion: true,
          );
          final directAnim = exportAnimatedAss(doc, fontPolicy: policy);
          expect(animAss.text, equals(directAnim.text));
          expect(animAss.warnings, equals(directAnim.warnings));
        },
      );

      test(
        'font fallback, script coverage substitution, coverage unavailable, and unavailable font refusal produce accurate warnings and descriptions',
        () {
          final cue = CaptionCue(
            'c-font',
            TimeRange(Q.of(1, 1), Q.of(2, 1)),
            '你好🙂 مرحبا',
          );
          final doc = _apply(_baseProject(), SetCaptions(CaptionStore([cue])));

          // Missing requested font -> fallback substitution
          final subPolicy = _policy(
            requested: 'MissingBrandFont',
            available: const {'FallbackNoto'},
            fallbacks: const ['FallbackNoto'],
          );
          final subExport = exportCaptionSidecar(
            doc,
            CaptionFormat.ass,
            fontPolicy: subPolicy,
          );
          expect(
            subExport.warnings,
            contains('ASS_FONT_SUBSTITUTED:MissingBrandFont->FallbackNoto'),
          );
          expect(subExport.warnings, contains('ASS_LAYOUT_MAY_CHANGE'));

          // Script coverage substitution (primary lacks Han/Arab/Zsye)
          final covPolicy = _policy(
            requested: 'LatinOnly',
            available: const {'LatinOnly', 'FullUnicodeNoto'},
            fallbacks: const ['FullUnicodeNoto'],
            scriptCoverage: const {
              'LatinOnly': {'Latn'},
              'FullUnicodeNoto': {'Latn', 'Han', 'Arab', 'Zsye'},
            },
          );
          final covExport = exportCaptionSidecar(
            doc,
            CaptionFormat.ass,
            fontPolicy: covPolicy,
          );
          expect(
            covExport.warnings.any(
              (w) => w.startsWith(
                'ASS_FONT_COVERAGE_SUBSTITUTED:LatinOnly->FullUnicodeNoto:',
              ),
            ),
            isTrue,
          );
          expect(covExport.warnings, contains('ASS_LAYOUT_MAY_CHANGE'));

          // Coverage unavailable refuses ASS_FONT_COVERAGE_UNAVAILABLE
          final noCovPolicy = _policy(
            requested: 'LatinOnly',
            available: const {'LatinOnly'},
            fallbacks: const [],
            scriptCoverage: const {
              'LatinOnly': {'Latn'},
            },
          );
          expect(
            () => exportCaptionSidecar(
              doc,
              CaptionFormat.ass,
              fontPolicy: noCovPolicy,
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'ASS_FONT_COVERAGE_UNAVAILABLE',
              ),
            ),
          );

          // Unavailable font refuses ASS_FONT_UNAVAILABLE
          final unavailablePolicy = _policy(
            requested: 'GhostFont',
            available: const {'OtherFont'},
            fallbacks: const ['AlsoMissing'],
          );
          expect(
            () => exportCaptionSidecar(
              doc,
              CaptionFormat.ass,
              fontPolicy: unavailablePolicy,
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'ASS_FONT_UNAVAILABLE',
              ),
            ),
          );

          final merged = <String>{...subExport.warnings, ...covExport.warnings};
          final described = describeCaptionSidecarWarnings(merged);
          expect(described.length, equals(merged.length));
          expect(described.any((s) => s.contains('字体回退替换')), isTrue);
          expect(described.any((s) => s.contains('字形覆盖不足')), isTrue);
        },
      );

      test(
        'diagnoseCaptionOverlaps detects exact rational Q overlaps at 29.97fps without false positives on exact adjacency while CaptionStore remains fail-closed',
        () {
          // 29.97fps frame duration = 1001 / 30000 seconds
          Q f(int frames) => Q.of(frames * 1001, 30000);

          final a = CaptionCue('c-a', TimeRange(f(0), f(30)), 'A'); // [0, 30)
          final b = CaptionCue('c-b', TimeRange(f(30), f(30)), 'B'); // [30, 60) exact touch with A
          final c = CaptionCue('c-c', TimeRange(f(45), f(30)), 'C'); // [45, 75) overlaps B on [45, 60)
          final d = CaptionCue('c-d', TimeRange(f(50), f(5)), 'D'); // [50, 55) inside both B and C

          // Pass unsorted to verify deterministic ordering and non-mutation
          final input = [d, c, b, a];
          final snapshotIds = [for (final x in input) x.id];

          final overlaps = diagnoseCaptionOverlaps(input);
          expect([for (final x in input) x.id], equals(snapshotIds));

          // Exact pairs: (c-b, c-c), (c-b, c-d), (c-c, c-d). (c-a, c-b) is exact adjacency -> NOT overlap.
          expect(overlaps.length, equals(3));

          expect(overlaps[0].firstCueId, equals('c-b'));
          expect(overlaps[0].secondCueId, equals('c-c'));
          expect(overlaps[0].overlapRange.start, equals(f(45)));
          expect(overlaps[0].overlapRange.end, equals(f(60)));
          expect(overlaps[0].overlapDuration, equals(f(15)));

          expect(overlaps[1].firstCueId, equals('c-b'));
          expect(overlaps[1].secondCueId, equals('c-d'));
          expect(overlaps[1].overlapRange.start, equals(f(50)));
          expect(overlaps[1].overlapRange.end, equals(f(55)));
          expect(overlaps[1].overlapDuration, equals(f(5)));

          expect(overlaps[2].firstCueId, equals('c-c'));
          expect(overlaps[2].secondCueId, equals('c-d'));
          expect(overlaps[2].overlapRange.start, equals(f(50)));
          expect(overlaps[2].overlapRange.end, equals(f(55)));
          expect(overlaps[2].overlapDuration, equals(f(5)));

          // Non-overlapping adjacent cues produce empty diagnostics
          expect(diagnoseCaptionOverlaps([b, a]), isEmpty);

          // CaptionStore fail-closed admission remains strictly enforced
          expect(
            () => CaptionStore([a, b, c]),
            throwsA(
              isA<StudioException>().having((e) => e.code, 'code', 'CAPTION_OVERLAP'),
            ),
          );
        },
      );

      test(
        'describeCaptionSidecarWarnings covers all SRT, VTT, ASS import/export and format degradation warning codes deterministically',
        () {
          final vttImport = CaptionFormats.decode(
            'WEBVTT\n\nNOTE metadata comment\n\n00:00:01.000 --> 00:00:02.000 align:start\n<b>Hello</b>\n',
            CaptionFormat.vtt,
          );
          expect(
            vttImport.warnings,
            containsAll([
              'WEBVTT_METADATA_DROPPED',
              'WEBVTT_CUE_SETTINGS_DROPPED',
              'SUBTITLE_MARKUP_DROPPED',
            ]),
          );

          final allCodes = <String>{
            ...vttImport.warnings,
            'ASS_OVERRIDE_DROPPED',
            'ASS_STYLE_FORMAT_DROPPED',
            'ASS_STYLE_FIELDS_DROPPED',
            'ASS_STYLE_FONT_NOT_RENDERED',
            'ASS_STYLE_FONT_UNRESOLVED:MyFont',
            'ASS_FONT_UNAVAILABLE:GhostFont',
            'ASS_FONT_COVERAGE_UNAVAILABLE:LatinOnly:Han',
            'ASS_EVENT_DROPPED',
            'ASS_EVENT_STYLE_DROPPED',
            '${kCaptionMotionDroppedForFormatPrefix}srt:c-1',
            '${kCaptionStyleFontDroppedForFormatPrefix}srt',
          };

          final described1 = describeCaptionSidecarWarnings(allCodes);
          final described2 = describeCaptionSidecarWarnings(allCodes);
          expect(described1, equals(described2));
          expect(described1.length, equals(allCodes.length));
          // Every code must get a specific Chinese description, never the generic fallback '告警：'
          for (final line in described1) {
            expect(line.startsWith('告警：'), isFalse, reason: 'Uncovered code: $line');
          }
        },
      );
    },
  );
}
