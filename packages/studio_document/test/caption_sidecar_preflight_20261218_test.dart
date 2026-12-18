import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;

var _seq = 900;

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
    'Batch 4: preflightCaptionSidecarExport and exportBilingualCaptionSidecar',
    () {
      test(
        'preflight reports blocking issues for overlaps, missing ASS font policy, unavailable font, and missing script coverage without throwing or weakening CaptionStore',
        () {
          Q f(int frames) => Q.of(frames * 1001, 30000);
          final cueA = CaptionCue('c-a', TimeRange(f(0), f(30)), 'Line A');
          final cueB = CaptionCue('c-b', TimeRange(f(15), f(30)), 'Line B');
          final baseDoc = _baseProject();

          // 1) Overlapping candidateCues -> blocking CAPTION_OVERLAP
          final overlapReport = preflightCaptionSidecarExport(
            baseDoc,
            CaptionFormat.srt,
            candidateCues: [cueB, cueA],
          );
          expect(overlapReport.exportReady, isFalse);
          expect(overlapReport.overlaps.length, equals(1));
          expect(
            overlapReport.blockingIssues.any((i) => i.code == 'CAPTION_OVERLAP'),
            isTrue,
          );
          expect(
            () => CaptionStore([cueA, cueB]),
            throwsA(
              isA<StudioException>().having((e) => e.code, 'code', 'CAPTION_OVERLAP'),
            ),
          );

          // 2) ASS without fontPolicy -> blocking ASS_EXPORT_FONT_POLICY_REQUIRED
          final cueRtl = CaptionCue(
            'c-rtl',
            TimeRange(Q.of(1, 1), Q.of(2, 1)),
            '你好🙂 مرحبا',
          );
          final doc = _apply(_baseProject(), SetCaptions(CaptionStore([cueRtl])));
          final noPolicyReport = preflightCaptionSidecarExport(
            doc,
            CaptionFormat.ass,
          );
          expect(noPolicyReport.exportReady, isFalse);
          expect(
            noPolicyReport.blockingIssues.any(
              (i) => i.code == 'ASS_EXPORT_FONT_POLICY_REQUIRED',
            ),
            isTrue,
          );

          // 3) ASS unavailable font -> blocking ASS_FONT_UNAVAILABLE
          final unavailableReport = preflightCaptionSidecarExport(
            doc,
            CaptionFormat.ass,
            fontPolicy: _policy(
              requested: 'GhostFont',
              available: const {'OtherFont'},
              fallbacks: const ['AlsoMissing'],
            ),
          );
          expect(unavailableReport.exportReady, isFalse);
          expect(
            unavailableReport.blockingIssues.any(
              (i) => i.code == 'ASS_FONT_UNAVAILABLE',
            ),
            isTrue,
          );

          // 4) ASS missing script coverage -> blocking ASS_FONT_COVERAGE_UNAVAILABLE
          final coverageReport = preflightCaptionSidecarExport(
            doc,
            CaptionFormat.ass,
            fontPolicy: _policy(
              requested: 'LatinOnly',
              available: const {'LatinOnly'},
              fallbacks: const [],
              scriptCoverage: const {
                'LatinOnly': {'Latn'},
              },
            ),
          );
          expect(coverageReport.exportReady, isFalse);
          expect(
            coverageReport.blockingIssues.any(
              (i) => i.code == 'ASS_FONT_COVERAGE_UNAVAILABLE',
            ),
            isTrue,
          );
        },
      );

      test(
        'preflight succeeds on valid project with deterministic toJson, degradation warnings, and RTL/Emoji/multiline/29.97fps inventory',
        () {
          // 29.97fps frame 1 = 1001/30000s (non-integer milliseconds)
          final cue = CaptionCue(
            'c-rich',
            TimeRange(Q.of(1001, 30000), Q.of(60 * 1001, 30000)),
            '你好🙂\nمرحبا',
          );
          var doc = _apply(_baseProject(), SetCaptions(CaptionStore([cue])));
          doc = _apply(
            doc,
            SetCaptionMotion(
              captionId: 'c-rich',
              spec: CaptionMotionSpec(
                enter: CaptionMotionEnter(preset: 'bounceIn', durationMs: 300),
              ),
            ),
          );

          final policy = _policy(
            requested: 'MissingBrand',
            available: const {'FallbackNoto'},
            fallbacks: const ['FallbackNoto'],
            scriptCoverage: const {
              'FallbackNoto': {'Latn', 'Han', 'Arab', 'Zsye'},
            },
          );

          // SRT preflight
          final srt1 = preflightCaptionSidecarExport(
            doc,
            CaptionFormat.srt,
            fontPolicy: policy,
          );
          final srt2 = preflightCaptionSidecarExport(
            doc,
            CaptionFormat.srt,
            fontPolicy: policy,
          );
          expect(srt1.exportReady, isTrue);
          expect(srt1.blockingIssues, isEmpty);
          expect(srt1.hasRtl, isTrue);
          expect(srt1.hasEmoji, isTrue);
          expect(srt1.hasMultiline, isTrue);
          expect(srt1.hasNonIntegerTimecodes, isTrue);
          expect(srt1.detectedScripts, containsAll(['Han', 'Arab', 'Zsye']));
          expect(
            srt1.warnings,
            contains('${kCaptionMotionDroppedForFormatPrefix}srt:c-rich'),
          );
          expect(
            srt1.warnings,
            contains('${kCaptionStyleFontDroppedForFormatPrefix}srt'),
          );
          expect(srt1.warningDescriptions.length, equals(srt1.warnings.length));
          expect(srt1.toJson(), equals(srt2.toJson()));

          // Animated ASS preflight
          final ass = preflightCaptionSidecarExport(
            doc,
            CaptionFormat.ass,
            fontPolicy: policy,
            includeMotion: true,
          );
          expect(ass.exportReady, isTrue);
          expect(
            ass.warnings,
            contains('ASS_FONT_SUBSTITUTED:MissingBrand->FallbackNoto'),
          );
          expect(
            ass.warnings,
            contains('${kAssMotionDegradedPrefix}c-rich:bounceIn'),
          );
          expect(ass.warningDescriptions.length, equals(ass.warnings.length));
        },
      );

      test(
        'exportBilingualCaptionSidecar exports SRT, VTT, and ASS with BidiIsolates, BilingualStack order, and honest flattening warnings',
        () {
          final track = BilingualSubtitleTrack(
            primaryLanguage: 'zh',
            secondaryLanguage: 'ar',
            cues: [
              BilingualSubtitleCue(
                id: 'bi-1',
                startMs: 1000,
                endMs: 3500,
                primaryText: '你好世界',
                secondaryText: 'مرحبا بالعالم',
                primaryLanguage: 'zh',
                secondaryLanguage: 'ar',
              ),
            ],
          );

          final policy = _policy(
            requested: 'MissingBrand',
            available: const {'FallbackNoto'},
            fallbacks: const ['FallbackNoto'],
            scriptCoverage: const {
              'FallbackNoto': {'Latn', 'Han', 'Arab', 'Zsye'},
            },
          );

          // SRT with secondaryBelow (primary on top, secondary below) + fontPolicy warning
          final srt = exportBilingualCaptionSidecar(
            track,
            CaptionFormat.srt,
            stack: BilingualStack.secondaryBelow,
            fontPolicy: policy,
            isolateBidi: true,
          );
          expect(srt.text, contains('00:00:01,000 --> 00:00:03,500'));
          final primaryIdx = srt.text.indexOf('你好世界');
          final secondaryIdx = srt.text.indexOf('مرحبا بالعالم');
          expect(primaryIdx, greaterThan(-1));
          expect(secondaryIdx, greaterThan(primaryIdx));
          expect(
            srt.warnings,
            contains('${kBilingualStyleFlattenedPrefix}srt'),
          );
          expect(
            srt.warnings,
            contains('${kCaptionStyleFontDroppedForFormatPrefix}srt'),
          );

          // VTT with primaryBelow (secondary on top, primary below)
          final vtt = exportBilingualCaptionSidecar(
            track,
            CaptionFormat.vtt,
            stack: BilingualStack.primaryBelow,
            isolateBidi: false,
          );
          expect(vtt.text, startsWith('WEBVTT'));
          expect(
            vtt.text.indexOf('مرحبا بالعالم'),
            lessThan(vtt.text.indexOf('你好世界')),
          );
          expect(
            vtt.warnings,
            contains('${kBilingualStyleFlattenedPrefix}vtt'),
          );

          // ASS with font fallback
          final ass = exportBilingualCaptionSidecar(
            track,
            CaptionFormat.ass,
            fontPolicy: policy,
          );
          expect(ass.text, contains('[V4+ Styles]'));
          expect(ass.text, contains(r'\N'));
          expect(
            ass.warnings,
            contains('${kBilingualStyleFlattenedPrefix}ass'),
          );
          expect(
            ass.warnings,
            contains('ASS_FONT_SUBSTITUTED:MissingBrand->FallbackNoto'),
          );

          final descriptions = describeCaptionSidecarWarnings({
            ...srt.warnings,
            ...vtt.warnings,
            ...ass.warnings,
          });
          for (final line in descriptions) {
            expect(line.startsWith('告警：'), isFalse, reason: 'Uncovered: $line');
          }
        },
      );
    },
  );
}
