import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/default_workbench_live_preview.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_session.dart';

DesktopWorkbenchSession _newSession({bool withLut = true}) {
  final s = DesktopWorkbenchSession();
  if (withLut) {
    s.applyPrefab(
      assetId: 'lut.neutral-calibration',
      label: 'Neutral',
      type: 'lutCube',
    );
  }
  return s;
}

Widget _wrap(Widget child, {double? width}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: width == null ? child : SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('Slice M31: DefaultWorkbenchLivePreview dark bay upgrade', () {
    testWidgets(
      'T1: controls=true renders EditingBayTokens surface, LUT & channel cards, legacy keys & honesty badge',
      (tester) async {
        final s = _newSession(withLut: true);
        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s, controls: true)),
        );
        await tester.pumpAndSettle();

        final panel = tester.widget<Material>(
          find.byKey(const Key('default-live-preview-controls-panel')),
        );
        expect(panel.color, const Color(EditingBayTokens.surface));

        final lutCard = tester.widget<Material>(
          find.byKey(const Key('default-live-preview-lut-card')),
        );
        expect(lutCard.color, const Color(EditingBayTokens.surfaceRaised));
        expect(find.byKey(const Key('default-lut-strength')), findsOneWidget);

        for (final ch in AdmittedKeyframeChannel.values) {
          final chCard = tester.widget<Material>(
            find.byKey(Key('default-live-preview-channel-${ch.name}')),
          );
          expect(chCard.color, const Color(EditingBayTokens.surfaceRaised));
          expect(
            find.byKey(Key('default-keyframe-${ch.name}')),
            findsOneWidget,
          );
          expect(find.text('${ch.name} · 播放头关键帧'), findsOneWidget);
        }

        final honesty = find.byKey(
          const Key('default-live-preview-honesty-badge'),
        );
        expect(honesty, findsOneWidget);
        expect(find.text('曲线绑定当前草稿；未添加关键帧时保持静态'), findsOneWidget);
        final semantics = tester.widget<Semantics>(
          find.ancestor(of: honesty, matching: find.byType(Semantics)).first,
        );
        expect(semantics.properties.liveRegion, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: asset load error renders Fail-Closed dark error card with liveRegion and no dialogs',
      (tester) async {
        final s = _newSession(withLut: false);
        s.applyPrefab(
          assetId: 'lut.nonexistent-m31-guard',
          label: 'Missing',
          type: 'lutCube',
        );
        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s, controls: true)),
        );
        await tester.pumpAndSettle();

        final errCard = find.byKey(
          const Key('default-live-preview-error-card'),
        );
        expect(errCard, findsOneWidget);
        final mat = tester.widget<Material>(errCard);
        expect(mat.color, const Color(EditingBayTokens.surfaceRaised));
        expect(find.text('预览资源不可用；未替换为其他效果'), findsOneWidget);
        final semantics = tester.widget<Semantics>(
          find.ancestor(of: errCard, matching: find.byType(Semantics)).first,
        );
        expect(semantics.properties.liveRegion, isTrue);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: controls=false renders dark canvas frame and controls=true sliders update session',
      (tester) async {
        final s = _newSession(withLut: true);
        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s, controls: false)),
        );
        await tester.pumpAndSettle();

        final frame = tester.widget<Material>(
          find.byKey(const Key('default-live-preview-canvas-frame')),
        );
        expect(frame.color, const Color(EditingBayTokens.canvas));

        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s, controls: true)),
        );
        await tester.pumpAndSettle();

        final lutSlider = tester.widget<Slider>(
          find.byKey(const Key('default-lut-strength')),
        );
        lutSlider.onChanged!(0.42);
        expect(s.previewStrength, closeTo(0.42, 0.001));

        final opacitySlider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        opacitySlider.onChanged!(0.65);
        expect(
          s.previewValue(AdmittedKeyframeChannel.opacity),
          closeTo(0.65, 0.001),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48dp slider touch height across 240dp, 390x844, 844x390 & 1280x800',
      (tester) async {
        final viewports = <(Size, double?)>[
          (const Size(1280, 800), 240),
          (const Size(390, 844), null),
          (const Size(844, 390), null),
          (const Size(1280, 800), null),
        ];
        for (final (size, panelWidth) in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final s = _newSession(withLut: true);
          await tester.pumpWidget(
            _wrap(
              DefaultWorkbenchLivePreview(session: s, controls: true),
              width: panelWidth,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final lutSize = tester.getSize(
            find.byKey(const Key('default-lut-strength')),
          );
          expect(
            lutSize.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          for (final ch in AdmittedKeyframeChannel.values) {
            final chSize = tester.getSize(
              find.byKey(Key('default-keyframe-${ch.name}')),
            );
            expect(
              chSize.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on lib/default_workbench_live_preview.dart',
      () {
        final raw = File(
          'lib/default_workbench_live_preview.dart',
        ).readAsStringSync();
        final codeOnly = raw
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ];
        for (final token in forbidden) {
          expect(
            codeOnly.contains(token),
            isFalse,
            reason: 'Forbidden token found: $token',
          );
        }
        expect(codeOnly.contains('EditingBayTokens.'), isTrue);
      },
    );
  });
}
