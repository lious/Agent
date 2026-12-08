import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/shell_destination_wiring.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
  DesktopInteractionPlatform interaction = DesktopInteractionPlatform.linux,
  CreationDraftsController? drafts,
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
      interactionOverride: interaction,
      initialRoute: StudioDesktopRoute.hub,
      initialWidth: size.width,
      drafts: drafts,
    ),
  );
  await tester.pump();
}

void main() {
  test('shell destinations keep new hub entries off the empty workbench', () {
    expect(
      shellDestinationFor(StudioFeatureEntry.agentConversation),
      StudioShellDestination.agent,
    );
    expect(
      shellDestinationFor(StudioFeatureEntry.castCrew),
      StudioShellDestination.castPlay,
    );
    expect(
      shellDestinationFor(StudioFeatureEntry.murderMystery),
      StudioShellDestination.murderPlay,
    );
    expect(
      shellDestinationFor(StudioFeatureEntry.toolCharacters),
      StudioShellDestination.characters,
    );
    expect(
      shellDestinationFor(StudioFeatureEntry.toolPreview3d),
      StudioShellDestination.preview3dTool,
    );
    expect(
      shellDestinationFor(StudioFeatureEntry.aiScriptToFilm),
      StudioShellDestination.sceneWorkflow,
    );
    expect(
      shellDestinationFor(StudioFeatureEntry.sceneStory),
      StudioShellDestination.sceneWorkflow,
    );
    expect(
      shellDestinationFor(StudioFeatureEntry.newVideoProject),
      StudioShellDestination.workbench,
    );
    expect(destinationNeedsDraft(StudioShellDestination.agent), isFalse);
    expect(destinationNeedsDraft(StudioShellDestination.sceneWorkflow), isTrue);
  });

  testWidgets('new hub entries open their own page shells, not workbench', (
    tester,
  ) async {
    final drafts = CreationDraftsController();
    addTearDown(drafts.dispose);
    await _pump(tester, size: const Size(1400, 900), drafts: drafts);

    expect(find.byKey(const Key('creation-hub-agent')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-cast')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-murder')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-tool-preview3d')), findsOneWidget);
    expect(
      find.byKey(const Key('creation-hub-tool-characters')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('creation-hub-scene-marketing')), findsOneWidget);

    Future<void> expectSurface(Key entry, Key surface) async {
      await tester.tap(find.byKey(entry));
      await tester.pump();
      expect(find.byKey(surface), findsOneWidget);
      expect(find.byKey(const Key('desktop-workbench-shell')), findsNothing);
      await tester.tap(find.byKey(const Key('shell-surface-back')));
      await tester.pump();
      expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
    }

    await expectSurface(
      const Key('creation-hub-agent'),
      const Key('shell-agent-surface'),
    );
    await expectSurface(
      const Key('creation-hub-cast'),
      const Key('shell-cast-surface'),
    );
    await expectSurface(
      const Key('creation-hub-murder'),
      const Key('shell-murder-surface'),
    );
    await expectSurface(
      const Key('creation-hub-tool-characters'),
      const Key('shell-characters-surface'),
    );
    await expectSurface(
      const Key('creation-hub-tool-preview3d'),
      const Key('shell-preview3d-surface'),
    );
    await expectSurface(
      const Key('creation-hub-ai-script'),
      const Key('shell-scene-surface'),
    );
    await expectSurface(
      const Key('creation-hub-scene-story'),
      const Key('shell-scene-surface'),
    );
  });

  testWidgets('scenes start expanded and can collapse', (tester) async {
    final drafts = CreationDraftsController();
    addTearDown(drafts.dispose);
    expect(drafts.scenesExpanded, isTrue);
    await _pump(tester, size: const Size(1400, 900), drafts: drafts);
    expect(find.byKey(const Key('creation-hub-scene-display')), findsOneWidget);
    await tester.tap(find.byKey(const Key('creation-hub-scenes-toggle')));
    await tester.pump();
    expect(find.byKey(const Key('creation-hub-scene-display')), findsNothing);
  });

  testWidgets('compact layout keeps new entries visible with 48px targets', (
    tester,
  ) async {
    final drafts = CreationDraftsController();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(390, 844),
      kind: StudioPlatformUxKind.mobileCompact,
      drafts: drafts,
    );
    expect(find.byKey(const Key('creation-hub-bottom-nav')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-agent')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-cast')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-scenes-scroll')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-tool-characters')), findsOneWidget);

    final agent = tester.getSize(find.byKey(const Key('creation-hub-agent')));
    expect(agent.height, greaterThanOrEqualTo(minTouchLogicalPx));

    await tester.ensureVisible(find.byKey(const Key('creation-hub-tool-characters')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('creation-hub-tool-characters')));
    await tester.pump();
    expect(find.byKey(const Key('shell-characters-surface')), findsOneWidget);
    expect(find.byKey(const Key('desktop-workbench-shell')), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('characters-open-voice-clone')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('characters-open-voice-clone')));
    await tester.pump();
    expect(find.byKey(const Key('shell-voice-clone-surface')), findsOneWidget);
    expect(find.byKey(const Key('voice-unavailable-chip')), findsOneWidget);
  });

  testWidgets('characters voice clone follows consent → capture → generate', (
    tester,
  ) async {
    final drafts = CreationDraftsController();
    addTearDown(drafts.dispose);
    await _pump(tester, size: const Size(1400, 900), drafts: drafts);
    await tester.tap(find.byKey(const Key('creation-hub-tool-characters')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('characters-open-voice-clone')));
    await tester.pump();

    expect(find.byKey(const Key('voice-quality-chip')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('voice-generate'))).onPressed, isNull);

    await tester.tap(find.byKey(const Key('voice-consent-switch')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('voice-capture')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('voice-generate')));
    await tester.pump();
    expect(find.byKey(const Key('voice-status')), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-revoke')));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('voice-generate'))).onPressed,
      isNull,
    );
  });

  testWidgets('agent confirm is required before opening workbench', (
    tester,
  ) async {
    final drafts = CreationDraftsController();
    addTearDown(drafts.dispose);
    await _pump(tester, size: const Size(1400, 900), drafts: drafts);
    await tester.tap(find.byKey(const Key('creation-hub-agent')));
    await tester.pump();

    expect(
      tester.widget<FilledButton>(
        find.byKey(const Key('shell-agent-to-workbench')),
      ).onPressed,
      isNull,
    );

    await tester.enterText(find.byKey(const Key('agent-input')), '加一条字幕');
    await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('shell-agent-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('shell-agent-to-workbench')));
    await tester.pump();
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  });
}
