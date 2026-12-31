import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/export_timeline_clone.dart' as doc;
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

void main() {
  group('Group B #1 (PEC) / D3 Video Clip Reverse & Freeze UI (T8)', () {
    testWidgets(
      'T8: new switches write pecReverse/pecFreeze, carry clipRetimeByClipId to preview & export clone, undo/redo works, legacy switches stay disabled, d3-reverse-freeze-reason updated',
      (tester) async {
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

        final legacyRev = tester.widget<SwitchListTile>(
          find.byKey(const Key('closed-legacy-reverse-disabled')),
        );
        final legacyFrz = tester.widget<SwitchListTile>(
          find.byKey(const Key('closed-legacy-freeze-disabled')),
        );
        expect(legacyRev.onChanged, isNull);
        expect(legacyFrz.onChanged, isNull);

        expect(find.byKey(const Key('d3-reverse-freeze-reason')), findsOneWidget);
        expect(
          find.text(
            '旧文档级倒放/定格开关保持禁用（不开放文档 P2 timeMap）；请使用上方「倒放（画面与该片段节目音频）」「定格（画面保持首帧，该片段节目音频静音）」开关。默认未链接模式下，勾选视频片段不会自动作用于音轨上的独立音频片段：仅当该片段自身有节目音频贡献（如内嵌音频模式或选中音频片段），或工程保留完整链接组且音频端未单独设置时，音频才按采样帧倒序或静音；保调见下方说明。',
          ),
          findsOneWidget,
        );

        final revFinder = find.byKey(const Key('d3-pec-reverse'));
        final frzFinder = find.byKey(const Key('d3-pec-freeze'));
        expect(revFinder, findsOneWidget);
        expect(frzFinder, findsOneWidget);

        await tester.ensureVisible(revFinder);
        await tester.tap(revFinder);
        await tester.pumpAndSettle();

        await tester.ensureVisible(frzFinder);
        await tester.tap(frzFinder);
        await tester.pumpAndSettle();

        final previewRetime = motion.extractClipRetimeByClipId(
          session.professionalPanelPreview['clips'],
          clipIds: const {'clip-v1'},
        );
        expect(previewRetime, isNotNull);
        expect(previewRetime!['clip-v1']!['pecReverse'], isTrue);
        expect(previewRetime['clip-v1']!['pecFreeze'], isTrue);

        final exportTimeline = session.professional
            .exportCloneTimelineFromSession();
        final clone = doc.createExportTimelineClone(
          projectTimeline: exportTimeline,
        );
        doc.fixExportCloneForTask(clone);
        final exportSnap = clone.toNormalizedTimelineSnapshot();
        expect(exportSnap.clipRetimeByClipId, isNotNull);
        expect(exportSnap.clipRetimeByClipId!['clip-v1']!['pecReverse'], isTrue);
        expect(exportSnap.clipRetimeByClipId!['clip-v1']!['pecFreeze'], isTrue);

        session.undo();
        final afterUndo1 = motion.extractClipRetimeByClipId(
          session.professionalPanelPreview['clips'],
          clipIds: const {'clip-v1'},
        );
        expect(afterUndo1!['clip-v1']!['pecReverse'], isTrue);
        expect(afterUndo1['clip-v1']!['pecFreeze'], isNot(isTrue));

        session.undo();
        expect(
          motion.extractClipRetimeByClipId(
            session.professionalPanelPreview['clips'],
            clipIds: const {'clip-v1'},
          ),
          isNull,
        );

        session.redo();
        session.redo();
        final afterRedo = motion.extractClipRetimeByClipId(
          session.professionalPanelPreview['clips'],
          clipIds: const {'clip-v1'},
        );
        expect(afterRedo!['clip-v1']!['pecReverse'], isTrue);
        expect(afterRedo['clip-v1']!['pecFreeze'], isTrue);

        expect(
          () => parseMappedClipRetimeSpec({'pecReverse': 'bad'}),
          throwsA(
            predicate((e) => e.toString().contains('CLIP_RETIME_INVALID')),
          ),
        );
      },
    );

    for (final viewport in [const Size(390, 844), const Size(1280, 800)]) {
      testWidgets(
        'both honesty banners render exact R2 copy with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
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
  });
}
