import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_document/bilingual_subtitles.dart';
import 'package:studio_document/caption_bilingual_sidecar_audit.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_fps_quantization_audit.dart';
import 'package:studio_document/caption_sidecar_delivery_manifest.dart';
import 'package:studio_document/caption_sidecar_preflight.dart';
import 'package:studio_document/caption_style_subset_audit.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_manifest_strip.dart';

void main() {
  CaptionExportReadinessGateReport buildReadyGate() {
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
    return evaluateCaptionExportReadinessGate(
      label: 'batch16-gate',
      styleAudit: styleAudit,
      fpsAudit: fpsAudit,
    );
  }

  BilingualCaptionSidecarAuditReport buildBilingualAss({required bool ready}) {
    return BilingualCaptionSidecarAuditReport(
      format: CaptionFormat.ass,
      stack: BilingualStack.secondaryBelow,
      ready: ready,
      blockingIssues: ready
          ? const []
          : const [
              CaptionSidecarPreflightIssue(
                code: 'ASS_MISSING_SCRIPT_GLYPHS',
                blocking: true,
                description: 'Missing Arab script glyphs',
              ),
            ],
      cueCount: 2,
      roundtrippedCueCount: 2,
      primaryScripts: const ['Latn'],
      secondaryScripts: const ['Arab', 'Zsye'],
      combinedScripts: const ['Arab', 'Latn', 'Zsye'],
      missingScripts: ready ? const [] : const ['Arab'],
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
  }

  CaptionAsrFieldMergePlan buildReadyAsrPlan() {
    return planCaptionAsrFieldMerge(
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
  }

  CaptionAsrFieldMergePlan buildBlockedAsrPlan() {
    return CaptionAsrFieldMergePlan(
      ready: false,
      decisions: const [],
      protectedManualFieldCount: 1,
      appliedAsrFieldCount: 0,
      blockedOverrideCount: 0,
      blockedManualDeleteCueIds: const [],
      overlapConflictPairs: const ['c1<>c2'],
      blockingIssues: const ['ASR_OVERLAP_CONFLICT'],
    );
  }

  group('CaptionSidecarDeliveryManifestStrip (P0 UI Batch 16 TDD)', () {
    testWidgets(
      'T1: renders 3-format delivery manifest, RTL/Emoji/fallback/ASR protected count, 64-hex manifestSha256, and 4 honesty badges',
      (tester) async {
        final gate = buildReadyGate();
        final bilingual = buildBilingualAss(ready: true);
        final asrPlan = buildReadyAsrPlan();
        final expected = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep01-delivery',
          readinessGate: gate,
          bilingualAudits: [bilingual],
          asrMergePlan: asrPlan,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionSidecarDeliveryManifestStrip(
                  deliveryLabel: 'ep01-delivery',
                  readinessGate: gate,
                  bilingualAudits: [bilingual],
                  asrMergePlan: asrPlan,
                ),
              ),
            ),
          ),
        );

        expect(find.textContaining('ep01-delivery'), findsOneWidget);
        expect(find.text('SRT'), findsOneWidget);
        expect(find.text('WebVTT'), findsOneWidget);
        expect(find.text('ASS'), findsOneWidget);
        expect(find.textContaining(expected.manifestSha256!), findsOneWidget);
        expect(find.textContaining('RTL'), findsOneWidget);
        expect(find.textContaining('Emoji'), findsOneWidget);
        expect(find.textContaining('回退字体'), findsOneWidget);
        expect(find.textContaining('ASR 保护字段: 1'), findsWidgets);
        expect(find.text('绝不烧录字幕'), findsOneWidget);
        expect(find.text('不宣称任意 ASS 无损'), findsOneWidget);
        expect(find.text('ASR 绝不覆盖手改'), findsOneWidget);
        expect(find.text('仅云端 Linux 验证'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: shows all-blocked state and null/unissued manifestSha256 when ASR merge plan is not ready',
      (tester) async {
        final gate = buildReadyGate();
        final blockedAsr = buildBlockedAsrPlan();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionSidecarDeliveryManifestStrip(
                  deliveryLabel: 'ep01-blocked',
                  readinessGate: gate,
                  asrMergePlan: blockedAsr,
                ),
              ),
            ),
          ),
        );

        expect(find.textContaining('未签发 (null)'), findsOneWidget);
        expect(find.textContaining('已阻塞 3'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: inline filters work, touch targets >=48x48dp, and strictly read-only with zero Switch/Checkbox/Slider',
      (tester) async {
        final gate = buildReadyGate();
        final blockedAss = buildBilingualAss(ready: false);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionSidecarDeliveryManifestStrip(
                  deliveryLabel: 'ep01-partial',
                  readinessGate: gate,
                  bilingualAudits: [blockedAss],
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);

        for (final keyName in const [
          'caption_delivery_filter_all',
          'caption_delivery_filter_deliverable',
          'caption_delivery_filter_warning',
          'caption_delivery_filter_blocked',
        ]) {
          final size = tester.getSize(find.byKey(Key(keyName)));
          expect(size.width, greaterThanOrEqualTo(48.0), reason: keyName);
          expect(size.height, greaterThanOrEqualTo(48.0), reason: keyName);
        }

        await tester.tap(
          find.byKey(const Key('caption_delivery_filter_blocked')),
        );
        await tester.pumpAndSettle();
        expect(find.text('ASS'), findsOneWidget);
        expect(find.text('SRT'), findsNothing);
      },
    );
  });
}
