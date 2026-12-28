import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_web/web_sidecars.dart';

void main() {
  test('injectable web collab/play sidecars round-trip like localStorage',
      () async {
    final values = <String, String>{};
    final collab = WebCollabLedgerStore(
      prefix: 'test.collab.ledger',
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    final play = WebPlaySessionStore(
      prefix: 'test.play.session',
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    final log = SyncEventLog()
      ..append(
        kind: SyncEventKind.proposalAvailable,
        refs: {'proposalId': 'pw1'},
      );
    final snap = CollabLedgerSnapshot(
      namespace: '["studio","local","web"]',
      projectId: 'draft-web-1',
      proposals: {
        'pw1': {
          'proposal': {'proposalId': 'pw1'},
          'lifecycle': 'pending',
        },
      },
      audit: const [],
      syncLog: log,
      persisted: true,
    );
    await collab.write(snap);
    final loaded = await collab.read(snap.namespace, snap.projectId);
    expect(loaded?.proposals['pw1'], isNotNull);
    expect(loaded?.syncLog.events, isNotEmpty);

    await play.write('crew-1', {'kind': 'crew', 'turn': 2});
    final session = await play.read('crew-1');
    expect(session?['kind'], 'crew');
    expect(session?['turn'], 2);
  });

  group('T4: WebLocalStorageWorkspaceLayoutStoragePort & Web shell refresh recovery', () {
    test('uses default key studio.workspaceLayouts.v1 and webLocalStorage mode', () {
      final values = <String, String>{};
      final port = WebLocalStorageWorkspaceLayoutStoragePort(
        getItem: (k) => values[k],
        setItem: (k, v) => values[k] = v,
      );
      expect(port.key, kWebWorkspaceLayoutsStorageKey);
      expect(port.key, 'studio.workspaceLayouts.v1');
      expect(port.storageMode, WorkspaceLayoutStorageMode.webLocalStorage);
      expect(port.readRawJson(), isNull);

      port.writeRawJson('{"schemaVersion":1,"lastActiveLayoutId":"edit","layouts":[]}');
      expect(values['studio.workspaceLayouts.v1'], isNotNull);
      expect(port.readRawJson(), values['studio.workspaceLayouts.v1']);
    });

    test('getItem/setItem StateError degrades cleanly without crashing', () {
      final readFail = WorkspaceLayoutController(
        storage: WebLocalStorageWorkspaceLayoutStoragePort(
          getItem: (_) => throw StateError('SecurityError'),
          setItem: (_, _) {},
        ),
      );
      addTearDown(readFail.dispose);
      expect(readFail.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
      expect(
        readFail.statusMessage,
        '读取本机布局配置失败，已回退默认 Edit 布局',
      );

      final writeFail = WorkspaceLayoutController(
        storage: WebLocalStorageWorkspaceLayoutStoragePort(
          getItem: (_) => null,
          setItem: (_, _) => throw StateError('QuotaExceededError'),
        ),
      );
      addTearDown(writeFail.dispose);
      expect(writeFail.saveCurrentLayout('受限布局'), isTrue);
      expect(writeFail.activeLayout.name, '受限布局');
      expect(
        writeFail.statusMessage,
        '写入本机布局配置失败，当前改动仅在本次会话内生效',
      );
    });

    testWidgets(
      'StudioDesktopShellApp(pairingIsWeb: true) persists and restores named layout across refresh',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final values = <String, String>{};
        WebLocalStorageWorkspaceLayoutStoragePort makePort() =>
            WebLocalStorageWorkspaceLayoutStoragePort(
              getItem: (k) => values[k],
              setItem: (k, v) => values[k] = v,
            );

        DesktopWorkbenchSession? session1;
        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            pairingIsWeb: true,
            kindOverride: StudioPlatformUxKind.webDesktop,
            workspaceLayoutStorage: makePort(),
            onWorkbenchSessionBound: (s) => session1 = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(session1, isNotNull);

        session1!.leftFraction = 0.29;
        session1!.rightFraction = 0.34;
        await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
        await tester.pumpAndSettle();
        expect(find.textContaining('localStorage'), findsWidgets);
        expect(find.textContaining('studio.workspaceLayouts.v1'), findsOneWidget);

        await tester.tap(find.byKey(const Key('workbench-layout-toggle-left')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('workbench-layout-name-input')),
          'Web剪辑席',
        );
        await tester.tap(find.byKey(const Key('workbench-layout-save')));
        await tester.pumpAndSettle();

        expect(values[kWebWorkspaceLayoutsStorageKey], contains('Web剪辑席'));

        // Simulate browser refresh: unmount & mount fresh StudioDesktopShellApp.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        DesktopWorkbenchSession? session2;
        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            pairingIsWeb: true,
            kindOverride: StudioPlatformUxKind.webDesktop,
            workspaceLayoutStorage: makePort(),
            onWorkbenchSessionBound: (s) => session2 = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(session2, isNotNull);
        expect(session2!.leftCollapsed, isTrue);
        expect(session2!.leftFraction, closeTo(0.29, 0.01));
        expect(session2!.rightFraction, closeTo(0.34, 0.01));

        await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Web剪辑席'), findsWidgets);
        expect(find.textContaining('studio.workspaceLayouts.v1'), findsOneWidget);
      },
    );
  });
}
