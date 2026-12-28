import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/workspace_layouts_file_storage.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group('T2: resolveWorkspaceLayoutsFilePath cross-desktop priority', () {
    test('STUDIO_CONFIG_DIR overrides all platform env vars and trims trailing slashes', () {
      final resolved = resolveWorkspaceLayoutsFilePath(
        fallbackRoot: '/fallback',
        environment: {
          'STUDIO_CONFIG_DIR': '  /custom/cfg///  ',
          'XDG_CONFIG_HOME': '/xdg',
          'APPDATA': r'C:\AppData',
          'HOME': '/home/alice',
        },
        isWindows: true,
        isMacOS: false,
      );
      expect(resolved, '/custom/cfg/studio/workspace_layouts.json');

      final ignoredBlank = resolveWorkspaceLayoutsFilePath(
        fallbackRoot: '/fallback/',
        environment: {
          'STUDIO_CONFIG_DIR': '   ',
          'XDG_CONFIG_HOME': '/xdg/',
        },
        isWindows: false,
        isMacOS: false,
      );
      expect(ignoredBlank, '/xdg/studio/workspace_layouts.json');
    });

    test('Linux priority: XDG_CONFIG_HOME > HOME/.config > fallbackRoot', () {
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: '/fallback',
          environment: {'XDG_CONFIG_HOME': '/xdg/conf/', 'HOME': '/home/u'},
          isWindows: false,
          isMacOS: false,
        ),
        '/xdg/conf/studio/workspace_layouts.json',
      );
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: '/fallback',
          environment: {'HOME': '/home/u/'},
          isWindows: false,
          isMacOS: false,
        ),
        '/home/u/.config/studio/workspace_layouts.json',
      );
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: '/fallback/',
          environment: const {},
          isWindows: false,
          isMacOS: false,
        ),
        '/fallback/studio/workspace_layouts.json',
      );
    });

    test('macOS priority: HOME/Library/Application Support > fallbackRoot', () {
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: '/fallback',
          environment: {'HOME': '/Users/alice/'},
          isWindows: false,
          isMacOS: true,
        ),
        '/Users/alice/Library/Application Support/studio/workspace_layouts.json',
      );
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: '/fallback',
          environment: const {},
          isWindows: false,
          isMacOS: true,
        ),
        '/fallback/studio/workspace_layouts.json',
      );
    });

    test('Windows priority: APPDATA > USERPROFILE/AppData/Roaming > fallbackRoot', () {
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: r'C:\fallback',
          environment: {
            'APPDATA': r'C:\Users\Bob\AppData\Roaming\\',
            'USERPROFILE': r'C:\Users\Bob',
          },
          isWindows: true,
          isMacOS: false,
        ),
        r'C:\Users\Bob\AppData\Roaming/studio/workspace_layouts.json',
      );
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: r'C:\fallback',
          environment: {'USERPROFILE': r'C:\Users\Bob\'},
          isWindows: true,
          isMacOS: false,
        ),
        r'C:\Users\Bob/AppData/Roaming/studio/workspace_layouts.json',
      );
      expect(
        resolveWorkspaceLayoutsFilePath(
          fallbackRoot: r'C:\fallback\',
          environment: const {},
          isWindows: true,
          isMacOS: false,
        ),
        r'C:\fallback/studio/workspace_layouts.json',
      );
    });
  });

  group('T2: FileWorkspaceLayoutStoragePort atomic write, orphan cleanup, fallback', () {
    test('first read is null, write creates workspace_layouts.json with no .pending or .bak', () async {
      final dir = await Directory.systemTemp.createTemp('studio-layouts-t2-');
      addTearDown(() => dir.delete(recursive: true));

      final filePath = resolveWorkspaceLayoutsFilePath(
        fallbackRoot: dir.path,
        environment: {'STUDIO_CONFIG_DIR': dir.path},
      );
      final port = FileWorkspaceLayoutStoragePort(filePath);
      expect(port.storageMode, WorkspaceLayoutStorageMode.nativeConfigFile);
      expect(port.readRawJson(), isNull);

      const payload = '{"schemaVersion":1,"lastActiveLayoutId":"edit","layouts":[]}';
      port.writeRawJson(payload);
      expect(File(filePath).existsSync(), isTrue);
      expect(port.readRawJson(), payload);

      final siblings = File(filePath)
          .parent
          .listSync()
          .map((e) => e.uri.pathSegments.last)
          .toList();
      expect(siblings, equals([kNativeWorkspaceLayoutsFileName]));
      expect(siblings.any((n) => n.endsWith('.pending')), isFalse);
      expect(siblings.any((n) => n.endsWith('.bak')), isFalse);
    });

    test('cleans orphaned .studio-layouts-*.pending files on startup and pre-read', () async {
      final dir = await Directory.systemTemp.createTemp('studio-layouts-orphan-');
      addTearDown(() => dir.delete(recursive: true));

      final studioDir = Directory('${dir.path}/studio')..createSync(recursive: true);
      final orphan1 = File('${studioDir.path}/.studio-layouts-1000-aa.pending')
        ..writeAsStringSync('partial');
      final unrelated = File('${studioDir.path}/keep.txt')
        ..writeAsStringSync('ok');

      final port = FileWorkspaceLayoutStoragePort(
        '${studioDir.path}/$kNativeWorkspaceLayoutsFileName',
      );
      expect(orphan1.existsSync(), isFalse);
      expect(unrelated.existsSync(), isTrue);

      final orphan2 = File('${studioDir.path}/.studio-layouts-2000-bb.pending')
        ..writeAsStringSync('partial2');
      expect(port.readRawJson(), isNull);
      expect(orphan2.existsSync(), isFalse);
    });

    test('corrupt JSON falls back to edit preset via WorkspaceLayoutController', () async {
      final dir = await Directory.systemTemp.createTemp('studio-layouts-corrupt-');
      addTearDown(() => dir.delete(recursive: true));

      final filePath = resolveWorkspaceLayoutsFilePath(
        fallbackRoot: dir.path,
        environment: {'STUDIO_CONFIG_DIR': dir.path},
      );
      File(filePath)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{corrupt-json');

      final controller = WorkspaceLayoutController(
        storage: FileWorkspaceLayoutStoragePort(filePath),
      );
      addTearDown(controller.dispose);

      expect(controller.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
      expect(controller.customLayouts, isEmpty);
      expect(controller.statusMessage, isNotNull);
      expect(controller.statusMessage, contains('Edit'));
    });

    test('I/O failure on read/write is caught cleanly by WorkspaceLayoutController', () async {
      final dir = await Directory.systemTemp.createTemp('studio-layouts-ioerr-');
      final studioDir = Directory('${dir.path}/studio')..createSync(recursive: true);
      final filePath = '${studioDir.path}/$kNativeWorkspaceLayoutsFileName';
      File(filePath).writeAsStringSync('{}');
      addTearDown(() {
        if (!Platform.isWindows) {
          Process.runSync('chmod', ['755', studioDir.path]);
          if (File(filePath).existsSync()) {
            Process.runSync('chmod', ['644', filePath]);
          }
        }
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      if (!Platform.isWindows) {
        Process.runSync('chmod', ['000', filePath]);
        Process.runSync('chmod', ['555', studioDir.path]);
      }

      final controller = WorkspaceLayoutController(
        storage: FileWorkspaceLayoutStoragePort(filePath),
      );
      addTearDown(controller.dispose);

      expect(controller.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
      expect(
        controller.statusMessage,
        '读取本机布局配置失败，已回退默认 Edit 布局',
      );

      final ok = controller.saveCurrentLayout('受阻布局');
      expect(ok, isTrue);
      expect(controller.activeLayout.name, '受阻布局');
      expect(
        controller.statusMessage,
        '写入本机布局配置失败，当前改动仅在本次会话内生效',
      );
    });
  });

  testWidgets(
    'T3: Desktop StudioDesktopShellApp persists named layout to disk across hub round-trip and full restart',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dir = Directory.systemTemp.createTempSync('studio-layouts-e2e-');
      addTearDown(() { if (dir.existsSync()) dir.deleteSync(recursive: true); });

      final filePath = resolveWorkspaceLayoutsFilePath(
        fallbackRoot: dir.path,
        environment: {'STUDIO_CONFIG_DIR': dir.path},
      );

      final shellKey1 = GlobalKey<StudioDesktopShellAppState>();
      DesktopWorkbenchSession? session1;
      await tester.pumpWidget(
        StudioDesktopShellApp(
          key: shellKey1,
          initialRoute: StudioDesktopRoute.workbench,
          kindOverride: StudioPlatformUxKind.linuxDesktop,
          workspaceLayoutStorage: FileWorkspaceLayoutStoragePort(filePath),
          onWorkbenchSessionBound: (s) => session1 = s,
        ),
      );
      await tester.pumpAndSettle();
      expect(session1, isNotNull);

      session1!.leftFraction = 0.27;
      session1!.rightFraction = 0.33;
      await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
      await tester.pumpAndSettle();
      expect(find.textContaining('workspace_layouts.json'), findsOneWidget);

      await tester.tap(find.byKey(const Key('workbench-layout-toggle-left')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('workbench-layout-name-input')),
        '桌面调色布局',
      );
      await tester.tap(find.byKey(const Key('workbench-layout-save')));
      await tester.pumpAndSettle();

      expect(File(filePath).existsSync(), isTrue);
      expect(File(filePath).readAsStringSync(), contains('桌面调色布局'));

      // Route round-trip: workbench -> hub -> workbench
      final currentDraft = shellKey1.currentState!.drafts.drafts.first;
      await tester.tap(find.byKey(const Key('workbench-back-to-hub')));
      await tester.pumpAndSettle();
      await shellKey1.currentState!.openWorkbench(currentDraft);
      await tester.pumpAndSettle();
      expect(session1!.leftCollapsed, isTrue);
      expect(session1!.leftFraction, closeTo(0.27, 0.01));
      expect(session1!.rightFraction, closeTo(0.33, 0.01));

      // Destroy and mount a brand new StudioDesktopShellApp (simulate restart)
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      DesktopWorkbenchSession? session2;
      await tester.pumpWidget(
        StudioDesktopShellApp(
          initialRoute: StudioDesktopRoute.workbench,
          kindOverride: StudioPlatformUxKind.linuxDesktop,
          workspaceLayoutStorage: FileWorkspaceLayoutStoragePort(filePath),
          onWorkbenchSessionBound: (s) => session2 = s,
        ),
      );
      await tester.pumpAndSettle();
      expect(session2, isNotNull);
      expect(session2!.leftCollapsed, isTrue);
      expect(session2!.leftFraction, closeTo(0.27, 0.01));
      expect(session2!.rightFraction, closeTo(0.33, 0.01));

      await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
      await tester.pumpAndSettle();
      expect(find.textContaining('桌面调色布局'), findsWidgets);
      expect(find.textContaining('workspace_layouts.json'), findsOneWidget);
    },
  );
}
