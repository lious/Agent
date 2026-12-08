import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
  CreationDraftsController? drafts,
  DesktopWorkbenchSession? session,
  StudioDesktopRoute route = StudioDesktopRoute.hub,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: kind,
      interactionOverride: DesktopInteractionPlatform.linux,
      initialRoute: route,
      initialWidth: size.width,
      drafts: drafts,
      session: session,
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('export opens right rail not dialog; exclusive with inspector', (
    tester,
  ) async {
    final drafts = CreationDraftsController();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      drafts: drafts,
      session: session,
    );
    await tester.tap(find.byKey(const Key('creation-hub-start')));
    await tester.pump();
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);

    await tester.tap(find.byKey(const Key('workbench-export')));
    await tester.pump();
    expect(find.byKey(const Key('pro-export-rail')), findsOneWidget);
    expect(find.text('渲染队列'), findsNothing); // no dialog title
    expect(find.byType(AlertDialog), findsNothing);
    expect(session.rightRail, WorkbenchRightRailKind.export);
    expect(session.professional.inspectorTab, '');

    session.professional.selectInspector('调色');
    session.refreshUi();
    await tester.pump();
    // opening export again should clear inspector
    await tester.tap(find.byKey(const Key('workbench-export')));
    await tester.pump();
    expect(session.professional.inspectorTab, '');
    expect(find.byKey(const Key('pro-export-rail')), findsOneWidget);
  });

  testWidgets('compact export uses full-width layer', (tester) async {
    final drafts = CreationDraftsController();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(390, 844),
      kind: StudioPlatformUxKind.mobileCompact,
      drafts: drafts,
      session: session,
    );
    await tester.tap(find.byKey(const Key('creation-hub-start')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('workbench-export')));
    await tester.pump();
    expect(find.byKey(const Key('pro-export-fullwidth-layer')), findsOneWidget);
    expect(find.byKey(const Key('pro-export-rail')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('caption burn defaults off with motion honesty note', (
    tester,
  ) async {
    final drafts = CreationDraftsController();
    final session = DesktopWorkbenchSession()
      ..exportCaptionsHaveMotion = true;
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      drafts: drafts,
      session: session,
    );
    await tester.tap(find.byKey(const Key('creation-hub-start')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('workbench-export')));
    await tester.pump();

    expect(session.captionBurnEnabled, isFalse);
    final burn = tester.widget<SwitchListTile>(
      find.byKey(const Key('pro-export-caption-burn')),
    );
    expect(burn.value, isFalse);
    expect(find.byKey(const Key('pro-export-burn-motion-note')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pro-export-caption-burn')));
    await tester.pump();
    expect(session.captionBurnEnabled, isTrue);
    expect(find.byKey(const Key('pro-export-burn-unwired')), findsOneWidget);
  });

  testWidgets('delivery check has back-to-export', (tester) async {
    final drafts = CreationDraftsController();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      drafts: drafts,
      session: session,
    );
    await tester.tap(find.byKey(const Key('creation-hub-start')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('workbench-export')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('pro-delivery-check-open')));
    await tester.tap(find.byKey(const Key('pro-delivery-check-open')));
    await tester.pump();
    expect(find.byKey(const Key('pro-delivery-check-panel')), findsOneWidget);
    expect(find.byKey(const Key('pro-delivery-check-back')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pro-delivery-check-back')));
    await tester.pump();
    expect(find.byKey(const Key('pro-export-rail')), findsOneWidget);
  });

  testWidgets('hub media-bin without draft goes to drafts, no dialog', (
    tester,
  ) async {
    final drafts = CreationDraftsController(seed: const []);
    addTearDown(drafts.dispose);
    await _pump(tester, size: const Size(1400, 900), drafts: drafts);
    expect(drafts.openDraft, isNull);
    final before = drafts.drafts.length;
    await tester.tap(find.byKey(const Key('media-bin-open')));
    await tester.pump();
    expect(drafts.section, CreationHubSection.drafts);
    expect(drafts.drafts.length, before);
    expect(drafts.openDraft, isNull);
    expect(find.byKey(const Key('media-bin-panel')), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byKey(const Key('creation-hub-drafts-empty')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-empty-new-video')), findsOneWidget);
  });

  testWidgets('workbench media-bin focuses left rail tab, no dialog', (
    tester,
  ) async {
    final drafts = CreationDraftsController();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      drafts: drafts,
      session: session,
    );
    await tester.tap(find.byKey(const Key('creation-hub-start')));
    await tester.pump();
    expect(session.leftMediaTabIndex, 0);
    await tester.tap(find.byKey(const Key('media-bin-open')));
    await tester.pump();
    expect(session.leftMediaTabIndex, 1);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byKey(const Key('media-bin-panel')), findsOneWidget);
    expect(find.byKey(const Key('media-bin-tab')), findsOneWidget);
  });
}
