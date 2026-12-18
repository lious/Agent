import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('CaptionSidecarDeliveryManifest (Batch 15 TDD)', () {
    CaptionExportReadinessGateReport buildReadyGate({
      List<CaptionFormat> formats = const [
        CaptionFormat.srt,
        CaptionFormat.vtt,
        CaptionFormat.ass,
      ],
    }) {
      final styleAudit = auditCaptionStyleSubsetCompatibility(
        profile: const CaptionStyleProfileInput(
          fontFamily: 'DejaVu Sans',
          fontSize: 42,
          hasOutlineOrShadow: true,
          sampleText: 'Hello',
        ),
        formats: formats,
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
        formats: formats,
        maxAllowedDriftUs: 5000,
      );
      return evaluateCaptionExportReadinessGate(
        label: 'batch15-ready',
        styleAudit: styleAudit,
        fpsAudit: fpsAudit,
      );
    }

    test(
      'T1: aggregates Batch 14 readiness + Batch 12 bilingual + Batch 13 ASR plan with deterministic 64-hex manifestSha256 and honesty flags',
      () {
        final gate = buildReadyGate();
        final bilingualAss = BilingualCaptionSidecarAuditReport(
          format: CaptionFormat.ass,
          stack: BilingualStack.secondaryBelow,
          ready: true,
          blockingIssues: const [],
          cueCount: 2,
          roundtrippedCueCount: 2,
          primaryScripts: const ['Latn'],
          secondaryScripts: const ['Arab', 'Zsye'],
          combinedScripts: const ['Arab', 'Latn', 'Zsye'],
          missingScripts: const [],
          hasRtl: true,
          hasEmoji: true,
          resolvedAssFontFamily: 'DejaVu Sans',
          fallbackFontUsed: true,
          layoutChecked: true,
          layoutCompressed: false,
          layoutClamped: false,
          exactTextMatch: true,
          exactTimingMatch: true,
          lossless: false,
          maxStartDriftMs: 0,
          maxEndDriftMs: 0,
          quantizedCueIds: const [],
          exportWarnings: const {'ASS_FALLBACK_FONT_APPLIED'},
          importWarnings: const {},
          warningDescriptions: const ['Fallback font applied'],
        );
        final asrPlan = planCaptionAsrFieldMerge(
          existingCues: const [
            CaptionAsrFieldCueSnapshot(
              cueId: 'c1',
              startUs: 1000000,
              endUs: 2000000,
              text: 'Manual text',
              manualFields: {'text'},
            ),
          ],
          asrCandidates: const [
            CaptionAsrCandidateCue(
              cueId: 'c1',
              startUs: 1050000,
              endUs: 2000000,
              text: 'ASR overwrite attempt',
            ),
          ],
        );

        final first = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: '  ep01-final-sidecars  ',
          readinessGate: gate,
          bilingualAudits: [bilingualAss],
          asrMergePlan: asrPlan,
        );
        final second = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep01-final-sidecars',
          readinessGate: gate,
          bilingualAudits: [bilingualAss],
          asrMergePlan: asrPlan,
        );

        expect(first.schema, 'studio.captionSidecarDeliveryManifest.v1');
        expect(first.deliveryLabel, 'ep01-final-sidecars');
        expect(first.sourceReadinessSha256, gate.readinessSha256);
        expect(first.allRequestedDeliverable, isTrue);
        expect(first.deliverableFormats, [
          CaptionFormat.srt,
          CaptionFormat.vtt,
          CaptionFormat.ass,
        ]);
        expect(first.blockedFormats, isEmpty);
        expect(first.manifestSha256, isNotNull);
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(first.manifestSha256!),
          isTrue,
        );
        expect(first.manifestSha256, second.manifestSha256);

        final assEntry = first.entries.firstWhere(
          (e) => e.format == CaptionFormat.ass,
        );
        expect(assEntry.bilingualAudited, isTrue);
        expect(assEntry.hasRtl, isTrue);
        expect(assEntry.hasEmoji, isTrue);
        expect(assEntry.fallbackFontUsed, isTrue);
        expect(assEntry.asrProtectionApplied, isTrue);
        expect(assEntry.protectedManualFieldCount, 1);
        expect(assEntry.warningCodes, contains('ASS_FALLBACK_FONT_APPLIED'));

        expect(first.neverBurnsInCaptions, isTrue);
        expect(first.arbitraryAssLosslessClaimed, isFalse);
        expect(first.asrNeverOverwritesManual, isTrue);
        expect(first.verifiedOnLinuxOnly, isTrue);
        expect(first.toJson()['manifestSha256'], first.manifestSha256);
      },
    );

    test(
      'T2: isolates single-format bilingual script block while global ASR merge block blocks all formats with null manifestSha256',
      () {
        final gate = buildReadyGate();
        final blockedAssBilingual = BilingualCaptionSidecarAuditReport(
          format: CaptionFormat.ass,
          stack: BilingualStack.secondaryBelow,
          ready: false,
          blockingIssues: const [
            CaptionSidecarPreflightIssue(
              code: 'ASS_MISSING_SCRIPT_GLYPHS',
              blocking: true,
              description: 'Missing Arab script glyphs',
            ),
          ],
          cueCount: 2,
          roundtrippedCueCount: 2,
          primaryScripts: const ['Latn'],
          secondaryScripts: const ['Arab'],
          combinedScripts: const ['Arab', 'Latn'],
          missingScripts: const ['Arab'],
          hasRtl: true,
          hasEmoji: false,
          resolvedAssFontFamily: 'DejaVu Sans',
          fallbackFontUsed: true,
          layoutChecked: true,
          layoutCompressed: false,
          layoutClamped: false,
          exactTextMatch: true,
          exactTimingMatch: true,
          lossless: false,
          maxStartDriftMs: 0,
          maxEndDriftMs: 0,
          quantizedCueIds: const [],
          exportWarnings: const {},
          importWarnings: const {},
          warningDescriptions: const [],
        );

        final partial = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep01-ass-missing-script',
          readinessGate: gate,
          bilingualAudits: [blockedAssBilingual],
        );

        expect(partial.allRequestedDeliverable, isFalse);
        expect(partial.deliverableFormats, [
          CaptionFormat.srt,
          CaptionFormat.vtt,
        ]);
        expect(partial.blockedFormats, [CaptionFormat.ass]);
        expect(partial.manifestSha256, isNotNull);

        final blockedAsrPlan = CaptionAsrFieldMergePlan(
          ready: false,
          decisions: const [],
          protectedManualFieldCount: 1,
          appliedAsrFieldCount: 0,
          blockedOverrideCount: 0,
          blockedManualDeleteCueIds: const [],
          overlapConflictPairs: const ['c1<>c2'],
          blockingIssues: const ['ASR_OVERLAP_CONFLICT'],
        );

        final allBlocked = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep01-asr-blocked',
          readinessGate: gate,
          asrMergePlan: blockedAsrPlan,
        );

        expect(allBlocked.allRequestedDeliverable, isFalse);
        expect(allBlocked.deliverableFormats, isEmpty);
        expect(allBlocked.blockedFormats, [
          CaptionFormat.srt,
          CaptionFormat.vtt,
          CaptionFormat.ass,
        ]);
        expect(allBlocked.manifestSha256, isNull);
        expect(
          allBlocked.entries.every(
            (e) => e.blockingIssues.contains('ASR_MERGE_BLOCKING_ISSUES'),
          ),
          isTrue,
        );
      },
    );

    test(
      'T3: fail-closed validation rejects blank label, duplicate bilingual format, and undeclared bilingual format',
      () {
        final gate = buildReadyGate();
        final srtBilingual = BilingualCaptionSidecarAuditReport(
          format: CaptionFormat.srt,
          stack: BilingualStack.secondaryBelow,
          ready: true,
          blockingIssues: const [],
          cueCount: 1,
          roundtrippedCueCount: 1,
          primaryScripts: const ['Latn'],
          secondaryScripts: const [],
          combinedScripts: const ['Latn'],
          missingScripts: const [],
          hasRtl: false,
          hasEmoji: false,
          resolvedAssFontFamily: null,
          fallbackFontUsed: false,
          layoutChecked: false,
          layoutCompressed: false,
          layoutClamped: false,
          exactTextMatch: true,
          exactTimingMatch: true,
          lossless: true,
          maxStartDriftMs: 0,
          maxEndDriftMs: 0,
          quantizedCueIds: const [],
          exportWarnings: const {},
          importWarnings: const {},
          warningDescriptions: const [],
        );

        expect(
          () => buildCaptionSidecarDeliveryManifest(
            deliveryLabel: '   ',
            readinessGate: gate,
          ),
          throwsArgumentError,
        );

        expect(
          () => buildCaptionSidecarDeliveryManifest(
            deliveryLabel: 'dup-format',
            readinessGate: gate,
            bilingualAudits: [srtBilingual, srtBilingual],
          ),
          throwsArgumentError,
        );

        final srtOnlyGate = buildReadyGate(formats: const [CaptionFormat.srt]);
        final assBilingual = BilingualCaptionSidecarAuditReport(
          format: CaptionFormat.ass,
          stack: BilingualStack.secondaryBelow,
          ready: true,
          blockingIssues: const [],
          cueCount: 1,
          roundtrippedCueCount: 1,
          primaryScripts: const ['Latn'],
          secondaryScripts: const [],
          combinedScripts: const ['Latn'],
          missingScripts: const [],
          hasRtl: false,
          hasEmoji: false,
          resolvedAssFontFamily: 'DejaVu Sans',
          fallbackFontUsed: false,
          layoutChecked: true,
          layoutCompressed: false,
          layoutClamped: false,
          exactTextMatch: true,
          exactTimingMatch: true,
          lossless: false,
          maxStartDriftMs: 0,
          maxEndDriftMs: 0,
          quantizedCueIds: const [],
          exportWarnings: const {},
          importWarnings: const {},
          warningDescriptions: const [],
        );

        expect(
          () => buildCaptionSidecarDeliveryManifest(
            deliveryLabel: 'undeclared-ass',
            readinessGate: srtOnlyGate,
            bilingualAudits: [assBilingual],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
