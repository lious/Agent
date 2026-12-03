import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

void main() {
  testWidgets('queue dialog surfaces honest unavailable executor and fails start without fabricate', (
    tester,
  ) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await pumpShell(tester, session);
    await tester.tap(find.byKey(const Key('pro-render-queue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    expect(
      find.textContaining('Web 端暂不支持本地 FFmpeg 编码'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('pro-queue-enqueue-h264')));
    await tester.pumpAndSettle();
    expect(session.professional.queue.jobs, hasLength(1));
    await tester.tap(find.byKey(const Key('pro-queue-run')));
    await tester.pumpAndSettle();
    expect(
      session.professional.queue.jobs.single.status,
      RenderJobStatus.failed,
    );
    expect(
      session.professional.queue.jobs.single.errorMessage,
      contains('Web 端暂不支持本地 FFmpeg 编码'),
    );
    expect(session.professional.jobResults, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
