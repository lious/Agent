import 'dart:convert';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('CaptionStyleSubsetAudit (Batch 11 TDD)', () {
    test(
      'T1: full-featured profile across SRT/VTT/ASS emits deterministic capability matrix and honest lossless flags',
      () {
        const profile = CaptionStyleProfileInput(
          fontFamily: 'BrandSans',
          fontSize: 48,
          hasOutlineOrShadow: true,
          hasCustomAlignment: true,
          hasMotionOverrides: true,
          hasRtlText: true,
          hasEmoji: true,
          hasMultiline: true,
          usesNonIntegerFrameRate: true,
          sampleText: '你好 مرحبا 🎬\nSecond line',
        );

        final fontPolicy = AssFontLayoutPolicy(
          requestedFontFamily: 'BrandSans',
          availableFontFamilies: {'NotoSansComposite'},
          fallbackFontFamilies: ['NotoSansComposite'],
          scriptCoverage: {
            'NotoSansComposite': {'Latn', 'Han', 'Arab', 'Zsye'},
          },
        );

        final report1 = auditCaptionStyleSubsetCompatibility(
          profile: profile,
          formats: const [
            CaptionFormat.ass,
            CaptionFormat.srt,
            CaptionFormat.vtt,
          ],
          assFontPolicy: fontPolicy,
        );
        final report2 = auditCaptionStyleSubsetCompatibility(
          profile: profile,
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          assFontPolicy: fontPolicy,
        );

        expect(report1.schema, 'studio.captionStyleSubsetAudit.v1');
        expect(report1.neverBurnsInCaptions, isTrue);
        expect(report1.arbitraryAssLosslessClaimed, isFalse);
        expect(report1.verifiedOnLinuxOnly, isTrue);
        expect(
          jsonEncode(report1.toJson()),
          equals(jsonEncode(report2.toJson())),
        );
        expect(
          report1.formats.map((f) => f.format).toList(),
          equals([CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass]),
        );

        final srt = report1.formats.firstWhere(
          (f) => f.format == CaptionFormat.srt,
        );
        expect(srt.ready, isTrue);
        expect(srt.blockingIssues, isEmpty);
        expect(srt.losslessStylePreservation, isFalse);
        expect(
          srt.droppedCapabilities,
          containsAll([
            'font_family',
            'font_size',
            'outline_and_shadow',
            'custom_alignment',
            'motion_overrides',
          ]),
        );
        expect(
          srt.warningCodes,
          containsAll([
            'SRT_DROPS_FONT_AND_STYLE',
            'NON_INTEGER_FPS_TIMECODE_QUANTIZED',
          ]),
        );

        final vtt = report1.formats.firstWhere(
          (f) => f.format == CaptionFormat.vtt,
        );
        expect(vtt.ready, isTrue);
        expect(vtt.blockingIssues, isEmpty);
        expect(vtt.losslessStylePreservation, isFalse);
        expect(
          vtt.droppedCapabilities,
          containsAll([
            'font_family',
            'outline_and_shadow',
            'motion_overrides',
          ]),
        );
        expect(
          vtt.warningCodes,
          containsAll([
            'VTT_DROPS_ASS_OUTLINE_AND_MOTION',
            'NON_INTEGER_FPS_TIMECODE_QUANTIZED',
          ]),
        );

        final ass = report1.formats.firstWhere(
          (f) => f.format == CaptionFormat.ass,
        );
        expect(ass.ready, isTrue);
        expect(ass.blockingIssues, isEmpty);
        expect(ass.resolvedAssFontFamily, 'NotoSansComposite');
        expect(ass.fallbackFontUsed, isTrue);
        expect(ass.losslessStylePreservation, isFalse);
        expect(
          ass.degradedCapabilities,
          containsAll(['font_family', 'motion_overrides']),
        );
        expect(
          ass.warningCodes,
          containsAll([
            'ASS_FONT_FALLBACK_SUBSTITUTED',
            'ASS_MOTION_SUBSET_ONLY',
            'NON_INTEGER_FPS_TIMECODE_QUANTIZED',
          ]),
        );
      },
    );

    test(
      'T2: format isolation blocks only ASS when fontPolicy or script coverage is missing while SRT/VTT stay ready',
      () {
        const profile = CaptionStyleProfileInput(
          fontFamily: 'DejaVuSans',
          fontSize: 42,
          hasOutlineOrShadow: true,
          hasCustomAlignment: false,
          hasMotionOverrides: false,
          hasRtlText: true,
          hasEmoji: false,
          hasMultiline: false,
          usesNonIntegerFrameRate: false,
          sampleText: 'مرحبا بالعالم',
        );

        final missingPolicyReport = auditCaptionStyleSubsetCompatibility(
          profile: profile,
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
        );
        expect(
          missingPolicyReport.formats
              .firstWhere((f) => f.format == CaptionFormat.srt)
              .ready,
          isTrue,
        );
        expect(
          missingPolicyReport.formats
              .firstWhere((f) => f.format == CaptionFormat.vtt)
              .ready,
          isTrue,
        );
        final assNoPolicy = missingPolicyReport.formats.firstWhere(
          (f) => f.format == CaptionFormat.ass,
        );
        expect(assNoPolicy.ready, isFalse);
        expect(
          assNoPolicy.blockingIssues,
          contains('ASS_EXPORT_FONT_POLICY_REQUIRED'),
        );
        expect(assNoPolicy.losslessStylePreservation, isFalse);

        final missingScriptPolicy = AssFontLayoutPolicy(
          requestedFontFamily: 'DejaVuSans',
          availableFontFamilies: {'DejaVuSans'},
          scriptCoverage: {
            'DejaVuSans': {'Latn'},
          },
        );
        final missingScriptReport = auditCaptionStyleSubsetCompatibility(
          profile: profile,
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          assFontPolicy: missingScriptPolicy,
        );
        expect(
          missingScriptReport.formats
              .firstWhere((f) => f.format == CaptionFormat.srt)
              .ready,
          isTrue,
        );
        expect(
          missingScriptReport.formats
              .firstWhere((f) => f.format == CaptionFormat.vtt)
              .ready,
          isTrue,
        );
        final assMissingScript = missingScriptReport.formats.firstWhere(
          (f) => f.format == CaptionFormat.ass,
        );
        expect(assMissingScript.ready, isFalse);
        expect(
          assMissingScript.blockingIssues,
          contains('ASS_FONT_SCRIPT_COVERAGE_MISSING'),
        );
        expect(assMissingScript.missingScripts, contains('Arab'));
        expect(assMissingScript.losslessStylePreservation, isFalse);
      },
    );

    test(
      'T3: fail-closed parameter validation matrix rejects empty formats and invalid fontSize',
      () {
        const validProfile = CaptionStyleProfileInput(
          fontFamily: 'DejaVuSans',
          fontSize: 36,
          sampleText: 'Hello',
        );

        expect(
          () => auditCaptionStyleSubsetCompatibility(
            profile: validProfile,
            formats: const [],
          ),
          throwsArgumentError,
        );

        for (final badSize in const [0.0, -12.0, double.nan, double.infinity]) {
          expect(
            () => auditCaptionStyleSubsetCompatibility(
              profile: CaptionStyleProfileInput(
                fontFamily: 'DejaVuSans',
                fontSize: badSize,
                sampleText: 'Hello',
              ),
              formats: const [CaptionFormat.srt],
            ),
            throwsArgumentError,
          );
        }

        final cleanAssPolicy = AssFontLayoutPolicy(
          requestedFontFamily: 'DejaVuSans',
          availableFontFamilies: {'DejaVuSans'},
          scriptCoverage: {
            'DejaVuSans': {'Latn'},
          },
        );
        final cleanReport = auditCaptionStyleSubsetCompatibility(
          profile: validProfile,
          formats: const [CaptionFormat.ass],
          assFontPolicy: cleanAssPolicy,
        );
        expect(cleanReport.neverBurnsInCaptions, isTrue);
        expect(cleanReport.arbitraryAssLosslessClaimed, isFalse);
        expect(cleanReport.verifiedOnLinuxOnly, isTrue);
        final ass = cleanReport.formats.single;
        expect(ass.ready, isTrue);
        expect(ass.losslessStylePreservation, isTrue);
      },
    );
  });
}
