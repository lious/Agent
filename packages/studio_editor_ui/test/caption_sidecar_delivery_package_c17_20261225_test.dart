import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_package_strip.dart';

void main() {
  CaptionExportReadinessGateReport buildGate({
    String label = 'c17-ready',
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
        sampleText: 'Hello C17',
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
      label: label,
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

    const srtText = '1\n00:00:01,000 --> 00:00:02,000\nHello Studio SRT C17\n';
    const vttText =
        'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello Studio VTT C17\n';
    const assText =
        '[Script Info]\nScriptType: v4.00+\n[Events]\nDialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,Hello Studio ASS C17\n';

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
        CaptionFormat.vtt: makeEntry(
          CaptionFormat.vtt,
          vttText,
          warnings: const {'VTT_STYLE_SUBSET'},
        ),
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
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: child,
          ),
        ),
      ),
    );
  }

  void expectFourHonestyBadges() {
    expect(find.text('永不烧录字幕进 MP4 或预览'), findsOneWidget);
    expect(find.text('不宣称任意 ASS 无损往返'), findsOneWidget);
    expect(find.text('ASR 永不覆盖人工字幕修改'), findsOneWidget);
    expect(find.text('仅云端 Linux 验证，不宣称六端真机验收'), findsOneWidget);
  }

  group('Slice C17: CaptionSidecarDeliveryPackageStrip polish TDD', () {
    testWidgets(
      'T1: dual constructors preserve verification badge, tamper alert, read-only guard, and 4 honesty badges',
      (tester) async {
        final blockedAssManifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep17-partial',
          readinessGate: buildGate(label: 'ep17-partial', blockAssFont: true),
        );
        final bundle = buildBundle();

        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: 'episode_17_main',
              manifest: blockedAssManifest,
              bundle: bundle,
            ),
          ),
        );

        expect(
          find.byKey(const Key('caption_package_verification_badge')),
          findsOneWidget,
        );
        expect(find.text('完整性校验通过'), findsOneWidget);
        expect(
          find.byKey(const Key('caption_package_included_srt')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_package_included_vtt')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_package_excluded_ass')),
          findsOneWidget,
        );
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);
        expectFourHonestyBadges();

        // verifyOnly tampered path
        final validPkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'episode_17_verify',
          manifest: buildCaptionSidecarDeliveryManifest(
            deliveryLabel: 'ep17-verify',
            readinessGate: buildGate(label: 'ep17-verify'),
          ),
          bundle: bundle,
        );
        final tamperedPkg = CaptionSidecarDeliveryPackage(
          deliveryLabel: validPkg.deliveryLabel,
          baseFileName: validPkg.baseFileName,
          manifestSha256: validPkg.manifestSha256,
          sourceReadinessSha256: validPkg.sourceReadinessSha256,
          includedFiles: validPkg.includedFiles,
          excludedFormats: validPkg.excludedFormats,
          packageSha256: '0' * 64,
        );

        await tester.pumpWidget(
          wrap(CaptionSidecarDeliveryPackageStrip.verifyOnly(package: tamperedPkg)),
        );

        expect(find.text('完整性校验失败'), findsOneWidget);
        expect(
          find.byKey(const Key('caption_package_integrity_alert_card')),
          findsOneWidget,
        );
        expectFourHonestyBadges();
      },
    );

    testWidgets(
      'T2: accent filter chips update Semantics(selected) and show inline empty state when filter has zero matches',
      (tester) async {
        final readyManifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep17-all-ready',
          readinessGate: buildGate(label: 'ep17-all-ready'),
        );
        final bundle = buildBundle();

        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: 'episode_17_ready',
              manifest: readyManifest,
              bundle: bundle,
            ),
          ),
        );

        expect(find.text('全部 (3)'), findsOneWidget);
        expect(find.text('已打包文件 (3)'), findsOneWidget);
        expect(find.text('已排除格式 (0)'), findsOneWidget);
        expect(
          find.byKey(const Key('caption_package_filter_empty')),
          findsNothing,
        );

        // Tap excluded filter when excludedFormats is empty -> inline empty state
        await tester.tap(find.byKey(const Key('caption_package_filter_excluded')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption_package_filter_empty')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_package_included_srt')),
          findsNothing,
        );

        final excludedSemanticsWidget = find.ancestor(
          of: find.byKey(const Key('caption_package_filter_excluded')),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.selected == true,
          ),
        );
        expect(excludedSemanticsWidget, findsOneWidget);

        // Switch back to all -> empty state disappears
        await tester.tap(find.byKey(const Key('caption_package_filter_all')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption_package_filter_empty')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('caption_package_included_srt')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic package summary, clipboard copy, 3-way auto-reset receipt, and Fail-Closed hiding',
      (tester) async {
        expect(
          CaptionSidecarDeliveryPackageStrip.permanentHonestyLocks,
          containsAll(<String>[
            'burnedIntoMp4OrPreview=false',
            'claimsArbitraryAssLosslessRoundtrip=false',
            'asrNeverOverwritesManual=true',
            'hasAnyRealDeviceVerification=false',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
            'i023Closed=false',
          ]),
        );

        final manifestA = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep17-summary-a',
          readinessGate: buildGate(label: 'ep17-summary-a', blockAssFont: true),
        );
        final manifestB = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep17-summary-b',
          readinessGate: buildGate(label: 'ep17-summary-b'),
        );
        final bundle = buildBundle();

        final pkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'episode_17_sum',
          manifest: manifestA,
          bundle: bundle,
        );
        final verification = verifyCaptionSidecarDeliveryPackage(pkg);
        final summary1 =
            CaptionSidecarDeliveryPackageStrip.buildDeterministicPackageSummaryText(
              pkg,
              verification,
            );
        final summary2 =
            CaptionSidecarDeliveryPackageStrip.buildDeterministicPackageSummaryText(
              pkg,
              verification,
            );
        expect(summary1, equals(summary2));
        expect(summary1, contains('packageSha256=${pkg.packageSha256}'));
        expect(summary1, contains('manifestSha256=${pkg.manifestSha256}'));
        expect(
          summary1,
          contains('sourceReadinessSha256=${pkg.sourceReadinessSha256}'),
        );
        for (final lock
            in CaptionSidecarDeliveryPackageStrip.permanentHonestyLocks) {
          expect(summary1, contains(lock));
        }

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiedText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: 'episode_17_sum',
              manifest: manifestA,
              bundle: bundle,
            ),
          ),
        );

        expect(
          find.byKey(const Key('caption_package_copy_summary_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsNothing,
        );

        // Tap copy -> writes deterministic summary & shows inline receipt
        await tester.tap(
          find.byKey(const Key('caption_package_copy_summary_btn')),
        );
        await tester.pumpAndSettle();

        expect(copiedText, equals(summary1));
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsOneWidget,
        );

        // Reset path 1: switch filter chip
        await tester.tap(
          find.byKey(const Key('caption_package_filter_included')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsNothing,
        );

        // Copy again, then reset path 2: toggle read-only preview
        await tester.tap(
          find.byKey(const Key('caption_package_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('caption_package_preview_toggle_srt')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('caption_package_preview_toggle_srt')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsNothing,
        );

        // Copy again, then reset path 3: didUpdateWidget input change
        await tester.ensureVisible(
          find.byKey(const Key('caption_package_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('caption_package_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: 'episode_17_sum_b',
              manifest: manifestB,
              bundle: bundle,
            ),
          ),
        );
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsNothing,
        );

        // Fail-Closed assembly error hides copy button, receipt, and filter bar
        await tester.pumpWidget(
          wrap(
            CaptionSidecarDeliveryPackageStrip(
              baseFileName: '../evil_traversal',
              manifest: manifestB,
              bundle: bundle,
            ),
          ),
        );
        expect(
          find.byKey(const Key('caption_package_error_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_package_copy_summary_btn')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('caption_package_copied_badge')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('caption_package_filter_all')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
      (tester) async {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel:
              'ep17-very-long-desktop-mobile-sidecar-delivery-package-label',
          readinessGate: buildGate(
            label: 'ep17-very-long-readiness-gate-label',
            blockAssFont: true,
          ),
        );
        final bundle = buildBundle();

        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            wrap(
              CaptionSidecarDeliveryPackageStrip(
                baseFileName: 'episode_17_long_sidecar_delivery_package_name',
                manifest: manifest,
                bundle: bundle,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Expected zero RenderFlex overflow at $size',
          );

          for (final key in const <Key>[
            Key('caption_package_filter_all'),
            Key('caption_package_filter_included'),
            Key('caption_package_filter_excluded'),
            Key('caption_package_copy_summary_btn'),
            Key('caption_package_preview_toggle_srt'),
          ]) {
            final boxSize = tester.getSize(find.byKey(key));
            expect(
              boxSize.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width < 48dp at $size',
            );
            expect(
              boxSize.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height < 48dp at $size',
            );
          }
        }
      },
    );

    test('T5: static Web-safe & redline guard on lib/caption_sidecar_delivery_package_strip.dart', () {
      final file = File('lib/caption_sidecar_delivery_package_strip.dart');
      expect(file.existsSync(), isTrue);
      final lines = file.readAsLinesSync();
      final code = lines
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_editor_ui/studio_editor_ui.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer(',
        'Timer.periodic',
        'CaptionStore',
        'burnSubtitle',
      ]) {
        expect(code.contains(forbidden), isFalse, reason: 'Forbidden: $forbidden');
      }

      for (final lock in const <String>[
        'burnedIntoMp4OrPreview=false',
        'claimsArbitraryAssLosslessRoundtrip=false',
        'asrNeverOverwritesManual=true',
        'hasAnyRealDeviceVerification=false',
        'sixPlatformVerified=false',
        'previewExportConsistent=false',
        'i023Closed=false',
      ]) {
        expect(code.contains(lock), isTrue, reason: 'Missing lock: $lock');
      }
    });
  });
}
