import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_fps_quantization_audit.dart';
import 'package:studio_document/caption_overlap_conflict_audit.dart';
import 'package:studio_document/caption_style_subset_audit.dart';
import 'package:studio_editor_ui/caption_export_readiness_gate_strip.dart';

void main() {
  CaptionStyleSubsetAuditReport buildStyleAudit() {
    return auditCaptionStyleSubsetCompatibility(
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
  }

  CaptionFpsQuantizationAuditReport buildFpsAudit() {
    return auditCaptionFpsQuantization(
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
  }

  CaptionOverlapConflictAuditReport buildOverlapConflictAudit() {
    return auditCaptionOverlapConflicts(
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
  }

  group('CaptionExportReadinessGateStrip (P0 UI Batch 16 TDD)', () {
    testWidgets(
      'T1: renders 3-format readiness, 64-hex readinessSha256, and 4 non-dismissible honesty badges',
      (tester) async {
        final styleAudit = buildStyleAudit();
        final fpsAudit = buildFpsAudit();
        final expected = evaluateCaptionExportReadinessGate(
          label: 'ep01-readiness',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionExportReadinessGateStrip(
                  label: 'ep01-readiness',
                  styleAudit: styleAudit,
                  fpsAudit: fpsAudit,
                ),
              ),
            ),
          ),
        );

        expect(find.textContaining('ep01-readiness'), findsOneWidget);
        expect(find.text('SRT'), findsOneWidget);
        expect(find.text('WebVTT'), findsOneWidget);
        expect(find.text('ASS'), findsOneWidget);
        expect(find.textContaining(expected.readinessSha256), findsOneWidget);
        expect(find.text('绝不烧录字幕'), findsOneWidget);
        expect(find.text('不宣称任意 ASS 无损'), findsOneWidget);
        expect(find.text('ASR 绝不覆盖手改'), findsOneWidget);
        expect(find.text('仅云端 Linux 验证'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: toggling inline blockOnOverlapConflicts switch recomputes verdict and readinessSha256',
      (tester) async {
        final styleAudit = buildStyleAudit();
        final fpsAudit = buildFpsAudit();
        final overlapAudit = buildOverlapConflictAudit();
        final reports = <CaptionExportReadinessGateReport>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionExportReadinessGateStrip(
                  label: 'overlap-check',
                  styleAudit: styleAudit,
                  fpsAudit: fpsAudit,
                  overlapAudit: overlapAudit,
                  initialBlockOnOverlapConflicts: true,
                  onReportChanged: reports.add,
                ),
              ),
            ),
          ),
        );

        expect(reports, isNotEmpty);
        expect(reports.last.allRequestedFormatsExportable, isFalse);
        expect(reports.last.blockedFormats.length, 3);
        final blockedSha = reports.last.readinessSha256;

        final toggleFinder = find.byKey(
          const Key('caption_readiness_block_overlap_toggle'),
        );
        expect(toggleFinder, findsOneWidget);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(reports.last.allRequestedFormatsExportable, isTrue);
        expect(reports.last.blockedFormats, isEmpty);
        expect(reports.last.readinessSha256, isNot(blockedSha));
      },
    );

    testWidgets(
      'T3: inline verdict filter chips filter formats and all interactive controls meet >=48x48dp touch target',
      (tester) async {
        final styleAudit = buildStyleAudit();
        final fpsAudit = buildFpsAudit();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionExportReadinessGateStrip(
                  label: 'filter-check',
                  styleAudit: styleAudit,
                  fpsAudit: fpsAudit,
                ),
              ),
            ),
          ),
        );

        for (final keyName in const [
          'caption_readiness_block_overlap_toggle',
          'caption_readiness_filter_all',
          'caption_readiness_filter_ready',
          'caption_readiness_filter_warning',
          'caption_readiness_filter_blocked',
        ]) {
          final size = tester.getSize(find.byKey(Key(keyName)));
          expect(size.width, greaterThanOrEqualTo(48.0), reason: keyName);
          expect(size.height, greaterThanOrEqualTo(48.0), reason: keyName);
        }

        await tester.tap(
          find.byKey(const Key('caption_readiness_filter_blocked')),
        );
        await tester.pumpAndSettle();
        expect(find.text('当前筛选条件下无匹配格式'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('caption_readiness_filter_warning')),
        );
        await tester.pumpAndSettle();
        expect(find.text('SRT'), findsOneWidget);
      },
    );
  });
}
