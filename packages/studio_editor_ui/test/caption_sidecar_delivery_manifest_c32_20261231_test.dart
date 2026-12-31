import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/bilingual_subtitles.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_document/caption_bilingual_sidecar_audit.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_fps_quantization_audit.dart';
import 'package:studio_document/caption_sidecar_preflight.dart';
import 'package:studio_document/caption_style_subset_audit.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_manifest_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

bool _hasLiveRegionAncestor(WidgetTester tester, Finder finder) {
  final semanticsWidgets = tester.widgetList<Semantics>(
    find.ancestor(of: finder, matching: find.byType(Semantics)),
  );
  return semanticsWidgets.any((s) => s.properties.liveRegion == true);
}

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
      label: 'c32-gate',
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

  Widget wrapViewport(Widget child, Size size) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(width: size.width, child: child),
        ),
      ),
    );
  }

  group('Slice C32: CaptionSidecarDeliveryManifestStrip CapCut dark a11y & 7 honesty locks', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material shell & Semantics(liveRegion: true)',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final gate = buildReadyGate();
          await tester.pumpWidget(
            wrapViewport(
              CaptionSidecarDeliveryManifestStrip(
                deliveryLabel: 'episode-01',
                readinessGate: gate,
                bilingualAudits: [buildBilingualAss(ready: true)],
                asrMergePlan: buildReadyAsrPlan(),
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            CaptionSidecarDeliveryManifestStrip.statusBadgeKey,
            const Key('caption_delivery_status_badge'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.copiedBadgeKey,
            const Key('caption_delivery_copied_badge'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.copySummaryButtonKey,
            const Key('caption_delivery_copy_summary_btn'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.filterAllKey,
            const Key('caption_delivery_filter_all'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.filterDeliverableKey,
            const Key('caption_delivery_filter_deliverable'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.filterWarningKey,
            const Key('caption_delivery_filter_warning'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.filterBlockedKey,
            const Key('caption_delivery_filter_blocked'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.filterEmptyKey,
            const Key('caption_delivery_filter_empty'),
          );
          expect(
            CaptionSidecarDeliveryManifestStrip.failClosedErrorKey,
            const Key('caption_delivery_fail_closed_error'),
          );

          expect(
            find.byKey(CaptionSidecarDeliveryManifestStrip.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarDeliveryManifestStrip.statusBadgeKey),
            ),
            isTrue,
          );
          expect(
            find.byKey(
              CaptionSidecarDeliveryManifestStrip.entryCardKey(CaptionFormat.ass),
            ),
            findsOneWidget,
          );

          final materials = tester.widgetList<Material>(
            find.descendant(
              of: find.byType(CaptionSidecarDeliveryManifestStrip),
              matching: find.byType(Material),
            ),
          );
          expect(
            materials.any((m) => m.clipBehavior == Clip.antiAlias),
            isTrue,
          );

          // Filter to blocked -> empty state liveRegion
          await tester.tap(
            find.byKey(CaptionSidecarDeliveryManifestStrip.filterBlockedKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarDeliveryManifestStrip.filterEmptyKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarDeliveryManifestStrip.filterEmptyKey),
            ),
            isTrue,
          );

          // Invalid empty deliveryLabel -> failClosedErrorKey liveRegion
          await tester.pumpWidget(
            wrapViewport(
              CaptionSidecarDeliveryManifestStrip(
                deliveryLabel: '   ',
                readinessGate: gate,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarDeliveryManifestStrip.failClosedErrorKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarDeliveryManifestStrip.failClosedErrorKey),
            ),
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: copy button & 4 filter chips expose MergeSemantics + button/enabled/selected & >=48x48dp',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            wrapViewport(
              CaptionSidecarDeliveryManifestStrip(
                deliveryLabel: 'episode-02',
                readinessGate: buildReadyGate(),
                bilingualAudits: [buildBilingualAss(ready: false)],
                asrMergePlan: buildReadyAsrPlan(),
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();

          final keys = <Key>[
            CaptionSidecarDeliveryManifestStrip.copySummaryButtonKey,
            CaptionSidecarDeliveryManifestStrip.filterAllKey,
            CaptionSidecarDeliveryManifestStrip.filterDeliverableKey,
            CaptionSidecarDeliveryManifestStrip.filterWarningKey,
            CaptionSidecarDeliveryManifestStrip.filterBlockedKey,
          ];

          for (final key in keys) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            final size = tester.getSize(finder);
            expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(
              find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
              findsAtLeastNWidgets(1),
            );
            final data = tester.getSemantics(finder).getSemanticsData();
            expect(data.flagsCollection.isButton, isTrue);
            expect(data.flagsCollection.isEnabled, isNot(Tristate.isFalse));
          }

          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionSidecarDeliveryManifestStrip.filterAllKey),
                )
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          await tester.tap(
            find.byKey(CaptionSidecarDeliveryManifestStrip.filterBlockedKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarDeliveryManifestStrip.filterBlockedKey,
                  ),
                )
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: 7 permanentHonestyLocks, onSummaryCopied & timer-free multi-route auto-reset',
      (tester) async {
        final handle = tester.ensureSemantics();
        String? clipboardText;
        String? callbackText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardText = args['text'] as String?;
            }
            return null;
          },
        );
        try {
          expect(
            CaptionSidecarDeliveryManifestStrip.permanentHonestyLocks.length,
            7,
          );
          final gate = buildReadyGate();
          await tester.pumpWidget(
            wrapViewport(
              CaptionSidecarDeliveryManifestStrip(
                deliveryLabel: 'episode-03',
                readinessGate: gate,
                bilingualAudits: [buildBilingualAss(ready: true)],
                asrMergePlan: buildReadyAsrPlan(),
                onSummaryCopied: (text) => callbackText = text,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(CaptionSidecarDeliveryManifestStrip.copySummaryButtonKey),
          );
          await tester.pumpAndSettle();

          expect(clipboardText, isNotNull);
          expect(callbackText, equals(clipboardText));
          for (final lock
              in CaptionSidecarDeliveryManifestStrip.permanentHonestyLocks) {
            expect(clipboardText, contains(lock));
          }
          expect(
            find.byKey(CaptionSidecarDeliveryManifestStrip.copiedBadgeKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarDeliveryManifestStrip.copiedBadgeKey),
            ),
            isTrue,
          );

          // Auto-reset on filter switch without Timer
          await tester.tap(
            find.byKey(CaptionSidecarDeliveryManifestStrip.filterDeliverableKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarDeliveryManifestStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again & auto-reset on didUpdateWidget
          await tester.tap(
            find.byKey(CaptionSidecarDeliveryManifestStrip.copySummaryButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarDeliveryManifestStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.pumpWidget(
            wrapViewport(
              CaptionSidecarDeliveryManifestStrip(
                deliveryLabel: 'episode-04',
                readinessGate: gate,
                bilingualAudits: [buildBilingualAss(ready: true)],
                asrMergePlan: buildReadyAsrPlan(),
                onSummaryCopied: (text) => callbackText = text,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarDeliveryManifestStrip.copiedBadgeKey),
            findsNothing,
          );
        } finally {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & zero modal dialogs across 390x844, 768x1024 and 1280x800',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        try {
          for (final size in const <Size>[
            Size(390, 844),
            Size(768, 1024),
            Size(1280, 800),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            await tester.pumpWidget(
              wrapViewport(
                CaptionSidecarDeliveryManifestStrip(
                  deliveryLabel: 'episode-viewport',
                  readinessGate: buildReadyGate(),
                  bilingualAudits: [buildBilingualAss(ready: false)],
                  asrMergePlan: buildReadyAsrPlan(),
                ),
                size,
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsNothing);
            expect(find.byType(SimpleDialog), findsNothing);
          }
          expect(errors, isEmpty);
        } finally {
          FlutterError.onError = prev;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    test(
      'T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics & 7 honesty locks guard',
      () {
        final source = File(
          'lib/caption_sidecar_delivery_manifest_strip.dart',
        ).readAsStringSync();
        expect(source, isNot(contains('dart:io')));
        expect(source, isNot(contains('dart:ffi')));
        expect(source, isNot(contains('dart:isolate')));
        expect(source, isNot(contains('dart:html')));
        expect(source, isNot(contains('package:flutter/material.dart')));
        expect(source, isNot(contains('package:studio_sdk/studio_sdk.dart')));
        expect(source, isNot(contains('Color(0x')));
        expect(source, isNot(contains('DateTime.now')));
        expect(source, isNot(contains('Timer.')));
        expect(source, isNot(contains('showDialog')));
        expect(source, isNot(contains('AlertDialog')));
        expect(source, isNot(contains('showModalBottomSheet')));
        expect(source, contains('Clip.antiAlias'));
        expect(source, contains('MergeSemantics'));
        expect(source, contains('liveRegion: true'));
        expect(source, contains('permanentHonestyLocks'));
      },
    );
  });
}
