import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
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
  StudioPlatformUxKind? kind,
  DesktopInteractionPlatform? interaction,
  StudioDesktopRoute route = StudioDesktopRoute.hub,
  CreationDraftsController? drafts,
  DesktopWorkbenchSession? session,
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
      initialRoute: route,
      initialWidth: size.width,
      drafts: drafts,
      session: session,
    ),
  );
  await tester.pump();
}

CreationDraftsController _drafts() {
  final controller = CreationDraftsController(
    seed: [
      CreationDraft(
        id: 'draft-demo-1',
        title: '产品开箱预告',
        kind: CreationDraftKind.marketing,
        updatedAt: DateTime(2026, 12, 1, 10),
      ),
    ],
    clock: () => DateTime(2026, 12, 1, 17),
  );
  return controller;
}

void main() {
  testWidgets('hub renders the three creation layers and not settings panels', (
    tester,
  ) async {
    final drafts = _drafts();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      drafts: drafts,
    );
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-honesty-badge')), findsOneWidget);
    expect(find.text('code-layer creation hub / desktop shell'), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-start')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-image-edit')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-ai-script')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-tool-captions')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-tool-audio')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-tool-erase')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-tool-hdr')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-tool-templates')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-drafts')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-draft-draft-demo-1')), findsOneWidget);
    expect(find.text('开始创作（视频剪辑）'), findsOneWidget);
    // Settings / diagnostics / compliance / AI execution must not be tiled.
    expect(find.byKey(const Key('model-pack-manager-panel')), findsNothing);
    expect(find.byKey(const Key('hw-codec-diagnostics-panel')), findsNothing);
    expect(find.byKey(const Key('subscription-paywall-panel')), findsNothing);
    expect(find.byKey(const Key('cloud-jobs-quota-panel')), findsNothing);
    expect(find.byKey(const Key('locale-accessibility-panel')), findsNothing);
    expect(find.byKey(const Key('release-compliance-panel')), findsNothing);
    expect(find.byKey(const Key('ai-workbench-action-panel')), findsNothing);
    expect(find.byKey(const Key('preview-3d-panel')), findsNothing);
    expect(find.byKey(const Key('settings-capability-center')), findsNothing);
    expect(find.byKey(const Key('creation-hub-bottom-nav')), findsNothing);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsNothing);
  });

  testWidgets('scene wizards are expanded by default and open scene workflow', (
    tester,
  ) async {
    final drafts = _drafts();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      drafts: drafts,
    );
    expect(find.byKey(const Key('creation-hub-scene-marketing')), findsOneWidget);
    await tester.tap(find.byKey(const Key('creation-hub-scenes-toggle')));
    await tester.pump();
    expect(find.byKey(const Key('creation-hub-scene-marketing')), findsNothing);
    await tester.tap(find.byKey(const Key('creation-hub-scenes-toggle')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('creation-hub-scene-marketing')));
    await tester.pump();
    expect(find.byKey(const Key('shell-scene-surface')), findsOneWidget);
    expect(find.byKey(const Key('desktop-workbench-shell')), findsNothing);
    expect(drafts.openDraft?.kind, CreationDraftKind.marketing);
  });

  testWidgets('starting creation and a mid-layer tool open the workbench drawer', (
    tester,
  ) async {
    final drafts = _drafts();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      drafts: drafts,
    );
    await tester.tap(find.byKey(const Key('creation-hub-start')));
    await tester.pump();
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(find.byKey(const Key('workbench-back-to-hub')), findsOneWidget);
    await tester.tap(find.byKey(const Key('workbench-back-to-hub')));
    await tester.pump();
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);

    await tester.tap(find.byKey(const Key('creation-hub-tool-audio')));
    await tester.pump();
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-drawer-tab-audioLoudness')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('audio-loudness-limiter-panel')), findsOneWidget);
  });

  testWidgets('settings center opens a settings panel that is absent from the hub', (
    tester,
  ) async {
    final drafts = _drafts();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      drafts: drafts,
    );
    await tester.tap(find.byKey(const Key('creation-hub-nav-settings')));
    await tester.pump();
    expect(find.byKey(const Key('settings-capability-center')), findsOneWidget);
    expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);
    expect(find.byKey(const Key('settings-local-drafts')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-entry-hwCodec')));
    await tester.pump();
    expect(find.byKey(const Key('hw-codec-diagnostics-panel')), findsOneWidget);
  });

  testWidgets('draft search, context menu rename/duplicate/delete, and double-tap', (
    tester,
  ) async {
    final drafts = _drafts();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      drafts: drafts,
    );
    await tester.enterText(find.byKey(const Key('creation-hub-search')), '周末');
    await tester.pump();
    expect(find.byKey(const Key('creation-hub-draft-draft-demo-1')), findsNothing);
    await tester.enterText(find.byKey(const Key('creation-hub-search')), '');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('creation-hub-draft-menu-draft-demo-1')));
    await tester.tap(find.byKey(const Key('creation-hub-draft-menu-draft-demo-1')));
    await tester.pumpAndSettle();
    expect(find.text('打开'), findsOneWidget);
    expect(find.byKey(const Key('draft-menu-delete')), findsOneWidget);
    await tester.tap(find.byKey(const Key('draft-menu-duplicate')));
    await tester.pumpAndSettle();
    expect(drafts.drafts, hasLength(2));
    final copy = drafts.drafts.firstWhere((d) => d.id != 'draft-demo-1');
    drafts.rename(copy.id, '新的标题');
    await tester.pump();
    expect(drafts.drafts.any((d) => d.title == '新的标题'), isTrue);
    drafts.delete('draft-demo-1');
    await tester.pump();
    expect(drafts.drafts.any((d) => d.id == 'draft-demo-1'), isFalse);
    await tester.ensureVisible(find.byKey(Key('creation-hub-draft-menu-${copy.id}')));
    await tester.tap(find.byKey(Key('creation-hub-draft-menu-${copy.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('draft-menu-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  });

  testWidgets('web desktop shows IndexedDB banner and handoff, not bottom nav', (
    tester,
  ) async {
    final drafts = _drafts();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.webDesktop,
      interaction: DesktopInteractionPlatform.webMacOS,
      drafts: drafts,
    );
    expect(find.byKey(const Key('creation-hub-web-banner')), findsOneWidget);
    expect(find.text('浏览器草稿（IndexedDB）'), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-handoff')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-bottom-nav')), findsNothing);
  });

  testWidgets('macOS workbench shows splitters and Command shortcut badges', (
    tester,
  ) async {
    final drafts = _drafts()..open('draft-demo-1');
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.macOSDesktop,
      interaction: DesktopInteractionPlatform.macOS,
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
    );
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(find.byKey(const Key('workbench-splitter-left')), findsOneWidget);
    expect(find.textContaining('⌘'), findsWidgets);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsNothing);
  });

  testWidgets('Linux workbench shows splitters and Control shortcut badges', (
    tester,
  ) async {
    final drafts = _drafts()..open('draft-demo-1');
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      interaction: DesktopInteractionPlatform.linux,
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
    );
    expect(find.textContaining('Ctrl'), findsWidgets);
    expect(find.byKey(const Key('workbench-splitter-left')), findsOneWidget);
  });

  testWidgets('mobile compact uses a bottom bar and hides splitters', (
    tester,
  ) async {
    final drafts = _drafts();
    addTearDown(drafts.dispose);
    await _pump(
      tester,
      size: const Size(400, 800),
      kind: StudioPlatformUxKind.mobileCompact,
      drafts: drafts,
    );
    expect(find.byKey(const Key('creation-hub-bottom-nav')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-start')), findsOneWidget);
    expect(find.byKey(const Key('workbench-splitter-left')), findsNothing);
  });

  testWidgets('three desktop widths and a compact width do not overflow', (
    tester,
  ) async {
    for (final size in const [
      Size(1400, 900),
      Size(1100, 800),
      Size(800, 720),
      Size(400, 800),
    ]) {
      final drafts = _drafts()..open('draft-demo-1');
      FlutterErrorDetails? details;
      final previous = FlutterError.onError;
      FlutterError.onError = (d) => details = d;
      await _pump(
        tester,
        size: size,
        kind: size.width < 720
            ? StudioPlatformUxKind.mobileCompact
            : StudioPlatformUxKind.linuxDesktop,
        route: StudioDesktopRoute.workbench,
        drafts: drafts,
      );
      FlutterError.onError = previous;
      expect(details, isNull, reason: 'overflow at $size');
      expect(tester.takeException(), isNull, reason: 'exception at $size');
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('shortcuts play, undo, and are blocked inside a TextField', (
    tester,
  ) async {
    final drafts = _drafts()..open('draft-demo-1');
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      interaction: DesktopInteractionPlatform.linux,
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
    );
    await tester.tap(find.byKey(const Key('workbench-play')));
    await tester.pump();
    expect(session.isPlaying, isTrue);
    session.handleShortcut(DesktopShortcutId.playPause);
    await tester.pump();
    expect(session.isPlaying, isFalse);

    session.scrubTo(2000000);
    session.selectClip('clip-v1');
    session.splitAtPlayhead();
    expect(session.canUndo, isTrue);
    session.handleShortcut(DesktopShortcutId.undo);
    await tester.pump();
    expect(session.canUndo, isFalse);

    await tester.tap(find.byKey(const Key('workbench-title')));
    await tester.pump();
    expect(find.byKey(const Key('workbench-title-field')), findsOneWidget);
    const router = DesktopKeyRouter();
    expect(
      router.resolve(
        key: LogicalKeyboardKey.space,
        platform: DesktopInteractionPlatform.linux,
        textFieldFocused: true,
      ),
      isNull,
    );
    expect(session.isPlaying, isFalse);
  });

  testWidgets('ruler scrub, splitter drag, and wheel zoom', (tester) async {
    final drafts = _drafts()..open('draft-demo-1');
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      interaction: DesktopInteractionPlatform.linux,
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
    );
    final ruler = tester.getCenter(find.byKey(const Key('workbench-ruler')));
    await tester.tapAt(ruler);
    await tester.pump();
    expect(session.playheadUs, greaterThan(0));

    expect(find.byKey(const Key('workbench-splitter-left')), findsOneWidget);
    session.setLeftFraction(0.30);
    await tester.pump();
    expect(session.leftFraction, closeTo(0.30, 0.001));
    session.resetLayout();
    await tester.pump();
    expect(session.leftFraction, defaultLeftFraction);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    final zoomBefore = session.zoom;
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byKey(const Key('workbench-ruler'))),
        scrollDelta: const Offset(0, -80),
      ),
    );
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(session.zoom, greaterThan(zoomBefore));
  });

  testWidgets('clip context menu can mute a selected clip', (tester) async {
    final drafts = _drafts()..open('draft-demo-1');
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      kind: StudioPlatformUxKind.linuxDesktop,
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
    );
    final clip = find.byKey(const Key('workbench-clip-clip-v1'));
    await tester.tap(clip, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('静音'));
    await tester.pumpAndSettle();
    expect(session.clips.firstWhere((c) => c.id == 'clip-v1').muted, isTrue);
  });
}
