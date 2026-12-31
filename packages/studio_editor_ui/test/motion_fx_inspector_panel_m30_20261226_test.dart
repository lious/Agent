import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/bezier_curve_editor_card.dart';
import 'package:studio_editor_ui/motion_fx_inspector_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

KeyframeTrack _sampleTrack() => KeyframeTrack(
  property: 'position.x',
  keys: [
    BezierKeyframe(
      time: 0,
      value: 0,
      interpolation: KeyframeInterpolation.bezier,
      preset: EasingPreset.easeInOut,
    ),
    BezierKeyframe(time: 2, value: 1),
  ],
);

SpeedRampCurve _sampleRamp() => SpeedRampCurve.preset(
  SpeedRampPreset.heroTime,
  sourceDuration: 2,
  reverse: true,
  preservePitch: true,
);

MaskStack _sampleMasks() => MaskStack([
  MaskStackEntry(ShapeMask(id: 'm1', shape: MaskShape.star)),
]);

List<AdjustmentLayerClip> _sampleLayers(MaskStack masks) => [
  AdjustmentLayerClip(
    id: 'grade',
    start: 0,
    end: 2,
    trackIndex: 2,
    effects: [AdjustmentEffect(id: 'color')],
    masks: masks,
  ),
];

void main() {
  group('Slice M30: MotionFxInspectorPanel dark bay upgrade', () {
    testWidgets(
      'T1: default empty state renders EditingBayTokens surface, 3 surfaceRaised cards & non-dismissible honesty badge',
      (tester) async {
        await tester.pumpWidget(_wrap(const MotionFxInspectorPanel()));

        final panelFinder = find.byKey(const Key('motion-fx-inspector-panel'));
        expect(panelFinder, findsOneWidget);
        final panelMat = tester.widget<Material>(panelFinder);
        expect(panelMat.color, const Color(EditingBayTokens.surface));
        expect(panelMat.clipBehavior, Clip.antiAlias);

        for (final keyName in <String>[
          'motion-fx-speed-ramp-card',
          'motion-fx-mask-card',
          'motion-fx-adjustment-card',
        ]) {
          final cardFinder = find.byKey(Key(keyName));
          expect(cardFinder, findsOneWidget);
          final cardMat = tester.widget<Material>(cardFinder);
          expect(cardMat.color, const Color(EditingBayTokens.surfaceRaised));
          expect(cardMat.clipBehavior, Clip.antiAlias);
        }

        expect(
          find.byKey(const Key('motion-fx-honesty-badge')),
          findsOneWidget,
        );
        expect(
          find.text(
            '纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure 与完整调色栈）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('变速：未挂载曲线'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: populated speedRamp, masks & adjustment layers summarize live evaluation accurately',
      (tester) async {
        final masks = _sampleMasks();
        await tester.pumpWidget(
          _wrap(
            MotionFxInspectorPanel(
              speedRamp: _sampleRamp(),
              masks: masks,
              playhead: 1,
              videoTrackIndex: 0,
              layers: _sampleLayers(masks),
            ),
          ),
        );

        expect(
          find.descendant(
            of: find.byKey(const Key('motion-fx-speed-ramp-card')),
            matching: find.textContaining('倒放'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('需音频处理后端'), findsOneWidget);
        expect(find.textContaining('star'), findsOneWidget);
        expect(find.textContaining('grade: color'), findsOneWidget);
        expect(find.textContaining('待蒙版采样'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: KeyframeTrack passthrough renders BezierCurveEditorCard without dialogs',
      (tester) async {
        final commits = <KeyframeTrack>[];
        await tester.pumpWidget(
          _wrap(
            MotionFxInspectorPanel(
              track: _sampleTrack(),
              onTrackChanged: commits.add,
            ),
          ),
        );

        expect(find.byType(BezierCurveEditorCard), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(SimpleDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 240dp inspector, 390x844, 844x390 & 1280x800',
      (tester) async {
        final masks = _sampleMasks();
        final viewports = <Size>[
          const Size(240, 720),
          const Size(390, 844),
          const Size(844, 390),
          const Size(1280, 800),
        ];

        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(_wrap(const MotionFxInspectorPanel()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Empty overflow $size');

          await tester.pumpWidget(
            _wrap(
              MotionFxInspectorPanel(
                speedRamp: _sampleRamp(),
                masks: masks,
                playhead: 1,
                layers: _sampleLayers(masks),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Populated overflow $size',
          );
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/motion_fx_inspector_panel.dart', () {
      final source = File('lib/motion_fx_inspector_panel.dart').readAsStringSync();
      final codeLines = source
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      expect(codeLines, contains('workbench_editing_bay_theme.dart'));
      expect(codeLines, contains('EditingBayTokens'));
      expect(codeLines, isNot(contains('package:flutter/material.dart')));
      expect(codeLines, isNot(contains('dart:io')));
      expect(codeLines, isNot(contains('dart:ffi')));
      expect(codeLines, isNot(contains('dart:isolate')));
      expect(codeLines, isNot(contains('dart:html')));
      expect(codeLines, isNot(contains('studio_sdk.dart')));
      expect(codeLines, isNot(contains('Color(0x')));
      expect(codeLines, isNot(contains('showDialog')));
      expect(codeLines, isNot(contains('AlertDialog')));
      expect(codeLines, isNot(contains('SimpleDialog')));
      expect(codeLines, isNot(contains('showModalBottomSheet')));
      expect(codeLines, isNot(contains('DateTime.now')));
      expect(codeLines, isNot(contains('Timer.')));
    });
  });
}
