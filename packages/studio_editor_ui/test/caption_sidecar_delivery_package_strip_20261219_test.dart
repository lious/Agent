import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_package_strip.dart';

void main() {
  CaptionExportReadinessGateReport buildGate({
    List<CaptionFormat> formats = const [
      CaptionFormat.srt,
      CaptionFormat.vtt,
      CaptionFormat.ass,
    ],
    bool blockAssFont = false,
  }) {
    final styleAudit = auditCaptionStyleSubsetCompatibility(
      profile: CaptionStyleProfileInput(
        fontFamily: blockAssFont ? 'MissingFont' : 'DejaVu Sans',
        fontSize: 42,
        hasOutlineOrShadow: true,
        sampleText: 'Hello',
      ),
      formats: formats,
      assFontPolicy: AssFontLayoutPolicy(
        requestedFontFamily: blockAssFont ? 'MissingFont' : 'DejaVu Sans',
        availableFontFamilies: blockAssFont
            ? const <String>{}
            : const <String>{'DejaVu Sans'},
      ),
    );
    final fpsAudit = auditCaptionFpsQuantization(
      frameRate: CaptionRationalFrameRate.fps2997,
      cues: const [
        CaptionTimingCueInput(cueId: 'c1', startUs: 1000000, endUs: 2000000),
      ],
      formats: formats,
      maxAllowedDriftUs: 5000,
    );
    return evaluateCaptionExportReadinessGate(
      label: blockAssFont ? 'batch19-ass-blocked' : 'batch19-ready',
      styleAudit: styleAudit,
      fpsAudit: fpsAudit,
    );
  }

  CaptionSidecarBundleResult buildBundle({bool omitAssExport = false}) {
    CaptionSidecarBundleEntry makeEntry(
      CaptionFormat format,
      String? text, {
      Set<String> warnings = const <String>{},
    }) {
      final preflight = CaptionSidecarPreflightReport(
        format: format,
        includeMotion: false,
        exportReady: text != null,
        blockingIssues: text == null
            ? const [
                CaptionSidecarPreflightIssue(
                  code: 'CAPTION_EXPORT_MISSING',
                  description: 'Missing export',
                  blocking: true,
                ),
              ]
            : const [],
        warnings: warnings,
        warningDescriptions: const [],
        overlaps: const [],
        detectedScripts: const ['Latn'],
        hasRtl: false,
        hasEmoji: false,
        hasMultiline: false,
        hasNonIntegerTimecodes: false,
      );
      return CaptionSidecarBundleEntry(
        format: format,
        preflight: preflight,
        export: text == null ? null : CaptionExport(text, warnings),
      );
    }

    const srtText = '1\n00:00:01,000 --> 00:00:02,000\nHello Studio SRT\n';
    const vttText = 'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello Studio VTT\n';
    const assText =
        '[Script Info]\nScriptType: v4.00+\n[Events]\nDialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,SECRET_ASS_CONTENT\n';

    return CaptionSidecarBundleResult(
      allReady: !omitAssExport,
      requestedFormats: const [
        CaptionFormat.ass,
        CaptionFormat.srt,
        CaptionFormat.vtt,
      ],
      blockingFormats: omitAssExport ? const [CaptionFormat.ass] : const [],
      entries: <CaptionFormat, CaptionSidecarBundleEntry>{
        CaptionFormat.srt: makeEntry(
          CaptionFormat.srt,
          srtText,
          warnings: const {'SRT_STYLE_DROPPED'},
        ),
        CaptionFormat.vtt: makeEntry(CaptionFormat.vtt, vttText),
        CaptionFormat.ass: makeEntry(
          CaptionFormat.ass,
          omitAssExport ? null : assText,
        ),
      },
      assFontAudit: null,
    );
  }

  Widget wrap(Widget child) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF12151C),
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  void expectFourHonestyBadges() {
    expect(find.textContaining('永不烧录字幕进 MP4 或预览'), findsOneWidget);
    expect(find.textContaining('不宣称任意 ASS 无损往返'), findsOneWidget);
    expect(find.textContaining('ASR 永不覆盖人工字幕修改'), findsOneWidget);
    expect(find.textContaining('仅云端 Linux 验证'), findsOneWidget);
  }

  group('CaptionSidecarDeliveryPackageStrip (P0 UI Batch 19 TDD)', () {
    testWidgets(
      'T1: assembles & verifies partial package, excludes blocked ASS without leaking content, supports >=48dp inline filter & read-only preview',
      (tester) async {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep01-sidecar-delivery',
          readinessGate: buildGate(blockAssFont: true),
        );
        final bundle = buildBundle();
        final expectedPkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'ep01_main',
          manifest: manifest,
          bundle: bundle,
        );

        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: 'ep01_main',
              manifest: manifest,
              bundle: bundle,
            ),
          ),
        );

        expect(find.text('字幕外挂交付包与完整性校验'), findsOneWidget);
        expect(find.byKey(const Key('caption_package_verification_badge')), findsOneWidget);
        expect(find.text('完整性校验通过'), findsOneWidget);
        expect(find.byKey(const Key('caption_package_integrity_alert_card')), findsNothing);
        expect(find.byKey(const Key('caption_package_error_card')), findsNothing);

        expect(find.textContaining(expectedPkg.packageSha256), findsOneWidget);
        expect(find.textContaining(expectedPkg.manifestSha256), findsOneWidget);
        expect(find.textContaining(expectedPkg.sourceReadinessSha256), findsOneWidget);

        expect(find.byKey(const Key('caption_package_included_srt')), findsOneWidget);
        expect(find.byKey(const Key('caption_package_included_vtt')), findsOneWidget);
        expect(find.byKey(const Key('caption_package_included_ass')), findsNothing);
        expect(find.byKey(const Key('caption_package_excluded_ass')), findsOneWidget);

        // Blocked ASS content must never leak.
        expect(find.textContaining('SECRET_ASS_CONTENT'), findsNothing);

        // Verify >= 48x48dp touch targets on inline filter chips and preview toggle.
        for (final key in const [
          Key('caption_package_filter_all'),
          Key('caption_package_filter_included'),
          Key('caption_package_filter_excluded'),
          Key('caption_package_preview_toggle_srt'),
          Key('caption_package_preview_toggle_vtt'),
        ]) {
          final size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }

        // Inline read-only preview toggle for SRT (zero modal popups).
        expect(find.byKey(const Key('caption_package_preview_content_srt')), findsNothing);
        await tester.ensureVisible(find.byKey(const Key('caption_package_preview_toggle_srt')));
        await tester.tap(find.byKey(const Key('caption_package_preview_toggle_srt')));
        await tester.pump();
        expect(find.byKey(const Key('caption_package_preview_content_srt')), findsOneWidget);
        expect(find.textContaining('Hello Studio SRT'), findsOneWidget);

        // Collapse preview back.
        await tester.tap(find.byKey(const Key('caption_package_preview_toggle_srt')));
        await tester.pump();
        expect(find.byKey(const Key('caption_package_preview_content_srt')), findsNothing);

        // Filter to excluded only -> included cards hidden, excluded ASS visible.
        await tester.ensureVisible(find.byKey(const Key('caption_package_filter_excluded')));
        await tester.tap(find.byKey(const Key('caption_package_filter_excluded')));
        await tester.pump();
        expect(find.byKey(const Key('caption_package_included_srt')), findsNothing);
        expect(find.byKey(const Key('caption_package_excluded_ass')), findsOneWidget);

        // Filter to included only -> included cards visible, excluded hidden.
        await tester.tap(find.byKey(const Key('caption_package_filter_included')));
        await tester.pump();
        expect(find.byKey(const Key('caption_package_included_srt')), findsOneWidget);
        expect(find.byKey(const Key('caption_package_excluded_ass')), findsNothing);

        expectFourHonestyBadges();
      },
    );

    testWidgets(
      'T2: verifyOnly mode surfaces tampered content/digest with fail-closed integrity alert card & 4 honesty badges',
      (tester) async {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep02-tamper-check',
          readinessGate: buildGate(),
        );
        final bundle = buildBundle();
        final validPkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'ep02_main',
          manifest: manifest,
          bundle: bundle,
        );

        final first = validPkg.includedFiles.first;
        final tamperedPkg = CaptionSidecarDeliveryPackage(
          deliveryLabel: validPkg.deliveryLabel,
          baseFileName: validPkg.baseFileName,
          manifestSha256: validPkg.manifestSha256,
          sourceReadinessSha256: validPkg.sourceReadinessSha256,
          includedFiles: [
            CaptionSidecarPackagedFile(
              format: first.format,
              fileName: first.fileName,
              verdict: first.verdict,
              content: '${first.content}TAMPERED',
              byteLength: first.byteLength,
              contentSha256: first.contentSha256,
              warningCodes: first.warningCodes,
            ),
            ...validPkg.includedFiles.skip(1),
          ],
          excludedFormats: validPkg.excludedFormats,
          packageSha256: validPkg.packageSha256,
        );
        final verification = verifyCaptionSidecarDeliveryPackage(tamperedPkg);
        expect(verification.valid, isFalse);

        await tester.pumpWidget(
          wrap(CaptionSidecarDeliveryPackageStrip.verifyOnly(package: tamperedPkg)),
        );

        expect(find.text('完整性校验失败'), findsOneWidget);
        expect(find.byKey(const Key('caption_package_integrity_alert_card')), findsOneWidget);
        expect(find.textContaining('FILE_SHA256_MISMATCH:srt'), findsOneWidget);
        expect(find.textContaining('PACKAGE_SHA256_MISMATCH'), findsOneWidget);
        expect(find.text('expectedPackageSha256: ${verification.expectedPackageSha256}'), findsOneWidget);
        expect(find.text('actualPackageSha256: ${verification.actualPackageSha256}'), findsOneWidget);
        expectFourHonestyBadges();
      },
    );

    testWidgets(
      'T3: assembly fail-closed renders inline error card for path traversal baseFileName and all-blocked manifest',
      (tester) async {
        final readyManifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep03-bad-name',
          readinessGate: buildGate(),
        );
        final bundle = buildBundle();

        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: '../evil',
              manifest: readyManifest,
              bundle: bundle,
            ),
          ),
        );

        expect(find.byKey(const Key('caption_package_error_card')), findsOneWidget);
        expect(find.textContaining('baseFileName'), findsOneWidget);
        expectFourHonestyBadges();

        // All-blocked manifest (only ASS requested and ASS font missing).
        final allBlockedManifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep03-all-blocked',
          readinessGate: buildGate(
            formats: const [CaptionFormat.ass],
            blockAssFont: true,
          ),
        );

        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: 'ep03_main',
              manifest: allBlockedManifest,
              bundle: bundle,
            ),
          ),
        );

        expect(find.byKey(const Key('caption_package_error_card')), findsOneWidget);
        expect(find.textContaining('manifestSha256'), findsOneWidget);
        expectFourHonestyBadges();
      },
    );
  });
}
