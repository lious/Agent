import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/preset_thumbnail_preview_grid.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';

Widget _wrap(Widget child, {double width = 1280, double height = 800}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SizedBox(width: width, height: height, child: child),
    ),
  );
}

void main() {
  testWidgets(
    'T1: WorkbenchStateView.loading renders CircularProgressIndicator, deterministic skeleton bars, and zero overflow across 390x844 and 1280x800',
    (tester) async {
      addTearDown(tester.view.reset);

      // Determinate progress converges cleanly under pumpAndSettle().
      for (final viewport in const [Size(390, 844), Size(1280, 800)]) {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = viewport;
        await tester.pumpWidget(
          _wrap(
            const WorkbenchStateView.loading(
              title: '正在加载工作台与草稿…',
              detail: '首次打开正在准备素材索引',
              showSkeleton: true,
              progress: 0.45,
              compact: true,
            ),
            width: viewport.width,
            height: viewport.height,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('workbench-state-view')), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(
          find.byKey(const Key('workbench-state-skeleton')),
          findsOneWidget,
        );
        expect(find.text('正在加载工作台与草稿…'), findsOneWidget);
        expect(find.text('加载中'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Indeterminate progress renders cleanly under finite pump().
      await tester.pumpWidget(
        _wrap(
          const WorkbenchStateView.loading(
            title: '正在同步素材…',
            showSkeleton: true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('正在同步素材…'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: WorkbenchStateView.empty renders >=48dp inline CTA and PresetThumbnailPreviewGrid mounts empty state when items is empty',
    (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        _wrap(
          WorkbenchStateView.empty(
            title: '暂无匹配预设',
            detail: '尝试清空搜索关键词或切换分组',
            actionLabel: '清空筛选',
            onAction: () => tapped++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workbench-state-view')), findsOneWidget);
      expect(find.text('暂无内容'), findsOneWidget);
      expect(find.text('暂无匹配预设'), findsOneWidget);

      final cta = find.byKey(const Key('workbench-state-action'));
      expect(cta, findsOneWidget);
      final size = tester.getSize(cta);
      expect(size.width, greaterThanOrEqualTo(48.0));
      expect(size.height, greaterThanOrEqualTo(48.0));

      await tester.tap(cta);
      await tester.pumpAndSettle();
      expect(tapped, equals(1));
      expect(tester.takeException(), isNull);

      // Verify PresetThumbnailPreviewGrid empty fallback.
      await tester.pumpWidget(
        _wrap(
          PresetThumbnailPreviewGrid<String>(
            title: '滤镜预设',
            honestyLabel: '仅限云端 Linux 本机验证',
            items: const <String>[],
            idOf: (id) => id,
            labelOf: (id) => id,
            cardKeyPrefix: 'empty-filter',
            selectedId: null,
            hoveredId: null,
            onHoverChanged: (_) {},
            onSelect: (_) {},
            thumbnailBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workbench-state-view')), findsOneWidget);
      expect(find.textContaining('暂无'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: WorkbenchStateView.error renders dual-channel status, honest errorCode pill, and >=48dp inline retry button without modal',
    (tester) async {
      var retried = 0;
      await tester.pumpWidget(
        _wrap(
          WorkbenchStateView.error(
            title: '无法读取本地素材',
            detail: '请检查文件权限后重试，不会静默伪造成功',
            errorCode: 'MEDIA_PROBE_FAILED',
            actionLabel: '重试读取',
            onAction: () => retried++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workbench-state-view')), findsOneWidget);
      expect(find.text('错误'), findsOneWidget);
      expect(find.text('无法读取本地素材'), findsOneWidget);
      expect(
        find.byKey(const Key('workbench-state-error-code')),
        findsOneWidget,
      );
      expect(find.text('MEDIA_PROBE_FAILED'), findsOneWidget);

      final retry = find.byKey(const Key('workbench-state-action'));
      expect(retry, findsOneWidget);
      final size = tester.getSize(retry);
      expect(size.width, greaterThanOrEqualTo(48.0));
      expect(size.height, greaterThanOrEqualTo(48.0));

      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(retried, equals(1));
      expect(tester.takeException(), isNull);
    },
  );
}
