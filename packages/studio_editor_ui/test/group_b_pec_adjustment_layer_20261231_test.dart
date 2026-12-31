import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

void main() {
  group('Group B #1 / D3 Adjustment Layer UI & Snapshot Binding (T8)', () {
    test(
      'toggling adjustment and changing lift freezes into preview & export clone snapshots, and undo/redo restores values',
      () {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.selectClip('clip-v1');
        final ctrl = session.professional;

        // Baseline: adjustment disabled -> omitted from extracted snapshot
        expect(
          motion.extractClipAdjustmentLayersByClipId(
            session.professionalPanelPreview['clips'],
            clipIds: const {'clip-v1'},
          ),
          isNull,
        );
        final baselineClone = doc.createExportTimelineClone(
          projectTimeline: ctrl.exportCloneTimelineFromSession(),
        );
        expect(
          baselineClone.toNormalizedTimelineSnapshot().clipAdjustmentLayersByClipId,
          isNull,
        );

        // Enable adjustment and set lift = 1.25
        ctrl.set('adjustment', true);
        ctrl.set('lift', 1.25);

        final previewMap = motion.extractClipAdjustmentLayersByClipId(
          session.professionalPanelPreview['clips'],
          clipIds: const {'clip-v1'},
        );
        expect(previewMap, isNotNull);
        expect(previewMap!['clip-v1']!['adjustment'], isTrue);
        expect(previewMap['clip-v1']!['lift'], 1.25);

        final exportClone = doc.createExportTimelineClone(
          projectTimeline: ctrl.exportCloneTimelineFromSession(),
        );
        doc.fixExportCloneForTask(exportClone);
        final frozenSnap = exportClone.toNormalizedTimelineSnapshot();
        expect(frozenSnap.clipAdjustmentLayersByClipId, isNotNull);
        expect(frozenSnap.clipAdjustmentLayersByClipId!['clip-v1']!['adjustment'], isTrue);
        expect(frozenSnap.clipAdjustmentLayersByClipId!['clip-v1']!['lift'], 1.25);

        // Later live edit must NOT mutate frozen export clone snapshot
        ctrl.set('lift', -0.75);
        expect(frozenSnap.clipAdjustmentLayersByClipId!['clip-v1']!['lift'], 1.25);

        // Undo restores lift=1.25, then undo again restores lift before 1.25, then undo disables adjustment
        session.undo();
        expect(
          motion.extractClipAdjustmentLayersByClipId(
            session.professionalPanelPreview['clips'],
            clipIds: const {'clip-v1'},
          )!['clip-v1']!['lift'],
          1.25,
        );
        session.undo();
        session.undo();
        expect(
          motion.extractClipAdjustmentLayersByClipId(
            session.professionalPanelPreview['clips'],
            clipIds: const {'clip-v1'},
          ),
          isNull,
        );

        // Redo re-enables adjustment and restores lift=1.25
        session.redo();
        session.redo();
        final redoneMap = motion.extractClipAdjustmentLayersByClipId(
          session.professionalPanelPreview['clips'],
          clipIds: const {'clip-v1'},
        );
        expect(redoneMap!['clip-v1']!['adjustment'], isTrue);
        expect(redoneMap['clip-v1']!['lift'], 1.25);

        // Exception wrapper maps ClipAdjustmentLayerException -> StudioException
        expect(
          () => parseMappedClipAdjustmentLayerSpec({'adjustment': 'bad'}),
          throwsA(
            predicate(
              (e) => e.toString().contains('CLIP_ADJUSTMENT_LAYER_INVALID'),
            ),
          ),
        );
      },
    );

    for (final viewport in [const Size(390, 844), const Size(1280, 800)]) {
      testWidgets(
        'both honesty banners render exact R3 copy with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {


          await tester.binding.setSurfaceSize(viewport);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          session.selectClip('clip-v1');

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ProfessionalInspector(
                  controller: session.professional,
                  tab: '动效',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('d3-motion-curve-banner')), findsOneWidget);
          expect(
            find.text(
              '12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（原生转场含上轨调节图层 Push/Slide/Zoom 或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）',
            ),
            findsOneWidget,
          );

          expect(find.byKey(const Key('motion-fx-honesty-badge')), findsOneWidget);
          expect(
            find.text(
              '纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure 与完整调色栈）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。',
            ),
            findsOneWidget,
          );

          expect(tester.takeException(), isNull);
        },
      );
    }

    test(
      'T7: controller & export clone snapshot simultaneously carry clipAdjustmentLayersByClipId and clipColorGradesByClipId (LUT/HSL/curves)',
      () {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.selectClip('clip-v1');
        final ctrl = session.professional;

        ctrl.set('adjustment', true);
        ctrl.set('lift', 0.5);
        ctrl.set('creativeLut', 'warm');
        ctrl.set('saturation', 0.35);
        ctrl.set('rgbCurve', 0.25);

        final exportClone = doc.createExportTimelineClone(
          projectTimeline: ctrl.exportCloneTimelineFromSession(),
        );
        doc.fixExportCloneForTask(exportClone);
        final snap = exportClone.toNormalizedTimelineSnapshot();

        expect(snap.clipAdjustmentLayersByClipId, isNotNull);
        expect(snap.clipAdjustmentLayersByClipId!['clip-v1']!['adjustment'], isTrue);
        expect(snap.clipAdjustmentLayersByClipId!['clip-v1']!['lift'], 0.5);

        expect(snap.clipColorGradesByClipId, isNotNull);
        expect(snap.clipColorGradesByClipId!['clip-v1']!['creativeLut'], 'warm');
        expect(snap.clipColorGradesByClipId!['clip-v1']!['saturation'], 0.35);
        expect(snap.clipColorGradesByClipId!['clip-v1']!['rgbCurve'], 0.25);
        expect(snap.clipColorGradesByClipId!['clip-v1']!['lift'], 0.5);
      },
    );

    for (final viewport in [const Size(390, 844), const Size(1280, 800)]) {
      testWidgets(
        'T7: pro-color-pec-honesty banner & motion-fx-honesty-badge liveRegion Semantics render with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          await tester.binding.setSurfaceSize(viewport);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          session.selectClip('clip-v1');

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ProfessionalInspector(
                  controller: session.professional,
                  tab: '动效',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final badgeFinder = find.byKey(const Key('motion-fx-honesty-badge'));
          expect(badgeFinder, findsOneWidget);
          final semanticsAncestor = find.ancestor(
            of: badgeFinder,
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.liveRegion == true,
            ),
          );
          expect(semanticsAncestor, findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ProfessionalInspector(
                  controller: session.professional,
                  tab: '调色',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('pro-color-pec-honesty')), findsOneWidget);
          expect(
            find.text(
              '三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（含单轨与多轨原生转场及上层调节图层；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）',
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
