import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

final class _ControllableRunner implements EditorAiActionRunner {
  _ControllableRunner({this.hold = false});

  bool hold;
  Completer<void>? gate;
  EditorAiActionOutcome? nextOutcome;

  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    if (hold) {
      gate = Completer<void>();
      var wasCanceled = false;
      cancelled.then((_) {
        wasCanceled = true;
        if (gate != null && !gate!.isCompleted) {
          gate!.complete();
        }
      });
      await gate!.future;
      if (wasCanceled) {
        return EditorAiActionOutcome(
          capabilityId: request.capabilityId,
          status: EditorAiActionStatus.canceled,
          summary: 'Canceled locally',
          runnerInvoked: true,
        );
      }
    }
    return nextOutcome ??
        EditorAiActionOutcome(
          capabilityId: request.capabilityId,
          status: EditorAiActionStatus.succeeded,
          summary: 'Local inference complete',
          artifactPath: '/tmp/m35-artifact.srt',
          elapsedMs: 120,
          networkRequestCount: 0,
          licenseStatus: 'unknown',
          licenseDisposition: 'allow_with_warning',
          runnerInvoked: true,
        );
  }
}

EditorAiActionController _makeReadyController(_ControllableRunner runner) {
  final catalog = EditorModelCatalogController(
    packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
  );
  return EditorAiActionController(catalog: catalog, runner: runner);
}

Widget _wrapPanel({
  required EditorAiActionController controller,
  EditorAiWritebackController? writeback,
  ValueChanged<String>? onSummaryCopied,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: AiWorkbenchActionPanel(
          controller: controller,
          writeback: writeback,
          onSummaryCopied: onSummaryCopied,
        ),
      ),
    ),
  );
}

