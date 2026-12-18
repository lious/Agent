import 'dart:convert';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

BilingualSubtitleTrack _sampleBilingualTrack({
  int startMs = 33, // 29.97fps frame 1 (~33ms) -> ASS centisecond quantization drift
  int endMs = 1267, // 29.97fps frame 38 (~1267ms)
}) => BilingualSubtitleTrack(
  primaryLanguage: 'zh-Hans',
  secondaryLanguage: 'ar',
  cues: [
    BilingualSubtitleCue(
      id: 'bi-1',
      startMs: startMs,
      endMs: endMs,
      primaryText: '你好 Studio 🎬',
      secondaryText: 'مرحبا بالعالم',
      primaryLanguage: 'zh-Hans',
      secondaryLanguage: 'ar',
    ),
  ],
);

AssFontLayoutPolicy _policy({
  String requested = 'MissingBrand',
  List<String> fallbacks = const ['NotoFull'],
  Set<String> available = const {'NotoFull'},
  Set<String> scripts = const {'Han', 'Arab', 'Latn', 'Zsye'},
}) => AssFontLayoutPolicy(
  requestedFontFamily: requested,
  fallbackFontFamilies: fallbacks,
  availableFontFamilies: available,
  scriptCoverage: {for (final f in available) f: scripts},
);

void main() {
  group('Batch 9: bilingual caption sidecar audit', () {
    test(
      'T1: CJK + RTL + Emoji bilingual ASS & SRT/VTT audit with 29.97fps drift & font fallback',
      () {
        final track = _sampleBilingualTrack();
        final fallbackPolicy = _policy();

        final assReport = auditBilingualCaptionSidecar(
          track,
          CaptionFormat.ass,
          fontPolicy: fallbackPolicy,
        );
        expect(assReport.ready, isTrue);
        expect(assReport.blockingIssues, isEmpty);
        expect(assReport.cueCount, 1);
        expect(assReport.roundtrippedCueCount, 1);
        expect(assReport.primaryScripts, containsAll(['Han', 'Latn', 'Zsye']));
        expect(assReport.secondaryScripts, contains('Arab'));
        expect(
          assReport.combinedScripts,
          containsAll(['Han', 'Arab', 'Latn', 'Zsye']),
        );
        expect(assReport.missingScripts, isEmpty);
        expect(assReport.hasRtl, isTrue);
        expect(assReport.hasEmoji, isTrue);
        expect(assReport.resolvedAssFontFamily, 'NotoFull');
        expect(assReport.fallbackFontUsed, isTrue);
        expect(assReport.exactTextMatch, isTrue);
        expect(assReport.exactTimingMatch, isFalse);
        expect(assReport.maxStartDriftMs, greaterThan(0.0));
        expect(assReport.maxStartDriftMs, lessThanOrEqualTo(10.0));
        expect(assReport.quantizedCueIds, ['bi-1']);
        expect(assReport.lossless, isFalse);
        expect(
          assReport.exportWarnings,
          containsAll([
            'ASS_FONT_SUBSTITUTED:MissingBrand->NotoFull',
            'BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:ass',
          ]),
        );
        expect(assReport.warningDescriptions, isNotEmpty);

        for (final format in [CaptionFormat.srt, CaptionFormat.vtt]) {
          final report = auditBilingualCaptionSidecar(
            track,
            format,
            fontPolicy: fallbackPolicy,
          );
          expect(report.ready, isTrue);
          expect(report.exactTextMatch, isTrue);
          expect(report.exactTimingMatch, isTrue);
          expect(report.maxStartDriftMs, 0.0);
          expect(report.maxEndDriftMs, 0.0);
          expect(report.quantizedCueIds, isEmpty);
          expect(report.lossless, isFalse);
          expect(
            report.exportWarnings,
            contains('BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:${format.name}'),
          );
          expect(report.warningDescriptions, isNotEmpty);
        }
      },
    );

    test(
      'T2: bilingual safe-area layout validation and deterministic toJson()',
      () {
        final track = _sampleBilingualTrack(startMs: 1000, endMs: 3000);
        final tightLayout = const BilingualLayoutRequest(
          playResX: 1280,
          playResY: 720,
          safeAreaInsets: [0.05, 0.40, 0.05, 0.40], // 144px safe height
          primaryFontSize: 96,
          secondaryToPrimaryRatio: 0.8,
          lineHeight: 1.2,
          gapPx: 16,
          minGapPx: 4,
          primaryLineCount: 2,
          secondaryLineCount: 2,
          stack: BilingualStack.secondaryBelow,
        );

        final first = auditBilingualCaptionSidecar(
          track,
          CaptionFormat.ass,
          fontPolicy: _policy(),
          layoutRequest: tightLayout,
        );
        final second = auditBilingualCaptionSidecar(
          track,
          CaptionFormat.ass,
          fontPolicy: _policy(),
          layoutRequest: tightLayout,
        );

        expect(first.ready, isTrue);
        expect(first.layoutChecked, isTrue);
        expect(first.layoutCompressed, isTrue);
        expect(
          first.exportWarnings,
          contains('BILINGUAL_LAYOUT_COMPRESSED'),
        );
        expect(first.lossless, isFalse);
        expect(jsonEncode(first.toJson()), equals(jsonEncode(second.toJson())));
        expect(first.toJson()['schema'], 'studio.bilingualCaptionAudit.v1');
      },
    );

    test(
      'T3: fail-closed blocking matrix (missing fontPolicy, missing script coverage, invalid layoutRequest)',
      () {
        final track = _sampleBilingualTrack();

        // 1) ASS missing fontPolicy
        final missingPolicy = auditBilingualCaptionSidecar(
          track,
          CaptionFormat.ass,
        );
        expect(missingPolicy.ready, isFalse);
        expect(missingPolicy.lossless, isFalse);
        expect(
          missingPolicy.blockingIssues.any(
            (i) => i.code == 'ASS_EXPORT_FONT_POLICY_REQUIRED',
          ),
          isTrue,
        );

        // 2) ASS missing Arab script coverage
        final partialCoverage = auditBilingualCaptionSidecar(
          track,
          CaptionFormat.ass,
          fontPolicy: _policy(
            requested: 'CJKOnly',
            fallbacks: const [],
            available: const {'CJKOnly'},
            scripts: const {'Han', 'Latn', 'Zsye'},
          ),
        );
        expect(partialCoverage.ready, isFalse);
        expect(partialCoverage.lossless, isFalse);
        expect(
          partialCoverage.blockingIssues.any(
            (i) => i.code == 'ASS_FONT_COVERAGE_UNAVAILABLE',
          ),
          isTrue,
        );
        expect(partialCoverage.missingScripts, contains('Arab'));

        // 3) Invalid layoutRequest (playResX <= 0)
        final invalidLayout = auditBilingualCaptionSidecar(
          track,
          CaptionFormat.srt,
          layoutRequest: const BilingualLayoutRequest(
            playResX: 0,
            playResY: 720,
            safeAreaInsets: [0.05, 0.05, 0.05, 0.05],
            primaryFontSize: 36,
          ),
        );
        expect(invalidLayout.ready, isFalse);
        expect(invalidLayout.lossless, isFalse);
        expect(invalidLayout.layoutChecked, isTrue);
        expect(
          invalidLayout.blockingIssues.any(
            (i) => i.code == 'BILINGUAL_LAYOUT_INVALID',
          ),
          isTrue,
        );
      },
    );
  });
}
