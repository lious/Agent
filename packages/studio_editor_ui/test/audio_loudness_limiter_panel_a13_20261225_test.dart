import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _host(EditorLoudnessMeterController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: AudioLoudnessLimiterPanel(controller: controller),
    ),
  ),
);

Color? _buttonBackgroundColor(WidgetTester tester, Key key) {
  final button = tester.widget<OutlinedButton>(find.byKey(key));
  return button.style?.backgroundColor?.resolve(<WidgetState>{});
}

Color? _buttonForegroundColor(WidgetTester tester, Key key) {
  final button = tester.widget<OutlinedButton>(find.byKey(key));
  return button.style?.foregroundColor?.resolve(<WidgetState>{});
}

void main() {
  testWidgets('T1: all interactive buttons meet >=48x48dp touch targets', (
    tester,
  ) async {
    final controller = EditorLoudnessMeterController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
    await tester.pumpAndSettle();

    final buttonKeys = <Key>[
      for (final preset in LoudnessPreset.catalog)
        Key('loudness-preset-${preset.id}'),
      const Key('loudness-preset-undo'),
      const Key('loudness-preset-redo'),
      for (final ceiling in const [-0.5, -1.0, -2.0])
        Key('loudness-ceiling-$ceiling'),
      const Key('loudness-measure'),
      const Key('loudness-normalize'),
      const Key('loudness-preview-single'),
    ];

    for (final key in buttonKeys) {
      final finder = find.byKey(key);
      expect(finder, findsOneWidget, reason: 'Missing button $key');
      final size = tester.getSize(finder);
      expect(
        size.width,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
        reason: 'Button $key width ${size.width} < 48dp',
      );
      expect(
        size.height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
        reason: 'Button $key height ${size.height} < 48dp',
      );
    }
  });

  testWidgets(
    'T2: active preset & ceiling highlight, preset undo/redo loop, and zero dialogs',
    (tester) async {
      final controller = EditorLoudnessMeterController();
      addTearDown(controller.dispose);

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
        _buttonBackgroundColor(tester, initialPresetKey),
        equals(const Color(EditingBayTokens.accent)),
      );
      expect(
        _buttonForegroundColor(tester, initialPresetKey),
        equals(const Color(EditingBayTokens.onAccent)),
      );
      expect(
        _buttonBackgroundColor(tester, ceilingNeg1Key),
        equals(const Color(EditingBayTokens.accent)),
      );
      expect(tester.widget<OutlinedButton>(find.byKey(undoKey)).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(find.byKey(redoKey)).onPressed, isNull);

      await tester.ensureVisible(find.byKey(ebuKey));
      await tester.tap(find.byKey(ebuKey));
      await tester.pump();
      expect(controller.preset.id, 'ebu-r128');
      expect(
        _buttonBackgroundColor(tester, ebuKey),
        equals(const Color(EditingBayTokens.accent)),
      );
      expect(
        _buttonBackgroundColor(tester, initialPresetKey),
        equals(const Color(EditingBayTokens.surfaceRaised)),
      );

      await tester.ensureVisible(find.byKey(undoKey));
      await tester.tap(find.byKey(undoKey));
      await tester.pump();
      expect(controller.preset.targetLufs, -14.0);
      expect(controller.canRedoPreset, isTrue);
      expect(
        tester.widget<OutlinedButton>(find.byKey(redoKey)).onPressed,
        isNotNull,
      );

      await tester.ensureVisible(find.byKey(redoKey));
      await tester.tap(find.byKey(redoKey));
      await tester.pump();
      expect(controller.preset.id, 'ebu-r128');
      expect(controller.preset.targetLufs, -23.0);

      await tester.ensureVisible(find.byKey(ceilingNeg2Key));
      await tester.tap(find.byKey(ceilingNeg2Key));
      await tester.pump();
      expect(controller.ceilingDbTp, -2.0);
      expect(
        _buttonBackgroundColor(tester, ceilingNeg2Key),
        equals(const Color(EditingBayTokens.accent)),
      );
      expect(
        _buttonBackgroundColor(tester, ceilingNeg1Key),
        equals(const Color(EditingBayTokens.surfaceRaised)),
      );

      await tester.ensureVisible(find.byKey(const Key('loudness-measure')));
      await tester.tap(find.byKey(const Key('loudness-measure')));
      await tester.pump();
      expect(controller.lastReading, isNotNull);

      await tester.ensureVisible(find.byKey(const Key('loudness-normalize')));
      await tester.tap(find.byKey(const Key('loudness-normalize')));
      await tester.pump();
      expect(controller.lastReport, isNotNull);
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets('T3: permanent V-024 and I-060 honesty locks stay false', (
    tester,
  ) async {
    final controller = EditorLoudnessMeterController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('loudness-dsp-badge')), findsOneWidget);
    expect(controller.v024Claimed, isFalse);
    expect(controller.i060Claimed, isFalse);
    expect(controller.defaultExportUsesLimiter, isFalse);

    await tester.ensureVisible(find.byKey(const Key('loudness-measure')));
    await tester.tap(find.byKey(const Key('loudness-measure')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const Key('loudness-normalize')));
    await tester.tap(find.byKey(const Key('loudness-normalize')));
    await tester.pump();

    expect(find.byKey(const Key('loudness-dsp-badge')), findsOneWidget);
    expect(controller.v024Claimed, isFalse);
    expect(controller.i060Claimed, isFalse);
    expect(controller.defaultExportUsesLimiter, isFalse);
  });

  testWidgets(
    'T4: zero RenderFlex overflow across 1280x800, 390x844, and 844x390',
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

        await tester.ensureVisible(find.byKey(const Key('loudness-measure')));
        await tester.tap(find.byKey(const Key('loudness-measure')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('loudness-normalize')));
        await tester.tap(find.byKey(const Key('loudness-normalize')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'Overflow at $viewport');
        expect(find.byType(Dialog), findsNothing);
      }
    },
  );

  test('T5: static Web-safe and audio redline guard', () {
    final source = File('lib/audio_loudness_limiter_panel.dart')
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
      'LimiterExportAdmission',
      'syncLock',
      'SetAudioTrackState',
    ]) {
      expect(
        source.contains(forbidden),
        isFalse,
        reason: 'Forbidden token found in audio_loudness_limiter_panel.dart: $forbidden',
      );
    }
  });
}