Future<void> _expandPanel(WidgetTester tester) async {
  final finder = find.byKey(const Key('ai-workbench-action-panel'));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M35: AiWorkbenchActionPanel CapCut dark & a11y polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 5-state liveRegion statusBadgeKey & Fail-Closed hides copySummaryKey when outcome is null',
      (tester) async {
        final runner = _ControllableRunner(hold: true);
        final controller = _makeReadyController(runner);
        final semantics = tester.ensureSemantics();
        try {

        await tester.pumpWidget(_wrapPanel(controller: controller));
        await _expandPanel(tester);

        // Legacy keys present
        expect(find.byKey(const Key('ai-action-license-banner')), findsOneWidget);
        expect(find.byKey(const Key('ai-action-manual-edit')), findsOneWidget);
        expect(find.byKey(const Key('ai-action-status')), findsOneWidget);
        expect(find.byKey(const Key('ai-action-input')), findsOneWidget);
        expect(find.byKey(const Key('ai-action-cancel')), findsOneWidget);
        expect(find.byKey(const Key('ai-action-clear')), findsOneWidget);
        expect(find.byKey(const Key('ai-action-retry')), findsOneWidget);

        // Idle state: badge visible with liveRegion, copy button Fail-Closed hidden
        expect(find.byKey(AiWorkbenchActionPanel.statusBadgeKey), findsOneWidget);
        expect(find.textContaining('待命'), findsOneWidget);
        expect(
          tester.getSemantics(find.byKey(AiWorkbenchActionPanel.statusBadgeKey)).flagsCollection.isLiveRegion,
          isTrue,
        );
        expect(find.byKey(AiWorkbenchActionPanel.copySummaryKey), findsNothing);

        // Running state
        final runFuture = controller.run('asrSubtitles');
        await tester.pump();
        expect(find.textContaining('执行中'), findsOneWidget);

        // Canceled state
        controller.cancel();
        await runFuture;
        await tester.pumpAndSettle();
        expect(find.textContaining('已取消'), findsOneWidget);
        expect(find.byKey(AiWorkbenchActionPanel.copySummaryKey), findsOneWidget);

        // Succeeded state
        runner.hold = false;
        await controller.run('asrSubtitles');
        await tester.pumpAndSettle();
        expect(find.textContaining('已完成'), findsOneWidget);

        // Failed state (missing pack refusal)
        await controller.run('localSfxGated');
        await tester.pumpAndSettle();
        expect(find.textContaining('已拒绝'), findsOneWidget);
        expect(find.textContaining(gatedTokenRequired), findsWidgets);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, enabled) on action/writeback/run buttons & liveRegion on banners',
      (tester) async {
        final runner = _ControllableRunner();
        final controller = _makeReadyController(runner);
        final writeback = EditorAiWritebackController(
          port: MemoryProjectCommandPort(
            ProjectDocument.empty(
              namespace: Namespace('studio', 'local', 'test'),
              projectId: 'm35-demo',
              title: 'M35',
            ),
          ),
        );
        final semantics = tester.ensureSemantics();
        try {

        await tester.pumpWidget(
          _wrapPanel(controller: controller, writeback: writeback),
        );
        await _expandPanel(tester);

        // License & writeback status liveRegion
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-license-banner'))).flagsCollection.isLiveRegion,
          isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-writeback-status'))).flagsCollection.isLiveRegion,
          isTrue,
        );

        // Initially: cancel/retry/apply/undo/redo disabled, clear/run enabled
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-cancel'))).flagsCollection.isButton,
          isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-cancel'))).flagsCollection.isEnabled,
          Tristate.isFalse,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-clear'))).flagsCollection.isEnabled,
          Tristate.isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-writeback-apply'))).flagsCollection.isEnabled,
          Tristate.isFalse,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-run-asrSubtitles'))).flagsCollection.isButton,
          isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-run-asrSubtitles'))).flagsCollection.isEnabled,
          Tristate.isTrue,
        );

        // After success: banner liveRegion & apply/retry enabled
        await controller.run('asrSubtitles');
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-banner'))).flagsCollection.isLiveRegion,
          isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-action-retry'))).flagsCollection.isEnabled,
          Tristate.isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(const Key('ai-writeback-apply'))).flagsCollection.isEnabled,
          Tristate.isTrue,
        );
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, one-tap clipboard copy & timer-free auto-reset on state change and controller switch',
      (tester) async {
        String? clipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText = (call.arguments as Map)['text'] as String?;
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

        final runner = _ControllableRunner();
        final controller1 = _makeReadyController(runner);
        final controller2 = _makeReadyController(runner);
        await controller1.run('asrSubtitles');
        await controller2.run('asrSubtitles');

        String? callbackSummary;
        final semantics = tester.ensureSemantics();
        try {

        await tester.pumpWidget(
          _wrapPanel(
            controller: controller1,
            onSummaryCopied: (s) => callbackSummary = s,
          ),
        );
        await _expandPanel(tester);

        // Pure deterministic output
        final summary1 = AiWorkbenchActionPanel.buildDeterministicActionSummary(controller1);
        final summary2 = AiWorkbenchActionPanel.buildDeterministicActionSummary(controller1);
        expect(summary1, equals(summary2));
        for (final lock in AiWorkbenchActionPanel.permanentHonestyLocks) {
          expect(summary1, contains(lock));
        }

        // Tap copy -> clipboard + callback + copiedNoticeKey(liveRegion)
        final copyFinder = find.byKey(AiWorkbenchActionPanel.copySummaryKey);
        await tester.ensureVisible(copyFinder);
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();

        expect(clipboardText, equals(summary1));
        expect(callbackSummary, equals(summary1));
        expect(find.byKey(AiWorkbenchActionPanel.copiedNoticeKey), findsOneWidget);
        expect(
          tester.getSemantics(find.byKey(AiWorkbenchActionPanel.copiedNoticeKey)).flagsCollection.isLiveRegion,
          isTrue,
        );

        // Auto-reset on controller switch (didUpdateWidget, timer-free)
        await tester.pumpWidget(
          _wrapPanel(
            controller: controller2,
            onSummaryCopied: (s) => callbackSummary = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(AiWorkbenchActionPanel.copiedNoticeKey), findsNothing);

        // Tap copy again, then Clear -> timer-free auto-reset & Fail-Closed hide
        await tester.ensureVisible(copyFinder);
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(AiWorkbenchActionPanel.copiedNoticeKey), findsOneWidget);

        final clearFinder = find.byKey(const Key('ai-action-clear'));
        await tester.ensureVisible(clearFinder);
        await tester.tap(clearFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(AiWorkbenchActionPanel.copiedNoticeKey), findsNothing);
        expect(find.byKey(AiWorkbenchActionPanel.copySummaryKey), findsNothing);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, EditingBayTokens dark cards & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final runner = _ControllableRunner();
        final controller = _makeReadyController(runner);
        final writeback = EditorAiWritebackController(
          port: MemoryProjectCommandPort(
            ProjectDocument.empty(
              namespace: Namespace('studio', 'local', 'test'),
              projectId: 'm35-demo',
              title: 'M35',
            ),
          ),
        );
        await controller.run('asrSubtitles');

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapPanel(controller: controller, writeback: writeback),
          );
          await tester.pumpAndSettle();
          if (find.byKey(const Key('ai-action-cancel')).evaluate().isEmpty) {
            await _expandPanel(tester);
          }

          expect(tester.takeException(), isNull);
          for (final key in <Key>[
            AiWorkbenchActionPanel.copySummaryKey,
            const Key('ai-action-cancel'),
            const Key('ai-action-clear'),
            const Key('ai-action-retry'),
            const Key('ai-writeback-apply'),
            const Key('ai-writeback-undo'),
            const Key('ai-writeback-redo'),
            const Key('ai-action-run-asrSubtitles'),
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(rect.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
      },
    );

    test('T5: static Web-safe, redline & 5 permanentHonestyLocks guard', () {
      expect(AiWorkbenchActionPanel.permanentHonestyLocks.length, 5);
      expect(
        AiWorkbenchActionPanel.permanentHonestyLocks,
        containsAll(<String>[
          'noPaidCloudAutoUpload=true',
          'commercialLicenseGranted=false',
          'manualEditingAlwaysAvailable=true',
          'burnInToMp4OrPreview=false',
          'verifiedOnCloudLinuxOnly=true',
        ]),
      );

      final src = File('lib/ai_workbench_actions.dart').readAsStringSync();
      final codeOnly = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const <String>[
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'Timer.',
      ]) {
        expect(codeOnly.contains(forbidden), isFalse, reason: 'Found forbidden: $forbidden');
      }
      final panelIdx = codeOnly.indexOf('class AiWorkbenchActionPanel');
      expect(panelIdx, greaterThan(0));
      final panelOnly = codeOnly.substring(panelIdx);
      expect(panelOnly.contains('DateTime.now'), isFalse);
      expect(codeOnly.contains('EditingBayTokens'), isTrue);
    });
  });
}
