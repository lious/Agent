import 'dart:convert';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('CaptionExportReadinessGate (Batch 14 TDD)', () {
    test(
      'T1: aggregates per-format ready/readyWithWarnings verdicts with deterministic 64-hex readinessSha256 and honesty flags',
      () {
        final styleAudit = auditCaptionStyleSubsetCompatibility(
          profile: const CaptionStyleProfileInput(
            fontFamily: 'DejaVu Sans',
            fontSize: 42,
            hasOutlineOrShadow: true,
            sampleText: 'Hello',
          ),
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          assFontPolicy: AssFontLayoutPolicy(
            requestedFontFamily: 'DejaVu Sans',
            availableFontFamilies: const {'DejaVu Sans'},
          ),
        );

        final fpsAudit = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps2997,
          cues: const [
            CaptionTimingCueInput(
              cueId: 'c1',
              startUs: 1000000,
              endUs: 2000000,
            ),
          ],
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          maxAllowedDriftUs: 5000,
        );

        final reportA = evaluateCaptionExportReadinessGate(
          label: 'episode-01-export',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
        );
        final reportB = evaluateCaptionExportReadinessGate(
          label: 'episode-01-export',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
        );

        expect(reportA.schema, 'studio.captionExportReadinessGate.v1');
        expect(reportA.neverBurnsInCaptions, isTrue);
        expect(reportA.arbitraryAssLosslessClaimed, isFalse);
        expect(reportA.asrNeverOverwritesManual, isTrue);
        expect(reportA.verifiedOnLinuxOnly, isTrue);
        expect(reportA.allRequestedFormatsExportable, isTrue);
        expect(reportA.blockedFormats, isEmpty);
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(reportA.readinessSha256),
          isTrue,
        );
        expect(reportA.readinessSha256, reportB.readinessSha256);
        expect(jsonEncode(reportA.toJson()), jsonEncode(reportB.toJson()));

        final srt = reportA.formats.firstWhere(
          (f) => f.format == CaptionFormat.srt,
        );
        expect(srt.verdict, CaptionExportFormatVerdict.readyWithWarnings);
        expect(srt.canExport, isTrue);
        expect(srt.warnings, isNotEmpty);
        expect(srt.blockingIssues, isEmpty);
      },
    );

    test(
      'T2: isolates ASS quantization collapse from SRT/VTT readiness and honors blockOnOverlapConflicts switch',
      () {
        final styleAudit = auditCaptionStyleSubsetCompatibility(
          profile: const CaptionStyleProfileInput(
            fontFamily: 'DejaVu Sans',
            fontSize: 32,
          ),
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
        );

        final fpsAudit = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps23976,
          cues: const [
            CaptionTimingCueInput(
              cueId: 'tiny',
              startUs: 1001000,
              endUs: 1004000,
            ),
          ],
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          maxAllowedDriftUs: 10000,
        );

        final isolated = evaluateCaptionExportReadinessGate(
          label: 'ass-collapse-isolation',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
        );
        expect(isolated.allRequestedFormatsExportable, isFalse);
        expect(isolated.blockedFormats, [CaptionFormat.ass]);
        expect(
          isolated.warningFormats,
          containsAll([CaptionFormat.srt, CaptionFormat.vtt]),
        );
        expect(
          isolated.formats
              .where((f) => f.format != CaptionFormat.ass)
              .every((f) => f.canExport),
          isTrue,
        );

        final overlapReport = auditCaptionOverlapConflicts(
          existingManualCues: const [
            CaptionOverlapCueInput(
              cueId: 'm1',
              text: 'manual',
              startUs: 1000000,
              endUs: 2000000,
              isManualProtected: true,
            ),
          ],
          incomingCues: const [
            CaptionOverlapCueInput(
              cueId: 'a1',
              text: 'incoming',
              startUs: 1500000,
              endUs: 2500000,
              isManualProtected: false,
            ),
          ],
        );

        final blockedAll = evaluateCaptionExportReadinessGate(
          label: 'overlap-blocked',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
          overlapAudit: overlapReport,
          blockOnOverlapConflicts: true,
        );
        expect(blockedAll.blockedFormats.length, 3);
        expect(blockedAll.allRequestedFormatsExportable, isFalse);

        final advisoryOverlap = evaluateCaptionExportReadinessGate(
          label: 'overlap-advisory',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
          overlapAudit: overlapReport,
          blockOnOverlapConflicts: false,
        );
        expect(advisoryOverlap.blockedFormats, [CaptionFormat.ass]);
        final srtAdv = advisoryOverlap.formats.firstWhere(
          (f) => f.format == CaptionFormat.srt,
        );
        expect(srtAdv.canExport, isTrue);
        expect(srtAdv.verdict, CaptionExportFormatVerdict.readyWithWarnings);
      },
    );

    test(
      'T3: fail-closed validation rejects blank label and mismatched format sets',
      () {
        final styleSrtOnly = auditCaptionStyleSubsetCompatibility(
          profile: const CaptionStyleProfileInput(
            fontFamily: 'DejaVu Sans',
            fontSize: 32,
          ),
          formats: const [CaptionFormat.srt],
        );

        final fpsSrtOnly = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps24,
          cues: const [
            CaptionTimingCueInput(cueId: 'c1', startUs: 0, endUs: 1000000),
          ],
          formats: const [CaptionFormat.srt],
        );

        final fpsSrtAndAss = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps24,
          cues: const [
            CaptionTimingCueInput(cueId: 'c1', startUs: 0, endUs: 1000000),
          ],
          formats: const [CaptionFormat.srt, CaptionFormat.ass],
        );

        expect(
          () => evaluateCaptionExportReadinessGate(
            label: '   ',
            styleAudit: styleSrtOnly,
            fpsAudit: fpsSrtOnly,
          ),
          throwsArgumentError,
        );

        expect(
          () => evaluateCaptionExportReadinessGate(
            label: 'mismatch',
            styleAudit: styleSrtOnly,
            fpsAudit: fpsSrtAndAss,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
