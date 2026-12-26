import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _host(
  EditorLoudnessMeterController controller, {
  ValueChanged<String>? onSummaryCopied,
}) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: AudioLoudnessLimiterPanel(
        controller: controller,
        onSummaryCopied: onSummaryCopied,
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'T1: preserves legacy Keys, renders 4-state liveRegion statusBadgeKey, and hides copySummaryKey fail-closed when unmeasured or errored',
    (tester) async {
      final controller = EditorLoudnessMeterController();
      addTearDown(controller.dispose);

      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_host(controller));
        await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.pumpAndSettle();

        // State 1: unmeasured -> fail-closed hide copySummaryKey
        expect(find.byKey(AudioLoudnessLimiterPanel.statusBadgeKey), findsOneWidget);
        expect(find.text('状态：未测量'), findsOneWidget);
        expect(
          tester
              .getSemantics(find.byKey(AudioLoudnessLimiterPanel.statusBadgeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );
        expect(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey), findsNothing);
        expect(find.byKey(const Key('loudness-dsp-badge')), findsOneWidget);
        expect(find.byKey(const Key('loudness-meter-readout')), findsOneWidget);

        // State 2: measured only
        await tester.ensureVisible(find.byKey(const Key('loudness-measure')));
        await tester.tap(find.byKey(const Key('loudness-measure')));
        await tester.pump();
        expect(find.text('状态：已测量（未归一化）'), findsOneWidget);
        expect(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey), findsOneWidget);

        // State 3: two-pass normalized
        await tester.ensureVisible(find.byKey(const Key('loudness-normalize')));
        await tester.tap(find.byKey(const Key('loudness-normalize')));
        await tester.pump();
        expect(find.text('状态：双遍归一化预览（未接默认导出）'), findsOneWidget);
        expect(find.byKey(const Key('loudness-normalize-report')), findsOneWidget);
        expect(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey), findsOneWidget);

        // State 4: single-pass preview
        await tester.ensureVisible(find.byKey(const Key('loudness-preview-single')));
        await tester.tap(find.byKey(const Key('loudness-preview-single')));
        await tester.pump();
        expect(find.text('状态：单遍预览（未接默认导出）'), findsOneWidget);
        expect(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey), findsOneWidget);

        // State 5: error state -> fail-closed hide copySummaryKey
        controller.lastError = StateError('simulated normalize failure');
        controller.selectFixture(controller.fixtureId);
        await tester.pump();
        expect(controller.lastError, isNotNull);
        expect(find.byKey(const Key('loudness-last-error')), findsOneWidget);
        expect(find.text('状态：测量/归一化报错'), findsOneWidget);
        expect(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey), findsNothing);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'T2: preset, ceiling, and undo/redo buttons expose MergeSemantics + Semantics(button, selected, enabled)',
    (tester) async {
      final controller = EditorLoudnessMeterController();
      addTearDown(controller.dispose);

      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_host(controller));
        await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.pumpAndSettle();

        final initialPresetKey = Key('loudness-preset-${controller.preset.id}');
        const ebuKey = Key('loudness-preset-ebu-r128');
        const ceilingNeg1Key = Key('loudness-ceiling--1.0');
        const ceilingNeg2Key = Key('loudness-ceiling--2.0');
        const undoKey = Key('loudness-preset-undo');
        const redoKey = Key('loudness-preset-redo');

        expect(
          tester.getSemantics(find.byKey(initialPresetKey)).flagsCollection.isButton,
          isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(initialPresetKey)).flagsCollection.isSelected,
          equals(Tristate.isTrue),
        );
        expect(
          tester.getSemantics(find.byKey(ebuKey)).flagsCollection.isSelected,
          isNot(equals(Tristate.isTrue)),
        );
        expect(
          tester.getSemantics(find.byKey(ceilingNeg1Key)).flagsCollection.isSelected,
          equals(Tristate.isTrue),
        );
        expect(
          tester.getSemantics(find.byKey(undoKey)).flagsCollection.isEnabled,
          equals(Tristate.isFalse),
        );
        expect(
          tester.getSemantics(find.byKey(redoKey)).flagsCollection.isEnabled,
          equals(Tristate.isFalse),
        );

        await tester.ensureVisible(find.byKey(ebuKey));
        await tester.tap(find.byKey(ebuKey));
        await tester.pump();

        expect(
          tester.getSemantics(find.byKey(ebuKey)).flagsCollection.isSelected,
          equals(Tristate.isTrue),
        );
        expect(
          tester.getSemantics(find.byKey(initialPresetKey)).flagsCollection.isSelected,
          isNot(equals(Tristate.isTrue)),
        );
        expect(
          tester.getSemantics(find.byKey(undoKey)).flagsCollection.isEnabled,
          equals(Tristate.isTrue),
        );

        await tester.ensureVisible(find.byKey(ceilingNeg2Key));
        await tester.tap(find.byKey(ceilingNeg2Key));
        await tester.pump();
        expect(
          tester.getSemantics(find.byKey(ceilingNeg2Key)).flagsCollection.isSelected,
          equals(Tristate.isTrue),
        );
        expect(
          tester.getSemantics(find.byKey(ceilingNeg1Key)).flagsCollection.isSelected,
          isNot(equals(Tristate.isTrue)),
        );
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'T3: deterministic zero-clock summary, one-click clipboard copy, and timer-free multi-route auto-reset',
    (tester) async {
      final controller = EditorLoudnessMeterController();
      addTearDown(controller.dispose);

      String? clipboardText;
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
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final copiedPayloads = <String>[];
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _host(controller, onSummaryCopied: copiedPayloads.add),
        );
        await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('loudness-normalize')));
        await tester.tap(find.byKey(const Key('loudness-normalize')));
        await tester.pump();

        final summaryA = AudioLoudnessLimiterPanel.buildDeterministicLoudnessSummary(
          controller,
        );
        final summaryB = AudioLoudnessLimiterPanel.buildDeterministicLoudnessSummary(
          controller,
        );
        expect(summaryA, equals(summaryB));
        for (final lock in AudioLoudnessLimiterPanel.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }
        expect(summaryA, contains('fixtureId=calibration-20'));
        expect(summaryA, contains('ceilingDbTp=-1.0'));
        expect(summaryA, contains('mode=two-pass'));

        await tester.ensureVisible(
          find.byKey(AudioLoudnessLimiterPanel.copySummaryKey),
        );
        await tester.tap(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey));
        await tester.pump();

        expect(clipboardText, equals(summaryA));
        expect(copiedPayloads, equals(<String>[summaryA]));
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Route 1: switching preset resets copied notice without Timer
        await tester.ensureVisible(
          find.byKey(const Key('loudness-preset-ebu-r128')),
        );
        await tester.tap(find.byKey(const Key('loudness-preset-ebu-r128')));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsNothing,
        );

        // Copy again, then Route 2: changing ceiling resets copied notice
        await tester.ensureVisible(
          find.byKey(AudioLoudnessLimiterPanel.copySummaryKey),
        );
        await tester.tap(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('loudness-ceiling--2.0')));
        await tester.tap(find.byKey(const Key('loudness-ceiling--2.0')));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsNothing,
        );

        // Copy again, then Route 3: re-measuring resets copied notice
        await tester.ensureVisible(
          find.byKey(AudioLoudnessLimiterPanel.copySummaryKey),
        );
        await tester.tap(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('loudness-measure')));
        await tester.tap(find.byKey(const Key('loudness-measure')));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsNothing,
        );

        // Copy again, then Route 4: collapsing & expanding panel resets copied notice
        await tester.ensureVisible(
          find.byKey(AudioLoudnessLimiterPanel.copySummaryKey),
        );
        await tester.tap(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Loudness and true-peak limiter'));
        await tester.tap(find.text('Loudness and true-peak limiter'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Loudness and true-peak limiter'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsNothing,
        );

        // Route 5: didUpdateWidget with a new controller resets copied notice
        await tester.ensureVisible(
          find.byKey(AudioLoudnessLimiterPanel.copySummaryKey),
        );
        await tester.tap(find.byKey(AudioLoudnessLimiterPanel.copySummaryKey));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsOneWidget,
        );

        final controller2 = EditorLoudnessMeterController();
        addTearDown(controller2.dispose);
        controller2.measure();
        await tester.pumpWidget(_host(controller2));
        await tester.pump();
        expect(
          find.byKey(AudioLoudnessLimiterPanel.copiedNoticeKey),
          findsNothing,
        );
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'T4: zero RenderFlex overflow and >=48x48dp touch targets across 1280x800, 390x844, and 844x390',
    (tester) async {
      final viewports = <Size>[
        const Size(1280, 800),
        const Size(390, 844),
        const Size(844, 390),
      ];

      for (final viewport in viewports) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = EditorLoudnessMeterController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(_host(controller));
        await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('loudness-normalize')));
        await tester.tap(find.byKey(const Key('loudness-normalize')));
        await tester.pumpAndSettle();

        final copyFinder = find.byKey(AudioLoudnessLimiterPanel.copySummaryKey);
        expect(copyFinder, findsOneWidget);
        final copySize = tester.getSize(copyFinder);
        expect(copySize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(copySize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        expect(tester.takeException(), isNull, reason: 'Overflow at $viewport');
        expect(find.byType(Dialog), findsNothing);
      }
    },
  );

  test(
    'T5: static Web-safe, redline, EditingBayTokens.cardRadius, and 4 permanentHonestyLocks guard',
    () {
      expect(
        AudioLoudnessLimiterPanel.permanentHonestyLocks,
        equals(const <String>[
          'defaultExportUsesLimiter=false',
          'v024OfficialGateFlipped=false',
          'verifiedOnLinuxCpuOnly=true',
          'platformReviewAccepted=false',
        ]),
      );

      final rawSource = File(
        'lib/audio_loudness_limiter_panel.dart',
      ).readAsStringSync();
      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_editor_ui/studio_editor_ui.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'BorderRadius.circular(10)',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'LimiterExportAdmission',
        'syncLock',
        'SetAudioTrackState',
      ]) {
        expect(
          rawSource.contains(forbidden),
          isFalse,
          reason: 'Forbidden token found in audio_loudness_limiter_panel.dart: $forbidden',
        );
      }
      expect(rawSource.contains('EditingBayTokens.cardRadius'), isTrue);
    },
  );
}
