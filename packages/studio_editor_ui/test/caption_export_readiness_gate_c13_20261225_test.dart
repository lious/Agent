import 'dart:io';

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
  CaptionStyleSubsetAuditReport buildStyleAudit() {
    return auditCaptionStyleSubsetCompatibility(
      profile: const CaptionStyleProfileInput(
        fontFamily: 'DejaVu Sans',
        fontSize: 42,
        hasOutlineOrShadow: true,
        sampleText: '你好，剪映字幕测试 🎬',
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

  group('Slice C13: CaptionExportReadinessGateStrip polish (TDD)', () {
    testWidgets(
      'T1: per-format onExportFormat is strictly fail-closed when blocked and fires cleanly once unblocked',
      (WidgetTester tester) async {
        final exported = <CaptionFormat>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionExportReadinessGateStrip(
                  label: 'c13-export-gate',
                  styleAudit: buildStyleAudit(),
                  fpsAudit: buildFpsAudit(),
                  overlapAudit: buildOverlapConflictAudit(),
                  initialBlockOnOverlapConflicts: true,
                  onExportFormat: exported.add,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption_readiness_status_badge')),
          findsOneWidget,
        );
        expect(find.text('存在阻塞格式'), findsOneWidget);

        for (final format in const [
          CaptionFormat.srt,
          CaptionFormat.vtt,
          CaptionFormat.ass,
        ]) {
          final buttonFinder = find.byKey(
            Key('caption_readiness_export_${format.name}'),
          );
          expect(buttonFinder, findsOneWidget);
          final button = tester.widget<ButtonStyleButton>(buttonFinder);
          expect(button.onPressed, isNull, reason: '${format.name} blocked');
          await tester.ensureVisible(buttonFinder);
          await tester.tap(buttonFinder, warnIfMissed: false);
          await tester.pump();
        }
        expect(exported, isEmpty);

        final toggleFinder = find.byKey(
          const Key('caption_readiness_block_overlap_toggle'),
        );
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(find.text('全格式可导出'), findsOneWidget);

        for (final format in const [
          CaptionFormat.srt,
          CaptionFormat.vtt,
          CaptionFormat.ass,
        ]) {
          final buttonFinder = find.byKey(
            Key('caption_readiness_export_${format.name}'),
          );
          await tester.ensureVisible(buttonFinder);
          final size = tester.getSize(buttonFinder);
          expect(size.width, greaterThanOrEqualTo(48.0), reason: format.name);
          expect(size.height, greaterThanOrEqualTo(48.0), reason: format.name);
          await tester.tap(buttonFinder);
          await tester.pump();
        }

        expect(exported, const [
          CaptionFormat.srt,
          CaptionFormat.vtt,
          CaptionFormat.ass,
        ]);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T2: filter chips use Material+InkWell with accent/onAccent highlight and >=48x48dp touch targets',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionExportReadinessGateStrip(
                  label: 'c13-filter-chips',
                  styleAudit: buildStyleAudit(),
                  fpsAudit: buildFpsAudit(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final keyName in const [
          'caption_readiness_block_overlap_toggle',
          'caption_readiness_copy_summary',
          'caption_readiness_filter_all',
          'caption_readiness_filter_ready',
          'caption_readiness_filter_warning',
          'caption_readiness_filter_blocked',
        ]) {
          final finder = find.byKey(Key(keyName));
          expect(finder, findsOneWidget, reason: keyName);
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(48.0), reason: keyName);
          expect(size.height, greaterThanOrEqualTo(48.0), reason: keyName);
        }

        Material chipMaterial(String keyName) {
          final ancestor = find.ancestor(
            of: find.byKey(Key(keyName)),
            matching: find.byType(Material),
          );
          return tester.widget<Material>(ancestor.first);
        }

        expect(
          chipMaterial('caption_readiness_filter_all').color,
          const Color(EditingBayTokens.accent),
        );
        expect(
          chipMaterial('caption_readiness_filter_all').clipBehavior,
          Clip.antiAlias,
        );
        expect(
          chipMaterial('caption_readiness_filter_warning').color,
          const Color(EditingBayTokens.surface),
        );

        await tester.tap(
          find.byKey(const Key('caption_readiness_filter_warning')),
        );
        await tester.pumpAndSettle();

        expect(
          chipMaterial('caption_readiness_filter_warning').color,
          const Color(EditingBayTokens.accent),
        );
        expect(
          chipMaterial('caption_readiness_filter_all').color,
          const Color(EditingBayTokens.surface),
        );
        expect(find.text('SRT'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: buildDeterministicReadinessSummaryText is deterministic with 6 honesty locks and clipboard badge auto-resets',
      (WidgetTester tester) async {
        final styleAudit = buildStyleAudit();
        final fpsAudit = buildFpsAudit();
        final overlapAudit = buildOverlapConflictAudit();
        final report = evaluateCaptionExportReadinessGate(
          label: 'c13-summary',
          styleAudit: styleAudit,
          fpsAudit: fpsAudit,
          overlapAudit: overlapAudit,
          blockOnOverlapConflicts: true,
        );

        final first =
            CaptionExportReadinessGateStrip.buildDeterministicReadinessSummaryText(
              report,
              blockOnOverlapConflicts: true,
            );
        final second =
            CaptionExportReadinessGateStrip.buildDeterministicReadinessSummaryText(
              report,
              blockOnOverlapConflicts: true,
            );

        expect(first, equals(second));
        expect(first, contains('label=c13-summary'));
        expect(first, contains('readinessSha256=${report.readinessSha256}'));
        expect(first, contains('blockOnOverlapConflicts=true'));
        expect(first, contains('allRequestedFormatsExportable=false'));
        expect(first, contains('srt:'));
        expect(first, contains('vtt:'));
        expect(first, contains('ass:'));
        expect(first, contains('sidecarOnly=true'));
        expect(first, contains('burnedIntoMp4=false'));
        expect(first, contains('burnedIntoPreview=false'));
        expect(first, contains('arbitraryAssLosslessClaimed=false'));
        expect(first, contains('previewExportConsistent=false'));
        expect(first, contains('silentOverwriteManualEdits=false'));

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<Object?, Object?>;
                copiedText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionExportReadinessGateStrip(
                  label: 'c13-summary',
                  styleAudit: styleAudit,
                  fpsAudit: fpsAudit,
                  overlapAudit: overlapAudit,
                  initialBlockOnOverlapConflicts: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption_readiness_copied_badge')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const Key('caption_readiness_copy_summary')),
        );
        await tester.pumpAndSettle();

        expect(copiedText, equals(first));
        expect(
          find.byKey(const Key('caption_readiness_copied_badge')),
          findsOneWidget,
        );
        expect(find.text('已复制门禁摘要'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('caption_readiness_filter_blocked')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_readiness_copied_badge')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const Key('caption_readiness_copy_summary')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_readiness_copied_badge')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('caption_readiness_block_overlap_toggle')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_readiness_copied_badge')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: renders cleanly with zero RenderFlex overflow at 1280x800, 390x844, and 844x390',
      (WidgetTester tester) async {
        final styleAudit = buildStyleAudit();
        final fpsAudit = buildFpsAudit();
        final overlapAudit = buildOverlapConflictAudit();

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionExportReadinessGateStrip(
                    key: ValueKey<Size>(size),
                    label: 'ep01-long-project-title-readiness-gate-20261225',
                    styleAudit: styleAudit,
                    fpsAudit: fpsAudit,
                    overlapAudit: overlapAudit,
                    onExportFormat: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'viewport $size');
          expect(
            find.byKey(const Key('caption_readiness_status_badge')),
            findsOneWidget,
          );
          expect(find.text('绝不烧录字幕'), findsOneWidget);
          expect(find.text('不宣称任意 ASS 无损'), findsOneWidget);
          expect(find.text('ASR 绝不覆盖手改'), findsOneWidget);
          expect(find.text('仅云端 Linux 验证'), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );

    test(
      'T5: static Web-safe and caption redline guard on caption_export_readiness_gate_strip.dart',
      () {
        final sourceFile = File('lib/caption_export_readiness_gate_strip.dart');
        expect(sourceFile.existsSync(), isTrue);

        final codeOnly = sourceFile
            .readAsLinesSync()
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'Timer.',
          'DateTime.now',
          'CaptionStore',
        ]) {
          expect(
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'forbidden token found: $forbidden',
          );
        }
      },
    );
  });
}
