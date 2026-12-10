import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

Future<void> pumpShell(WidgetTester tester, DesktopWorkbenchSession s) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      interactionOverride: DesktopInteractionPlatform.linux,
      session: s,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      renderExecutor: const UnavailableRenderExecutor(
        reason: 'Web 端暂不支持本地 FFmpeg 编码，请在桌面端运行队列导出',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Map<String, dynamic> _timeline() => {
      'clips': [
        {'id': 'c1', 'startUs': 0, 'durationUs': 1_000_000, 'paid': false},
      ],
      'captions': <Map<String, dynamic>>[],
      'mediaVersionsByClipId': {'c1': 'rev-a'},
      'captionFonts': <String>['NotoSans'],
      'clipGainsByClipId': <String, dynamic>{},
      'includeEmbeddedAudioInProgramAudio': false,
      'limiterChoice': {'enabled': false},
    };

void main() {
  testWidgets(
    'render queue shows export-clone marks from presentation hints without new controls',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      final clone = doc.createExportTimelineClone(projectTimeline: _timeline());
      session.professional.bindExportTimelineClone(clone);

      await pumpShell(tester, session);
      await tester.tap(find.byKey(const Key('pro-render-queue')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pro-queue-export-clone-mark')), findsOneWidget);
      expect(
        find.textContaining('导出克隆（不是编辑工程的监视器）'),
        findsOneWidget,
      );
      // Task not fixed yet: no in-progress task-fixed mark.
      expect(
        find.byKey(const Key('pro-queue-export-task-fixed-mark')),
        findsNothing,
      );

      // Fix for task; reopen dialog marks should include task-fixed notice.
      doc.fixExportCloneForTask(clone);
      session.professional.bindExportTimelineClone(clone);
      await tester.tap(find.text('关闭').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pro-render-queue')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('pro-queue-export-task-fixed-mark')),
        findsOneWidget,
      );
      final mark = tester.widget<Text>(
        find.byKey(const Key('pro-queue-export-task-fixed-mark')),
      );
      expect(mark.data, contains('任务开始时固定的那一版'));
      expect(mark.data, contains('之后的单独编辑留给之后的导出'));
      // Still marked as export clone; still not on the program monitor.
      expect(find.byKey(const Key('pro-queue-export-clone-mark')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
