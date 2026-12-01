import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';

Widget _host(EditorLoudnessMeterController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: AudioLoudnessLimiterPanel(controller: controller),
    ),
  ),
);

void main() {
  testWidgets('panel shows the planned DSP honesty badge', (tester) async {
    final controller = EditorLoudnessMeterController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loudness-dsp-badge')), findsOneWidget);
    expect(
      find.text('code-layer DSP / V-024 and I-060 remain planned'),
      findsOneWidget,
    );
    expect(controller.v024Claimed, isFalse);
    expect(controller.i060Claimed, isFalse);
    expect(controller.defaultExportUsesLimiter, isFalse);
  });

  testWidgets('preset selector and undo update the target', (tester) async {
    final controller = EditorLoudnessMeterController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('loudness-preset-ebu-r128')));
    await tester.tap(find.byKey(const Key('loudness-preset-ebu-r128')));
    await tester.pump();
    expect(controller.preset.targetLufs, -23.0);
    await tester.tap(find.byKey(const Key('loudness-preset-undo')));
    await tester.pump();
    expect(controller.preset.targetLufs, -14.0);
  });

  testWidgets('measure and two-pass normalize show LUFS and true-peak', (
    tester,
  ) async {
    final controller = EditorLoudnessMeterController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('loudness-measure')));
    await tester.tap(find.byKey(const Key('loudness-measure')));
    await tester.pump();
    expect(find.byKey(const Key('loudness-meter-readout')), findsOneWidget);
    expect(find.textContaining('-20.0 LUFS'), findsWidgets);
    expect(controller.lastReading!.integratedLufs, closeTo(-20.0, 0.15));

    await tester.ensureVisible(find.byKey(const Key('loudness-normalize')));
    await tester.tap(find.byKey(const Key('loudness-normalize')));
    await tester.pump();
    expect(find.byKey(const Key('loudness-normalize-report')), findsOneWidget);
    expect(find.textContaining('Two-pass normalizer'), findsOneWidget);
    expect(controller.lastReport!.output.integratedLufs, closeTo(-14.0, 0.2));
    expect(controller.lastReport!.output.truePeakDbTp, isNotNull);
    expect(
      controller.lastReport!.output.truePeakDbTp!,
      lessThanOrEqualTo(-1.0 + 0.1),
    );
  });
}
