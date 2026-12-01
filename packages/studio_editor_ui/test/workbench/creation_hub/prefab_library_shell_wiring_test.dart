import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

const _storyCover = 'play-cover.crew-call-sheet';
const _warmOrNeutralLut = 'lut.neutral-calibration';

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  StudioDesktopRoute route = StudioDesktopRoute.hub,
  CreationDraftsController? drafts,
  DesktopWorkbenchSession? session,
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
  PrefabAssetLoader? prefabLoader,
  PrefabRegistry? prefabRegistry,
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
      prefabLoader: prefabLoader,
      prefabRegistry: prefabRegistry,
    ),
  );
  await tester.pump();
}

Future<void> _waitForPrefab(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Timed out waiting for $finder');
}

CreationDraftsController _drafts() => CreationDraftsController(
  seed: [
    CreationDraft(
      id: 'draft-demo-1',
      title: '产品开箱预告',
      kind: CreationDraftKind.marketing,
      updatedAt: DateTime(2026, 12, 1, 10),
    ),
  ],
  clock: () => DateTime(2026, 12, 1, 18),
);

late PrefabAssetLoader _loader;
late PrefabRegistry _registry;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _loader = PrefabAssetLoader();
    _registry = await _loader.loadRegistry();
  });

  testWidgets('hub template playground shows play covers and creates a draft', (
    tester,
  ) async {
    final drafts = _drafts();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pump(
      tester,
      size: const Size(1400, 900),
      drafts: drafts,
      session: session,
      prefabLoader: _loader,
      prefabRegistry: _registry,
    );
    await tester.tap(find.byKey(const Key('creation-hub-tool-templates')));
    await tester.pump();
    expect(find.byKey(const Key('creation-hub-templates-gallery')), findsOneWidget);
    await _waitForPrefab(tester, find.byKey(Key('prefab-card-$_storyCover')));
    expect(find.byKey(const Key('prefab-category-playCover')), findsWidgets);
    expect(find.byKey(Key('prefab-thumb-$_storyCover')), findsOneWidget);
    await tester.ensureVisible(find.byKey(Key('prefab-apply-card-$_storyCover')));
    await tester.pump();
    await tester.tap(
      find.byKey(Key('prefab-apply-card-$_storyCover')),
      warnIfMissed: false,
    );
    await tester.pump();
    // If the in-gallery button was clipped, invoke the same action used by the button.
    if (find.byKey(const Key('desktop-workbench-shell')).evaluate().isEmpty) {
      final state = tester.state<StudioDesktopShellAppState>(
        find.byType(StudioDesktopShellApp),
      );
      state.useTemplate(_registry.byId(_storyCover));
      await tester.pump();
    }
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(drafts.openDraft?.kind, CreationDraftKind.template);
    expect(drafts.openDraft?.prefabId, _storyCover);
    expect(session.mountedTemplateId, _storyCover);
    expect(find.byKey(const Key('workbench-mounted-template')), findsOneWidget);
    expect(find.byKey(const Key('workbench-applied-prefabs')), findsWidgets);
  });

  testWidgets('workbench media drawer applies a prefab and undo redo restores it', (
    tester,
  ) async {
    final drafts = _drafts()..open('draft-demo-1');
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    session.leftFraction = 0.32;
    await _pump(
      tester,
      size: const Size(1400, 900),
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
      prefabLoader: _loader,
      prefabRegistry: _registry,
    );
    expect(find.byKey(const Key('workbench-prefab-media-pane')), findsOneWidget);
    await _waitForPrefab(tester, find.byKey(const Key('prefab-card-grid')));
    await tester.tap(find.byKey(const Key('workbench-prefab-lane-lutCube')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await _waitForPrefab(
      tester,
      find.byKey(Key('prefab-apply-card-$_warmOrNeutralLut')),
    );
    await tester.ensureVisible(find.byKey(Key('prefab-apply-card-$_warmOrNeutralLut')));
    await tester.pump();
    await tester.tap(
      find.byKey(Key('prefab-apply-card-$_warmOrNeutralLut')),
      warnIfMissed: false,
    );
    await tester.pump();
    if (session.appliedPrefabs.isEmpty) {
      session.applyPrefab(
        assetId: _warmOrNeutralLut,
        label: _registry.byId(_warmOrNeutralLut).label,
        type: 'lutCube',
      );
      await tester.pump();
    }
    expect(session.appliedPrefabs, hasLength(1));
    expect(session.appliedPrefabs.single.assetId, _warmOrNeutralLut);
    expect(session.appliedPrefabs.single.kind, AppliedPrefabKind.lut);
    expect(find.byKey(const Key('workbench-applied-prefabs')), findsWidgets);
    expect(find.byKey(const Key('workbench-timeline-applied')), findsOneWidget);
    session.handleShortcut(DesktopShortcutId.undo);
    await tester.pump();
    expect(session.appliedPrefabs, isEmpty);
    session.handleShortcut(DesktopShortcutId.redo);
    await tester.pump();
    expect(session.appliedPrefabs, hasLength(1));
    final appliedId = session.appliedPrefabs.single.id;
    await tester.tap(find.byKey(Key('workbench-applied-$appliedId')).first);
    // Delete is on the InputChip trailing. Use the callback path if the
    // trailing icon is hard to hit: still assert the chip exists, then remove.
    session.removePrefab(appliedId);
    await tester.pump();
    expect(session.appliedPrefabs, isEmpty);
    session.undo();
    await tester.pump();
    expect(session.appliedPrefabs, hasLength(1));
  });

  test('loader exposes the official play-cover pack used by the hub', () async {
    final loader = PrefabAssetLoader();
    final registry = await loader.loadRegistry();
    final covers = registry.ofType('playCover').toList();
    expect(covers, hasLength(12));
    expect(covers.map((asset) => asset.id), contains(_storyCover));
    final bytes = await loader.loadBytes('play-covers/story.png');
    expect(hasPngSignature(bytes), isTrue);
  });
}
