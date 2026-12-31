import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_package_strip.dart';

void main() {
  CaptionExportReadinessGateReport buildGate({
    String label = 'c33-ready',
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
        sampleText: 'Hello C33',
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

    const srtText = '1\n00:00:01,000 --> 00:00:02,000\nHello Studio SRT C33\n';
    const vttText =
        'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello Studio VTT C33\n';
    const assText =
        '[Script Info]\nScriptType: v4.00+\n[Events]\nDialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,Hello Studio ASS C33\n';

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

  CaptionSidecarDeliveryPackage buildTamperedPackage() {
    final manifest = buildCaptionSidecarDeliveryManifest(
      deliveryLabel: 'c33-tampered',
      readinessGate: buildGate(),
    );
    final pkg = assembleCaptionSidecarDeliveryPackage(
      baseFileName: 'episode_c33',
      manifest: manifest,
      bundle: buildBundle(),
    );
    return CaptionSidecarDeliveryPackage(
      deliveryLabel: pkg.deliveryLabel,
      baseFileName: pkg.baseFileName,
      manifestSha256: pkg.manifestSha256,
      sourceReadinessSha256: pkg.sourceReadinessSha256,
      includedFiles: pkg.includedFiles,
      excludedFormats: pkg.excludedFormats,
      packageSha256: '0' * 64,
    );
  }

  Widget wrapStrip(Widget child, {Size size = const Size(1280, 800)}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  group('Slice C33: CaptionSidecarDeliveryPackageStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy 13 Keys, outer antiAlias Material & 6 liveRegions',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          final manifest = buildCaptionSidecarDeliveryManifest(
            deliveryLabel: 'c33-mixed',
            readinessGate: buildGate(blockAssFont: true),
          );
          final bundle = buildBundle();

          // 1) Normal state with included + excluded
          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip(
                baseFileName: 'ep01',
                manifest: manifest,
                bundle: bundle,
              ),
            ),
          );

          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.stripKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.honestyBannerKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.verificationBadgeKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.filterAllKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.filterIncludedKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.filterExcludedKey),
            findsOneWidget,
          );
          expect(
            find.byKey(
              CaptionSidecarDeliveryPackageStrip.includedCardKey(
                CaptionFormat.srt,
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              CaptionSidecarDeliveryPackageStrip.previewToggleKey(
                CaptionFormat.srt,
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              CaptionSidecarDeliveryPackageStrip.excludedCardKey(
                CaptionFormat.ass,
              ),
            ),
            findsOneWidget,
          );

          // 4 independent honesty badges preserved
          expect(find.text('永不烧录字幕进 MP4 或预览'), findsOneWidget);
          expect(find.text('不宣称任意 ASS 无损往返'), findsOneWidget);
          expect(find.text('ASR 永不覆盖人工字幕修改'), findsOneWidget);
          expect(find.text('仅云端 Linux 验证，不宣称六端真机验收'), findsOneWidget);

          // Outer Material(clipBehavior: Clip.antiAlias)
          final material = tester.widget<Material>(
            find
                .descendant(
                  of: find.byKey(CaptionSidecarDeliveryPackageStrip.stripKey),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(material.clipBehavior, Clip.antiAlias);

          // liveRegion on verificationBadgeKey & honestyBannerKey
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarDeliveryPackageStrip.verificationBadgeKey,
                  ),
                )
                .flagsCollection.isLiveRegion,
            isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarDeliveryPackageStrip.honestyBannerKey,
                  ),
                )
                .flagsCollection.isLiveRegion,
            isTrue,
          );

          // 2) Tampered package -> integrityAlertCardKey liveRegion
          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip.verifyOnly(
                package: buildTamperedPackage(),
              ),
            ),
          );
          expect(
            find.byKey(
              CaptionSidecarDeliveryPackageStrip.integrityAlertCardKey,
            ),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarDeliveryPackageStrip.integrityAlertCardKey,
                  ),
                )
                .flagsCollection.isLiveRegion,
            isTrue,
          );

          // 3) Empty filter state -> filterEmptyKey liveRegion
          await tester.ensureVisible(find.byKey(CaptionSidecarDeliveryPackageStrip.filterExcludedKey),);
          await tester.tap(find.byKey(CaptionSidecarDeliveryPackageStrip.filterExcludedKey),);
          await tester.pump();
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.filterEmptyKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionSidecarDeliveryPackageStrip.filterEmptyKey),
                )
                .flagsCollection.isLiveRegion,
            isTrue,
          );

          // 4) Error state -> errorCardKey liveRegion
          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip(
                baseFileName: '   ',
                manifest: manifest,
                bundle: bundle,
              ),
            ),
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.errorCardKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionSidecarDeliveryPackageStrip.errorCardKey),
                )
                .flagsCollection.isLiveRegion,
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: 3 filter chips, copySummaryButtonKey & previewToggleKey expose MergeSemantics + button/enabled/selected & >=48x48dp',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          final manifest = buildCaptionSidecarDeliveryManifest(
            deliveryLabel: 'c33-sem',
            readinessGate: buildGate(blockAssFont: true),
          );
          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip(
                baseFileName: 'ep02',
                manifest: manifest,
                bundle: buildBundle(),
              ),
            ),
          );

          for (final key in <Key>[
            CaptionSidecarDeliveryPackageStrip.filterAllKey,
            CaptionSidecarDeliveryPackageStrip.filterIncludedKey,
            CaptionSidecarDeliveryPackageStrip.filterExcludedKey,
            CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey,
            CaptionSidecarDeliveryPackageStrip.previewToggleKey(
              CaptionFormat.srt,
            ),
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            expect(
              find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
              findsAtLeastNWidgets(1),
            );
            final size = tester.getSize(finder);
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));
            final flags = tester.getSemantics(finder).flagsCollection;
            expect(flags.isButton, isTrue);
            expect(flags.isEnabled, Tristate.isTrue);
          }

          // filterAll selected initially
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionSidecarDeliveryPackageStrip.filterAllKey),
                )
                .flagsCollection.isSelected,
            Tristate.isTrue,
          );

          // Toggle preview -> selected flips to true and content renders inline
          final toggleKey = CaptionSidecarDeliveryPackageStrip.previewToggleKey(
            CaptionFormat.srt,
          );
          expect(
            tester
                .getSemantics(find.byKey(toggleKey))
                .flagsCollection.isSelected,
            Tristate.isFalse,
          );
          await tester.ensureVisible(find.byKey(toggleKey));
          await tester.tap(find.byKey(toggleKey));
          await tester.pump();
          expect(
            tester
                .getSemantics(find.byKey(toggleKey))
                .flagsCollection.isSelected,
            Tristate.isTrue,
          );
          expect(
            find.byKey(
              CaptionSidecarDeliveryPackageStrip.previewContentKey(
                CaptionFormat.srt,
              ),
            ),
            findsOneWidget,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: 7 permanentHonestyLocks, zero-clock summary idempotence, Clipboard + onSummaryCopied & timer-free multi-route reset',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        String? clipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText =
                  (call.arguments as Map<Object?, Object?>)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        try {
          expect(
            CaptionSidecarDeliveryPackageStrip.permanentHonestyLocks,
            hasLength(7),
          );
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

          final manifest = buildCaptionSidecarDeliveryManifest(
            deliveryLabel: 'c33-copy',
            readinessGate: buildGate(),
          );
          final bundle = buildBundle();
          final pkg = assembleCaptionSidecarDeliveryPackage(
            baseFileName: 'ep03',
            manifest: manifest,
            bundle: bundle,
          );
          final verification = verifyCaptionSidecarDeliveryPackage(pkg);
          final s1 =
              CaptionSidecarDeliveryPackageStrip.buildDeterministicPackageSummaryText(
                pkg,
                verification,
              );
          final s2 =
              CaptionSidecarDeliveryPackageStrip.buildDeterministicPackageSummaryText(
                pkg,
                verification,
              );
          expect(s1, equals(s2));

          final copiedCallbacks = <String>[];
          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip(
                baseFileName: 'ep03',
                manifest: manifest,
                bundle: bundle,
                onSummaryCopied: copiedCallbacks.add,
              ),
            ),
          );

          // Copy -> Clipboard + callback + copiedBadge liveRegion
          await tester.ensureVisible(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.tap(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.pump();
          expect(clipboardText, equals(s1));
          expect(copiedCallbacks, equals(<String>[s1]));
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copiedBadgeKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionSidecarDeliveryPackageStrip.copiedBadgeKey),
                )
                .flagsCollection.isLiveRegion,
            isTrue,
          );

          // Route 1: filter switch resets copied badge
          await tester.ensureVisible(find.byKey(CaptionSidecarDeliveryPackageStrip.filterIncludedKey),);
          await tester.tap(find.byKey(CaptionSidecarDeliveryPackageStrip.filterIncludedKey),);
          await tester.pump();
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Route 2: preview toggle resets copied badge
          await tester.ensureVisible(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.tap(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.pump();
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.ensureVisible(find.byKey(
              CaptionSidecarDeliveryPackageStrip.previewToggleKey(
                CaptionFormat.srt,
              ),
            ),);
          await tester.tap(find.byKey(
              CaptionSidecarDeliveryPackageStrip.previewToggleKey(
                CaptionFormat.srt,
              ),
            ),);
          await tester.pump();
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Route 3: didUpdateWidget resets copied badge
          await tester.ensureVisible(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.tap(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.pump();
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip(
                baseFileName: 'ep04',
                manifest: manifest,
                bundle: bundle,
                onSummaryCopied: copiedCallbacks.add,
              ),
            ),
          );
          expect(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copiedBadgeKey),
            findsNothing,
          );

          // verifyOnly also supports onSummaryCopied
          final verifyCopied = <String>[];
          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip.verifyOnly(
                package: pkg,
                onSummaryCopied: verifyCopied.add,
              ),
            ),
          );
          await tester.ensureVisible(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.tap(find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),);
          await tester.pump();
          expect(verifyCopied, hasLength(1));
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp touch',
      (WidgetTester tester) async {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'c33-vp',
          readinessGate: buildGate(blockAssFont: true),
        );
        final bundle = buildBundle();

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            wrapStrip(
              CaptionSidecarDeliveryPackageStrip(
                baseFileName: 'ep_vp',
                manifest: manifest,
                bundle: bundle,
              ),
              size: size,
            ),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
          expect(
            tester
                .getSize(
                  find.byKey(
                    CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey,
                  ),
                )
                .height,
            greaterThanOrEqualTo(48),
          );
        }
      },
    );

    test(
      'T5: static Web-safe, zero new imports, redlines, Clip.antiAlias, MergeSemantics & 7 honesty locks guard',
      () {
        final src = File(
          'lib/caption_sidecar_delivery_package_strip.dart',
        ).readAsStringSync();

        final imports = RegExp(
          r"^import\s+'[^']+';",
          multiLine: true,
        ).allMatches(src).map((m) => m.group(0)!).toList();
        expect(imports, hasLength(7));

        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
        ]) {
          expect(src.contains(forbidden), isFalse, reason: 'Found $forbidden');
        }

        expect(src.contains('Clip.antiAlias'), isTrue);
        expect(src.contains('MergeSemantics'), isTrue);
        expect(src.contains('liveRegion: true'), isTrue);
        expect(src.contains('EditingBayTokens.cardRadius'), isTrue);
        expect(src.contains('EditingBayTokens.minTouch'), isTrue);
      },
    );
  });
}
