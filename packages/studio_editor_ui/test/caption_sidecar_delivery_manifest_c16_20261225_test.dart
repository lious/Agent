import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/bilingual_subtitles.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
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
      label: 'c16-gate',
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

  Widget wrapHost(Widget child) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  group('Slice C16: CaptionSidecarDeliveryManifestStrip polish TDD', () {
    testWidgets(
      'T1: responsive status badge, 4 honesty badges, and read-only guard across ready-with-warnings, partial-blocked, and all-blocked states',
      (tester) async {
        final gate = buildReadyGate();
        final readyAss = buildBilingualAss(ready: true);
        final blockedAss = buildBilingualAss(ready: false);
        final readyAsr = buildReadyAsrPlan();
        final blockedAsr = buildBlockedAsrPlan();

        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: 'ep16-warn',
              readinessGate: gate,
              bilingualAudits: [readyAss],
              asrMergePlan: readyAsr,
            ),
          ),
        );

        expect(
          find.byKey(const Key('caption_delivery_status_badge')),
          findsOneWidget,
        );
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);
        expect(find.text('绝不烧录字幕'), findsOneWidget);
        expect(find.text('不宣称任意 ASS 无损'), findsOneWidget);
        expect(find.text('ASR 绝不覆盖手改'), findsOneWidget);
        expect(find.text('仅云端 Linux 验证'), findsOneWidget);

        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: 'ep16-partial',
              readinessGate: gate,
              bilingualAudits: [blockedAss],
            ),
          ),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('caption_delivery_status_badge')),
            matching: find.text('部分/全部阻塞'),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: 'ep16-blocked',
              readinessGate: gate,
              asrMergePlan: blockedAsr,
            ),
          ),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('caption_delivery_status_badge')),
            matching: find.text('部分/全部阻塞'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('未签发 (null)'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: filter chips show live counts, update Semantics(selected), and render inline empty state Key',
      (tester) async {
        final gate = buildReadyGate();
        final blockedAss = buildBilingualAss(ready: false);

        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: 'ep16-filter-partial',
              readinessGate: gate,
              bilingualAudits: [blockedAss],
            ),
          ),
        );

        expect(find.text('全部 (3)'), findsOneWidget);
        expect(find.text('可交付 (2)'), findsOneWidget);
        expect(find.text('已阻塞 (1)'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('caption_delivery_filter_blocked')),
        );
        await tester.pumpAndSettle();
        expect(find.text('ASS'), findsOneWidget);
        expect(find.text('SRT'), findsNothing);
        expect(
          find.byKey(const Key('caption_delivery_filter_empty')),
          findsNothing,
        );

        // Switch to all-deliverable manifest where blocked filter yields empty state.
        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: 'ep16-filter-ready',
              readinessGate: gate,
              bilingualAudits: [buildBilingualAss(ready: true)],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('已阻塞 (0)'), findsOneWidget);
        expect(
          find.byKey(const Key('caption_delivery_filter_empty')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic manifest summary, clipboard copy, 2-way auto-reset receipt, and Fail-Closed hiding',
      (tester) async {
        final gate = buildReadyGate();
        final readyAss = buildBilingualAss(ready: true);
        final readyAsr = buildReadyAsrPlan();
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'ep16-copy',
          readinessGate: gate,
          bilingualAudits: [readyAss],
          asrMergePlan: readyAsr,
        );

        expect(
          CaptionSidecarDeliveryManifestStrip.permanentHonestyLocks,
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

        final summary1 = CaptionSidecarDeliveryManifestStrip
            .buildDeterministicManifestSummaryText(manifest);
        final summary2 = CaptionSidecarDeliveryManifestStrip
            .buildDeterministicManifestSummaryText(manifest);
        expect(summary1, equals(summary2));
        expect(summary1, contains(manifest.sourceReadinessSha256));
        expect(summary1, contains(manifest.manifestSha256!));
        for (final lock
            in CaptionSidecarDeliveryManifestStrip.permanentHonestyLocks) {
          expect(summary1, contains(lock));
        }

        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map<dynamic, dynamic>)['text']
                  as String?;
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

        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: 'ep16-copy',
              readinessGate: gate,
              bilingualAudits: [readyAss],
              asrMergePlan: readyAsr,
            ),
          ),
        );

        expect(
          find.byKey(const Key('caption_delivery_copied_badge')),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const Key('caption_delivery_copy_summary_btn')),
        );
        await tester.pumpAndSettle();

        expect(copiedText, equals(summary1));
        expect(
          find.byKey(const Key('caption_delivery_copied_badge')),
          findsOneWidget,
        );

        // Auto-reset 1: switching filter chip hides copied badge.
        await tester.tap(
          find.byKey(const Key('caption_delivery_filter_deliverable')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_delivery_copied_badge')),
          findsNothing,
        );

        // Copy again, then auto-reset 2: didUpdateWidget with new deliveryLabel.
        await tester.tap(
          find.byKey(const Key('caption_delivery_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_delivery_copied_badge')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: 'ep16-copy-v2',
              readinessGate: gate,
              bilingualAudits: [readyAss],
              asrMergePlan: readyAsr,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_delivery_copied_badge')),
          findsNothing,
        );

        // Fail-Closed empty deliveryLabel hides copy button and filter chips.
        await tester.pumpWidget(
          wrapHost(
            CaptionSidecarDeliveryManifestStrip(
              deliveryLabel: '   ',
              readinessGate: gate,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_delivery_copy_summary_btn')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('caption_delivery_filter_all')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('caption_delivery_status_badge')),
            matching: find.text('校验阻断'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
      (tester) async {
        final gate = buildReadyGate();
        final blockedAss = buildBilingualAss(ready: false);

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            wrapHost(
              CaptionSidecarDeliveryManifestStrip(
                deliveryLabel:
                    'ep16-very-long-delivery-label-for-narrow-viewport-check',
                readinessGate: gate,
                bilingualAudits: [blockedAss],
                asrMergePlan: buildReadyAsrPlan(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'overflow at $size');

          for (final keyName in const [
            'caption_delivery_copy_summary_btn',
            'caption_delivery_filter_all',
            'caption_delivery_filter_deliverable',
            'caption_delivery_filter_warning',
            'caption_delivery_filter_blocked',
          ]) {
            final rect = tester.getSize(find.byKey(Key(keyName)));
            expect(
              rect.width,
              greaterThanOrEqualTo(48.0),
              reason: '$keyName width at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(48.0),
              reason: '$keyName height at $size',
            );
          }
        }
      },
    );

    test('T5: static Web-safe & redline guard on lib file', () {
      final source = File(
        'lib/caption_sidecar_delivery_manifest_strip.dart',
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
        'package:studio_editor_ui/studio_editor_ui.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'CaptionStore',
        'ExplicitSourceCaptionCrop',
        'syncLock',
      ]) {
        expect(codeOnly.contains(forbidden), isFalse, reason: forbidden);
      }

      for (final lock
          in CaptionSidecarDeliveryManifestStrip.permanentHonestyLocks) {
        expect(source.contains(lock), isTrue, reason: lock);
      }
    });
  });
}
