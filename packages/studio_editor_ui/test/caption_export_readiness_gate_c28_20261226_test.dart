import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_fps_quantization_audit.dart';
import 'package:studio_document/caption_overlap_conflict_audit.dart';
import 'package:studio_document/caption_style_subset_audit.dart';
import 'package:studio_editor_ui/caption_export_readiness_gate_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

void main() {
  CaptionStyleSubsetAuditReport buildStyleAudit({
    bool hasOutlineOrShadow = false,
    List<CaptionFormat> formats = const [
      CaptionFormat.srt,
      CaptionFormat.vtt,
      CaptionFormat.ass,
    ],
  }) {
    return auditCaptionStyleSubsetCompatibility(
      profile: CaptionStyleProfileInput(
        fontFamily: 'DejaVu Sans',
        fontSize: 42,
        hasOutlineOrShadow: hasOutlineOrShadow,
        sampleText: '你好，剪映字幕测试',
      ),
      formats: formats,
      assFontPolicy: AssFontLayoutPolicy(
        requestedFontFamily: 'DejaVu Sans',
        availableFontFamilies: const {'DejaVu Sans'},
      ),
    );
  }

  CaptionFpsQuantizationAuditReport buildFpsAudit({
    List<CaptionFormat> formats = const [
      CaptionFormat.srt,
      CaptionFormat.vtt,
      CaptionFormat.ass,
    ],
  }) {
    return auditCaptionFpsQuantization(
      frameRate: CaptionRationalFrameRate.fps24,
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

  Widget wrapHost(Widget child) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  group('Slice C28: CaptionExportReadinessGateStrip CapCut polish (TDD)', () {
    testWidgets(
      'T1: preserves legacy Keys & renders 5-state liveRegion statusBadgeKey with validation fail-closed',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          // State 1: validation error (blank label triggers ArgumentError -> Fail-Closed)
          await tester.pumpWidget(
            wrapHost(
              CaptionExportReadinessGateStrip(
                label: '   ',
                styleAudit: buildStyleAudit(),
                fpsAudit: buildFpsAudit(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(CaptionExportReadinessGateStrip.statusBadgeKey),
            findsOneWidget,
          );
          expect(find.text('校验失败（Fail-Closed）'), findsOneWidget);
          expect(
            find.byKey(CaptionExportReadinessGateStrip.copySummaryKey),
            findsNothing,
          );
          expect(
            find.byKey(CaptionExportReadinessGateStrip.validationErrorKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionExportReadinessGateStrip.validationErrorKey,
                  ),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // State 2: blocked format
          await tester.pumpWidget(
            wrapHost(
              CaptionExportReadinessGateStrip(
                label: 'c28-blocked',
                styleAudit: buildStyleAudit(),
                fpsAudit: buildFpsAudit(),
                overlapAudit: buildOverlapConflictAudit(),
                initialBlockOnOverlapConflicts: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('存在阻塞格式'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // State 3: all exportable with warnings (keeps exact '全格式可导出' text for legacy tests)
          await tester.pumpWidget(
            wrapHost(
              CaptionExportReadinessGateStrip(
                label: 'c28-warn',
                styleAudit: buildStyleAudit(hasOutlineOrShadow: true),
                fpsAudit: buildFpsAudit(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('全格式可导出'), findsOneWidget);
          expect(find.text(' · 含警告'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // State 4: clean all exportable (ASS with available font has zero warnings)
          await tester.pumpWidget(
            wrapHost(
              CaptionExportReadinessGateStrip(
                label: 'c28-clean',
                styleAudit: buildStyleAudit(
                  hasOutlineOrShadow: false,
                  formats: const [CaptionFormat.ass],
                ),
                fpsAudit: buildFpsAudit(formats: const [CaptionFormat.ass]),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('全格式可导出'), findsOneWidget);
          expect(find.text(' · 含警告'), findsNothing);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected/enabled) on all controls & liveRegion banners',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            wrapHost(
              CaptionExportReadinessGateStrip(
                label: 'c28-a11y',
                styleAudit: buildStyleAudit(hasOutlineOrShadow: false),
                fpsAudit: buildFpsAudit(),
                overlapAudit: buildOverlapConflictAudit(),
                initialBlockOnOverlapConflicts: true,
                onExportFormat: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Toggle starts selected=true
          final toggleSemBefore = tester
              .getSemantics(
                find.byKey(
                  CaptionExportReadinessGateStrip.blockOverlapToggleKey,
                ),
              )
              .flagsCollection;
          expect(toggleSemBefore.isButton, isTrue);
          expect(toggleSemBefore.isSelected, ui.Tristate.isTrue);

          // Blocked export buttons are disabled
          final srtBlockedSem = tester
              .getSemantics(
                find.byKey(const Key('caption_readiness_export_srt')),
              )
              .flagsCollection;
          expect(srtBlockedSem.isButton, isTrue);
          expect(srtBlockedSem.isEnabled, ui.Tristate.isFalse);

          // Filter chips: all selected=true, ready selected=false
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.filterAllKey),
                )
                .flagsCollection
                .isSelected,
            ui.Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.filterReadyKey),
                )
                .flagsCollection
                .isSelected,
            ui.Tristate.isFalse,
          );

          // Tap filterReady when all blocked -> empty filter banner has liveRegion
          await tester.tap(
            find.byKey(CaptionExportReadinessGateStrip.filterReadyKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.filterReadyKey),
                )
                .flagsCollection
                .isSelected,
            ui.Tristate.isTrue,
          );
          expect(
            find.byKey(CaptionExportReadinessGateStrip.filterEmptyKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionExportReadinessGateStrip.filterEmptyKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // Toggle overlap blocking off -> toggle selected=false, export enabled
          await tester.tap(
            find.byKey(CaptionExportReadinessGateStrip.filterAllKey),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CaptionExportReadinessGateStrip.blockOverlapToggleKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionExportReadinessGateStrip.blockOverlapToggleKey,
                  ),
                )
                .flagsCollection
                .isSelected,
            ui.Tristate.isFalse,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(const Key('caption_readiness_export_srt')),
                )
                .flagsCollection
                .isEnabled,
            ui.Tristate.isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary with 6 permanentHonestyLocks, onSummaryCopied & 4-route timer-free reset',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        String? clipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardText = args['text'] as String?;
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

        final copiedHistory = <String>[];
        final exportedFormats = <CaptionFormat>[];
        final styleAudit = buildStyleAudit(hasOutlineOrShadow: false);
        final fpsAudit = buildFpsAudit();

        await tester.pumpWidget(
          wrapHost(
            CaptionExportReadinessGateStrip(
              label: 'c28-summary-v1',
              styleAudit: styleAudit,
              fpsAudit: fpsAudit,
              onSummaryCopied: copiedHistory.add,
              onExportFormat: exportedFormats.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final copyFinder = find.byKey(
          CaptionExportReadinessGateStrip.copySummaryKey,
        );
        final copiedBadgeFinder = find.byKey(
          CaptionExportReadinessGateStrip.copiedBadgeKey,
        );

        // Copy #1 -> check deterministic summary, 6 locks, callback & liveRegion
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedBadgeFinder, findsOneWidget);
        expect(
          tester.getSemantics(copiedBadgeFinder).flagsCollection.isLiveRegion,
          isTrue,
        );
        expect(
          tester.getSemantics(copyFinder).flagsCollection.isSelected,
          ui.Tristate.isTrue,
        );
        expect(copiedHistory, hasLength(1));
        expect(clipboardText, equals(copiedHistory.single));
        for (final lock in CaptionExportReadinessGateStrip.permanentHonestyLocks) {
          expect(clipboardText, contains(lock));
        }

        // Route 1: filter chip change resets _copiedSummary
        await tester.tap(
          find.byKey(CaptionExportReadinessGateStrip.filterReadyKey),
        );
        await tester.pumpAndSettle();
        expect(copiedBadgeFinder, findsNothing);

        // Copy #2 -> Route 2: clicking export button resets _copiedSummary
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedBadgeFinder, findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('caption_readiness_export_ass')),
        );
        await tester.tap(find.byKey(const Key('caption_readiness_export_ass')));
        await tester.pumpAndSettle();
        expect(exportedFormats, [CaptionFormat.ass]);
        expect(copiedBadgeFinder, findsNothing);

        // Copy #3 -> Route 3: overlap toggle resets _copiedSummary
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedBadgeFinder, findsOneWidget);
        await tester.tap(
          find.byKey(CaptionExportReadinessGateStrip.blockOverlapToggleKey),
        );
        await tester.pumpAndSettle();
        expect(copiedBadgeFinder, findsNothing);

        // Copy #4 -> Route 4: didUpdateWidget resets _copiedSummary
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedBadgeFinder, findsOneWidget);
        await tester.pumpWidget(
          wrapHost(
            CaptionExportReadinessGateStrip(
              label: 'c28-summary-v2',
              styleAudit: styleAudit,
              fpsAudit: fpsAudit,
              onSummaryCopied: copiedHistory.add,
              onExportFormat: exportedFormats.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(copiedBadgeFinder, findsNothing);

        // Byte-identical determinism check
        final report = evaluateCaptionExportReadinessGate(
          label: 'c28-det',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
        );
        final s1 =
            CaptionExportReadinessGateStrip.buildDeterministicReadinessSummaryText(
              report,
              blockOnOverlapConflicts: true,
            );
        final s2 =
            CaptionExportReadinessGateStrip.buildDeterministicReadinessSummaryText(
              report,
              blockOnOverlapConflicts: true,
            );
        expect(s1, equals(s2));
        handle.dispose();
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero dialogs & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final styleAudit = buildStyleAudit(hasOutlineOrShadow: true);
        final fpsAudit = buildFpsAudit();
        for (final size in const [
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
            wrapHost(
              CaptionExportReadinessGateStrip(
                label: 'c28-vp-${size.width.toInt()}x${size.height.toInt()}',
                styleAudit: styleAudit,
                fpsAudit: fpsAudit,
                onExportFormat: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);

          for (final key in const [
            CaptionExportReadinessGateStrip.blockOverlapToggleKey,
            CaptionExportReadinessGateStrip.copySummaryKey,
            CaptionExportReadinessGateStrip.filterAllKey,
            CaptionExportReadinessGateStrip.filterReadyKey,
            CaptionExportReadinessGateStrip.filterWarningKey,
            CaptionExportReadinessGateStrip.filterBlockedKey,
            Key('caption_readiness_export_srt'),
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe, redline & 6 permanentHonestyLocks guard',
      () {
        expect(
          CaptionExportReadinessGateStrip.permanentHonestyLocks,
          equals(const <String>[
            'asrNeverOverwritesManual=true',
            'burnInToMp4OrPreview=false',
            'arbitraryAssLosslessClaimed=false',
            'verifiedOnCloudLinuxOnly=true',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
          ]),
        );

        final source = File(
          'lib/caption_export_readiness_gate_strip.dart',
        ).readAsStringSync();
        final codeOnly = source
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'Dialog(',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'CaptionStore',
        ]) {
          expect(
            codeOnly,
            isNot(contains(forbidden)),
            reason: 'Forbidden token found: $forbidden',
          );
        }
      },
    );
  });
}
