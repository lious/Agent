import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_bilingual_sidecar_audit_strip.dart';

doc.BilingualSubtitleTrack _sampleBilingualTrack({
  int startMs = 33,
  int endMs = 1267,
}) {
  return doc.BilingualSubtitleTrack(
    primaryLanguage: 'zh-Hans',
    secondaryLanguage: 'ar',
    cues: [
      doc.BilingualSubtitleCue(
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
}

doc.AssFontLayoutPolicy _fullPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'MissingBrand',
    fallbackFontFamilies: ['NotoFull'],
    availableFontFamilies: {'NotoFull'},
    scriptCoverage: {
      'NotoFull': {'Han', 'Arab', 'Latn', 'Zsye'},
    },
  );
}

doc.AssFontLayoutPolicy _latinOnlyPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'LatinOnly',
    fallbackFontFamilies: [],
    availableFontFamilies: {'LatinOnly'},
    scriptCoverage: {
      'LatinOnly': {'Latn'},
    },
  );
}

doc.BilingualLayoutRequest _tightLayout() {
  return const doc.BilingualLayoutRequest(
    playResX: 1280,
    playResY: 720,
    safeAreaInsets: [0.05, 0.40, 0.05, 0.40],
    primaryFontSize: 96,
    secondaryToPrimaryRatio: 0.8,
    lineHeight: 1.2,
    gapPx: 16,
    minGapPx: 4,
    primaryLineCount: 2,
    secondaryLineCount: 2,
    stack: doc.BilingualStack.secondaryBelow,
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('CaptionBilingualSidecarAuditStrip (UI Batch 11 TDD)', () {
    testWidgets(
      'T1: switches SRT/WebVTT/ASS & BilingualStack inline, surfaces dual scripts, RTL/Emoji, font fallback, layout compression & drift',
      (tester) async {
        doc.BilingualCaptionSidecarAuditReport? latest;
        await tester.pumpWidget(
          _wrap(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.srt,
              fontPolicy: _fullPolicy(),
              layoutRequest: _tightLayout(),
              onReportUpdated: (report) => latest = report,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(latest, isNotNull);
        expect(latest!.format, doc.CaptionFormat.srt);
        expect(latest!.stack, doc.BilingualStack.secondaryBelow);
        expect(latest!.ready, isTrue);
        expect(latest!.lossless, isFalse);
        expect(latest!.hasRtl, isTrue);
        expect(latest!.hasEmoji, isTrue);
        expect(find.textContaining('RTL'), findsWidgets);
        expect(find.textContaining('Emoji'), findsWidgets);
        expect(find.textContaining('Han'), findsWidgets);
        expect(find.textContaining('Arab'), findsWidgets);

        await tester.tap(
          find.byKey(const Key('bilingual_caption_stack_primary_below')),
        );
        await tester.pumpAndSettle();
        expect(latest!.stack, doc.BilingualStack.primaryBelow);

        await tester.tap(
          find.byKey(const Key('bilingual_caption_format_vtt')),
        );
        await tester.pumpAndSettle();
        expect(latest!.format, doc.CaptionFormat.vtt);
        expect(latest!.ready, isTrue);

        await tester.tap(
          find.byKey(const Key('bilingual_caption_format_ass')),
        );
        await tester.pumpAndSettle();
        expect(latest!.format, doc.CaptionFormat.ass);
        expect(latest!.ready, isTrue);
        expect(latest!.fallbackFontUsed, isTrue);
        expect(latest!.resolvedAssFontFamily, 'NotoFull');
        expect(latest!.layoutChecked, isTrue);
        expect(latest!.layoutCompressed, isTrue);
        expect(latest!.quantizedCueIds, contains('bi-1'));
        expect(find.textContaining('NotoFull'), findsWidgets);
        expect(find.textContaining('bi-1'), findsWidgets);
        expect(find.textContaining('有损'), findsWidgets);
      },
    );

    testWidgets(
      'T2: fail-closed blocks ASS when fontPolicy is missing or script coverage is incomplete',
      (tester) async {
        doc.BilingualCaptionSidecarAuditReport? missingPolicyReport;
        await tester.pumpWidget(
          _wrap(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.ass,
              onReportUpdated: (report) => missingPolicyReport = report,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(missingPolicyReport, isNotNull);
        expect(missingPolicyReport!.ready, isFalse);
        expect(
          missingPolicyReport!.blockingIssues.map((e) => e.code),
          contains('ASS_EXPORT_FONT_POLICY_REQUIRED'),
        );
        expect(
          find.textContaining('ASS_EXPORT_FONT_POLICY_REQUIRED'),
          findsWidgets,
        );

        doc.BilingualCaptionSidecarAuditReport? missingScriptReport;
        await tester.pumpWidget(
          _wrap(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _latinOnlyPolicy(),
              onReportUpdated: (report) => missingScriptReport = report,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(missingScriptReport, isNotNull);
        expect(missingScriptReport!.ready, isFalse);
        expect(missingScriptReport!.missingScripts, containsAll(['Arab', 'Han']));
        expect(find.textContaining('已阻断'), findsWidgets);
        expect(find.textContaining('Arab'), findsWidgets);
      },
    );

    testWidgets(
      'T3: enforces >=48x48dp touch targets, zero modal dialogs, and permanent never-burn-in & no-arbitrary-lossless-ASS notice',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _fullPolicy(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final controlKeys = <Key>[
          const Key('bilingual_caption_format_srt'),
          const Key('bilingual_caption_format_vtt'),
          const Key('bilingual_caption_format_ass'),
          const Key('bilingual_caption_stack_secondary_below'),
          const Key('bilingual_caption_stack_primary_below'),
          const Key('bilingual_caption_rerun_audit_btn'),
        ];
        for (final key in controlKeys) {
          final size = tester.getSize(find.byKey(key));
          expect(
            size.width,
            greaterThanOrEqualTo(48.0),
            reason: '$key width must be >= 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(48.0),
            reason: '$key height must be >= 48dp',
          );
        }

        await tester.tap(
          find.byKey(const Key('bilingual_caption_rerun_audit_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.textContaining('仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返'),
          findsOneWidget,
        );
      },
    );
  });
}
