import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_drafts_storage.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/mounted_cast_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

void main() {
  String snapshot(DesktopWorkbenchSession s) => jsonEncode(s.toProjectJson());
  for (final name in [
    'split',
    'lift',
    'extract',
    'duplicate',
    'rate',
    'insert',
    'overwrite',
    'trim',
  ]) {
    test(
      '$name is strictly reversible, including IDs, rates and source offsets',
      () {
        final s = DesktopWorkbenchSession();
        s.selectClip('clip-v1');
        s.scrubTo(2000000);
        final before = snapshot(s);
        switch (name) {
          case 'split':
            s.splitAtPlayhead();
          case 'lift':
            s.deleteSelected();
          case 'extract':
            s.extractSelected();
          case 'duplicate':
            s.duplicateSelected();
          case 'rate':
            s.rateStretchSelected(0.5);
          case 'insert':
            s.insertClip();
          case 'overwrite':
            s.insertClip(overwrite: true);
          case 'trim':
            s.trimSelected(leftDeltaUs: frameDurationUs);
        }
        final after = snapshot(s);
        expect(after, isNot(before));
        s.undo();
        expect(snapshot(s), before);
        s.redo();
        expect(snapshot(s), after);
        final restored = DesktopWorkbenchSession();
        expect(restored.restoreProjectJson(s.toProjectJson()), isTrue);
        expect(snapshot(restored), after);
        s.dispose();
        restored.dispose();
      },
    );
  }
  test('rate ripple preserves source span and subsequent clip gap', () {
    final s = DesktopWorkbenchSession()..selectClip('clip-v1');
    s.rateStretchSelected(0.5);
    expect(s.clips.first.durationUs, 8000000);
    expect(s.clips[1].startUs, 9000000);
    expect(s.clips[2].durationUs, 8000000); // other track unchanged
    s.dispose();
  });
  test('cast/scenes/props lanes and pose history cover the new library', () {
    expect(
      hubPrefabLanes,
      containsAll([
        PrefabCatalogLane.looks,
        PrefabCatalogLane.scenes,
        PrefabCatalogLane.props,
      ]),
    );
    expect(
      workbenchPrefabLanes,
      containsAll([
        PrefabCatalogLane.looks,
        PrefabCatalogLane.scenes,
        PrefabCatalogLane.props,
      ]),
    );
    final s = DesktopWorkbenchSession();
    for (final row in [
      ('look.mystery-detective.left', 'characterLookView'),
      ('play-scene.vintage-study', 'playScene'),
      ('play-prop.magnifier', 'playProp'),
    ]) {
      s.applyPrefab(assetId: row.$1, label: row.$1, type: row.$2);
    }
    expect(s.appliedPrefabs.first.view, 'left');
    final before = snapshot(s);
    s.setCharacterPose('applied-1', view: 'back', expression: 'smile');
    expect(s.appliedPrefabs.first.expression, 'smile');
    s.undo();
    expect(snapshot(s), before);
    s.redo();
    expect(s.appliedPrefabs.first.view, 'back');
    s.dispose();
  });
  test(
    'versioned codec, corruption fallback, memory restart and ID continuity',
    () async {
      final s = DesktopWorkbenchSession()..insertClip();
      final drafts = CreationDraftsController(seed: []);
      final d = drafts.create(title: '持久草稿');
      drafts.saveProject(d.id, s.toProjectJson());
      final storage = InMemoryDraftsStorage();
      final json = CreationDraftsCodec.encode(drafts.drafts);
      await storage.write(json);
      final result = CreationDraftsCodec.decode(await storage.read());
      expect(result.warning, isNull);
      expect(CreationDraftsCodec.encode(result.drafts), json);
      final restarted = CreationDraftsController(seed: [])
        ..restore(result.drafts);
      expect(restarted.create().id, isNot(d.id));
      expect(CreationDraftsCodec.decode('{broken').warning, isNotNull);
      expect(CreationDraftsCodec.decode('{"schema":999}').drafts, isEmpty);
      s.dispose();
      drafts.dispose();
      restarted.dispose();
    },
  );
  testWidgets('mounted inspector changes pose through widgets and undo', (
    tester,
  ) async {
    final s = DesktopWorkbenchSession()
      ..applyPrefab(
        assetId: 'look.mystery-detective',
        label: '侦探',
        type: 'characterLook',
      );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: ListenableBuilder(
          listenable: s,
          builder: (_, _) =>
              Scaffold(body: MountedCastPanel(session: s, controls: true)),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('cast-view-applied-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('back').last);
    await tester.pumpAndSettle();
    expect(s.appliedPrefabs.single.view, 'back');
    s.undo();
    await tester.pumpAndSettle();
    expect(s.appliedPrefabs.single.view, 'front');
    await tester.pumpWidget(const SizedBox());
    s.dispose();
  });
  testWidgets(
    'shell restart restores saved project without cross-draft leakage',
    (tester) async {
      final storage = InMemoryDraftsStorage();
      final key = GlobalKey<StudioDesktopShellAppState>();
      await tester.pumpWidget(
        StudioDesktopShellApp(key: key, storage: storage),
      );
      await tester.pumpAndSettle();
      final state = key.currentState!;
      final d = state.drafts.create(title: '重启测试');
      state.openWorkbench(d);
      state.session.applyPrefab(
        assetId: 'play-prop.magnifier',
        label: '放大镜',
        type: 'playProp',
      );
      state.session.insertClip(label: '持久片段');
      await state.flushSave();
      await tester.pumpAndSettle();
      expect(storage.value, contains('持久片段'));
      await tester.pumpWidget(const SizedBox());
      final key2 = GlobalKey<StudioDesktopShellAppState>();
      await tester.pumpWidget(
        StudioDesktopShellApp(key: key2, storage: storage),
      );
      await tester.pumpAndSettle();
      final state2 = key2.currentState!;
      state2.openWorkbench(
        state2.drafts.drafts.firstWhere((v) => v.id == d.id),
      );
      await tester.pumpAndSettle();
      expect(state2.session.clips.any((c) => c.label == '持久片段'), isTrue);
      expect(
        state2.session.appliedPrefabs.single.assetId,
        'play-prop.magnifier',
      );
      final fresh = state2.drafts.create();
      state2.openWorkbench(fresh);
      await tester.pumpAndSettle();
      expect(state2.session.appliedPrefabs, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
