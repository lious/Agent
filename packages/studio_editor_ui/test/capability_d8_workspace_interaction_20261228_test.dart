// D8-r3 targeted tests: P-030 (Named Workspace Layouts), P-031 (Trackpad &
// Touch Pinch-Zoom Gesture), P-032 (Cross-Platform Professional Capability
// Negotiation Table), and T4 Responsive Layouts (1280x800, 390x844, 844x390).
//
// Honest boundary: simulated pointer/scale events and widget layout sizes
// verify logic and layout only; they do NOT claim macOS trackpad, iOS,
// Android, or VoiceOver/TalkBack real-device qualification.

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart'
    show
        InMemoryWorkspaceLayoutStoragePort,
        WorkbenchWorkspacePreset,
        WorkspaceLayoutController,
        WorkspaceLayoutStorageMode,
        WorkspaceLayoutStoragePort,
        kWebWorkspaceLayoutsStorageKey,
        kWorkspaceLayoutsSchemaVersion;
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrapShell({
  required DesktopWorkbenchSession session,
  required CreationDraftsController drafts,
  required StudioPlatformUxProfile profile,
  required ShellPanelControllers controllers,
  WorkspaceLayoutStoragePort? workspaceLayoutStorage,
  WorkspaceLayoutController? workspaceLayouts,
  double? widthOverride,
}) {
  return MaterialApp(
    home: EditingBayTheme(
      child: Scaffold(
        body: DesktopWorkbenchShell(
          session: session,
          drafts: drafts,
          profile: profile,
          controllers: controllers,
          onBackToHub: () {},
          onOpenSettings: () => session.openSettings(StudioFeatureEntry.hwCodec),
          widthOverride: widthOverride,
          workspaceLayoutStorage: workspaceLayoutStorage,
          workspaceLayouts: workspaceLayouts,
        ),
      ),
    ),
  );
}

void main() {
  group('T1 (P-030): Named workspace layouts save/select/delete/restore', () {
    testWidgets(
      'T1a: save multiple named layouts, switch, inline overwrite confirm, delete custom, forbid deleting 5 built-in presets',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final storage = InMemoryWorkspaceLayoutStoragePort(
          storageMode: WorkspaceLayoutStorageMode.nativeConfigFile,
        );
        final layouts = WorkspaceLayoutController(storage: storage);
        addTearDown(layouts.dispose);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final drafts = CreationDraftsController();
        addTearDown(drafts.dispose);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);
        final profile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.linuxDesktop,
        );

        await tester.pumpWidget(
          _wrapShell(
            session: session,
            drafts: drafts,
            profile: profile,
            controllers: controllers,
            workspaceLayouts: layouts,
          ),
        );
        await tester.pumpAndSettle();

        // Open inline layout bar (zero modal dialogs).
        await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('workbench-layout-inline-bar')), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        // Built-in 5 presets cannot be deleted.
        for (final preset in WorkbenchWorkspacePreset.values) {
          expect(layouts.deleteLayout(preset.id), isFalse);
        }
        final deleteBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('workbench-layout-delete')),
        );
        expect(deleteBtn.onPressed, isNull);

        // Adjust widths & collapse state and save first custom layout.
        layouts.updateLiveGeometry(
          leftRailWidth: 340,
          rightInspectorWidth: 380,
          leftCollapsed: false,
          rightCollapsed: true,
          basePreset: WorkbenchWorkspacePreset.color,
        );
        session.setLeftFraction(340 / 1280);
        session.setRightFraction(380 / 1280);
        await tester.enterText(
          find.byKey(const Key('workbench-layout-name-input')),
          '调色宽屏',
        );
        await tester.tap(find.byKey(const Key('workbench-layout-save')));
        await tester.pumpAndSettle();
        expect(layouts.customLayouts.length, 1);
        expect(layouts.activeLayout.name, '调色宽屏');
        expect(layouts.activeLayout.leftRailWidth, closeTo(340, 0.001));
        expect(layouts.activeLayout.rightInspectorWidth, closeTo(380, 0.001));
        expect(layouts.activeLayout.rightCollapsed, isTrue);

        // Save second custom layout.
        layouts.updateLiveGeometry(
          leftRailWidth: 220,
          rightInspectorWidth: 260,
          leftCollapsed: true,
          rightCollapsed: false,
          basePreset: WorkbenchWorkspacePreset.captions,
        );
        session.setLeftFraction(220 / 1280);
        session.setRightFraction(260 / 1280);
        await tester.enterText(
          find.byKey(const Key('workbench-layout-name-input')),
          '字幕精简',
        );
        await tester.tap(find.byKey(const Key('workbench-layout-save')));
        await tester.pumpAndSettle();
        expect(layouts.customLayouts.length, 2);
        expect(layouts.activeLayout.name, '字幕精简');

        // Duplicate name shows inline overwrite prompt without modal dialog.
        await tester.enterText(
          find.byKey(const Key('workbench-layout-name-input')),
          '调色宽屏',
        );
        await tester.tap(find.byKey(const Key('workbench-layout-save')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('workbench-layout-overwrite-prompt')), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        await tester.tap(find.byKey(const Key('workbench-layout-overwrite-confirm')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('workbench-layout-overwrite-prompt')), findsNothing);
        expect(layouts.customLayouts.length, 2);
        expect(layouts.activeLayout.name, '调色宽屏');
        expect(layouts.activeLayout.leftCollapsed, isTrue);

        // Delete active custom layout -> falls back to edit preset.
        await tester.tap(find.byKey(const Key('workbench-layout-delete')));
        await tester.pumpAndSettle();
        expect(layouts.customLayouts.length, 1);
        expect(layouts.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
      },
    );

    testWidgets(
      'T1b: reopen & project switch restore local lastActiveLayoutId pane widths and collapse states',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final sharedLocalStorage = InMemoryWorkspaceLayoutStoragePort(
          storageMode: WorkspaceLayoutStorageMode.nativeConfigFile,
        );
        final first = WorkspaceLayoutController(storage: sharedLocalStorage);
        first.updateLiveGeometry(
          leftRailWidth: 360,
          rightInspectorWidth: 300,
          leftCollapsed: true,
          rightCollapsed: false,
          basePreset: WorkbenchWorkspacePreset.color,
        );
        expect(first.saveCurrentLayout('双栏精剪'), isTrue);
        final savedId = first.activeLayoutId;
        first.dispose();

        // Simulate reopen with a brand-new controller & shell reading local storage.
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final drafts = CreationDraftsController();
        addTearDown(drafts.dispose);
        final d1 = drafts.create(title: '工程 A');
        final d2 = drafts.create(title: '工程 B');
        drafts.open(d1.id);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);
        final profile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.linuxDesktop,
        );

        final reopened = WorkspaceLayoutController(storage: sharedLocalStorage);
        addTearDown(reopened.dispose);
        expect(reopened.activeLayoutId, savedId);
        expect(reopened.leftRailWidth, 360);
        expect(reopened.rightInspectorWidth, 300);
        expect(reopened.leftCollapsed, isTrue);
        expect(reopened.rightCollapsed, isFalse);

        await tester.pumpWidget(
          _wrapShell(
            session: session,
            drafts: drafts,
            profile: profile,
            controllers: controllers,
            workspaceLayouts: reopened,
          ),
        );
        await tester.pumpAndSettle();
        // Left pane is collapsed on reopen.
        expect(find.byKey(const Key('workbench-left-pane')), findsNothing);
        expect(find.byKey(const Key('workbench-right-pane')), findsOneWidget);

        // Switch to another project: workspace layout must NOT be reset.
        drafts.open(d2.id);
        await tester.pumpAndSettle();
        expect(reopened.activeLayoutId, savedId);
        expect(reopened.leftCollapsed, isTrue);
        expect(reopened.leftRailWidth, 360);
        expect(find.byKey(const Key('workbench-left-pane')), findsNothing);
      },
    );

    test(
      'T1c: corrupt JSON, incompatible schema, deleted lastActiveLayoutId, null storage, and Web localStorage notices',
      () {
        // Corrupt JSON -> fallback to edit preset with warning.
        final corruptStore = InMemoryWorkspaceLayoutStoragePort(
          initialJson: '{not valid json',
        );
        final c1 = WorkspaceLayoutController(storage: corruptStore);
        expect(c1.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
        expect(c1.statusMessage, isNotNull);
        c1.dispose();

        // Incompatible schemaVersion -> fallback to edit preset with warning.
        final badSchemaStore = InMemoryWorkspaceLayoutStoragePort(
          initialJson:
              '{"schemaVersion":99,"lastActiveLayoutId":"custom-x","layouts":[]}',
        );
        final c2 = WorkspaceLayoutController(storage: badSchemaStore);
        expect(c2.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
        expect(c2.statusMessage, contains('$kWorkspaceLayoutsSchemaVersion'));
        c2.dispose();

        // Deleted/missing lastActiveLayoutId -> fallback to edit preset with warning.
        final missingIdStore = InMemoryWorkspaceLayoutStoragePort(
          initialJson:
              '{"schemaVersion":1,"lastActiveLayoutId":"deleted-id","layouts":[]}',
        );
        final c3 = WorkspaceLayoutController(storage: missingIdStore);
        expect(c3.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
        expect(c3.statusMessage, isNotNull);
        c3.dispose();

        // Null storage -> memoryOnly with exact honest notice.
        final c4 = WorkspaceLayoutController();
        expect(c4.storageMode, WorkspaceLayoutStorageMode.memoryOnly);
        expect(c4.storageNotice, '未配置本机布局存储，重开后不保留');
        c4.dispose();

        // Web localStorage notice.
        final webStore = InMemoryWorkspaceLayoutStoragePort(
          storageMode: WorkspaceLayoutStorageMode.webLocalStorage,
        );
        final c5 = WorkspaceLayoutController(storage: webStore);
        expect(c5.storageNotice, contains(kWebWorkspaceLayoutsStorageKey));
        expect(c5.storageNotice, contains('不跨设备同步'));
        c5.dispose();
      },
    );

    test(
      'T1d: opening the same project across devices never overwrites local layout preferences',
      () {
        final desktopStore = InMemoryWorkspaceLayoutStoragePort(
          storageMode: WorkspaceLayoutStorageMode.nativeConfigFile,
        );
        final webStore = InMemoryWorkspaceLayoutStoragePort(
          storageMode: WorkspaceLayoutStorageMode.webLocalStorage,
        );
        final desktopLayouts = WorkspaceLayoutController(storage: desktopStore);
        final webLayouts = WorkspaceLayoutController(storage: webStore);

        desktopLayouts.updateLiveGeometry(leftRailWidth: 420, rightInspectorWidth: 410);
        desktopLayouts.saveCurrentLayout('桌面宽屏');

        webLayouts.updateLiveGeometry(leftRailWidth: 200, rightInspectorWidth: 220);
        webLayouts.saveCurrentLayout('Web 紧凑');

        // Both devices open the same project id 'proj-shared-1'.
        desktopLayouts.onProjectSwitched('proj-shared-1');
        webLayouts.onProjectSwitched('proj-shared-1');

        expect(desktopLayouts.activeLayout.name, '桌面宽屏');
        expect(desktopLayouts.leftRailWidth, 420);
        expect(webLayouts.activeLayout.name, 'Web 紧凑');
        expect(webLayouts.leftRailWidth, 200);

        desktopLayouts.dispose();
        webLayouts.dispose();
      },
    );
  });

  group('T2 (P-031): Timeline pinch-zoom gesture, priority & non-gesture alternatives', () {
    testWidgets(
      'T2a: simulated two-finger pinch zooms s.zoom anchored at midpoint time (simulated events only)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final coordinator = TimelineTouchGestureCoordinator();
        addTearDown(coordinator.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: Scaffold(
                body: SizedBox(
                  width: 1020,
                  height: 360,
                  child: ProTimelineEditor(
                    session: session,
                    touchGestureCoordinator: coordinator,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final surface = find.byKey(const Key('pro-timeline-pinch-surface'));
        expect(surface, findsOneWidget);
        final box = tester.getRect(surface);
        const headerWidth = 220.0;
        final canvasWidth = box.width - headerWidth;
        final durationSec = session.timelineDurationUs / 1e6;
        final initialPps = canvasWidth / durationSec * session.zoom;

        // Place two fingers centered at canvasX = 300px (global x = box.left + 220 + 300).
        const anchorCanvasX = 300.0;
        final anchorTimeBefore = (anchorCanvasX + session.scrollOffset) / initialPps;
        final midX = box.left + headerWidth + anchorCanvasX;
        final y = box.top + 40;

        final g1 = await tester.startGesture(Offset(midX - 50, y), pointer: 10);
        final g2 = await tester.startGesture(Offset(midX + 50, y), pointer: 11);
        await tester.pump();
        expect(coordinator.state, TimelineTouchGestureState.pinchZooming);

        // Spread fingers from distance 100 -> 200 (2.0x zoom).
        await g1.moveTo(Offset(midX - 100, y));
        await g2.moveTo(Offset(midX + 100, y));
        await tester.pump();

        expect(session.zoom, closeTo(2.0, 0.05));
        final newPps = canvasWidth / durationSec * session.zoom;
        final anchorTimeAfter = (anchorCanvasX + session.scrollOffset) / newPps;
        expect(anchorTimeAfter, closeTo(anchorTimeBefore, 0.05));

        await g1.up();
        await g2.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'T2b: pinch-zoom preempts in-progress single-finger clip drag without committing move',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final initialStartUs = session.clips.first.startUs;
        final firstClipId = session.clips.first.id;

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: Scaffold(
                body: SizedBox(
                  width: 1020,
                  height: 360,
                  child: ProTimelineEditor(session: session),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final clipFinder = find.byKey(Key('workbench-clip-$firstClipId'));
        expect(clipFinder, findsOneWidget);
        final clipCenter = tester.getCenter(clipFinder);

        // Start single-finger drag on clip.
        final g1 = await tester.startGesture(clipCenter, pointer: 21);
        await g1.moveBy(const Offset(24, 0));
        await tester.pump();

        // Second finger lands on canvas -> pinch preempts drag.
        final g2 = await tester.startGesture(
          clipCenter + const Offset(120, 0),
          pointer: 22,
        );
        await g2.moveBy(const Offset(80, 0));
        await tester.pump();

        await g1.up();
        await g2.up();
        await tester.pumpAndSettle();

        expect(session.zoom, greaterThan(1.0));
        final clipAfter = session.clips.firstWhere((c) => c.id == firstClipId);
        expect(clipAfter.startUs, initialStartUs);
      },
    );

    testWidgets(
      'T2c: PointerScaleEvent, zoomTimeline shortcuts, and primary-modifier scroll wheel remain functional',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: Scaffold(
                body: SizedBox(
                  width: 1020,
                  height: 360,
                  child: ProTimelineEditor(session: session),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Simulated macOS trackpad PointerScaleEvent.
        final surface = find.byKey(const Key('pro-timeline-pinch-surface'));
        final center = tester.getCenter(surface);
        tester.binding.handlePointerEvent(
          PointerScaleEvent(position: center, scale: 1.5),
        );
        await tester.pump();
        expect(session.zoom, closeTo(1.5, 0.05));

        // Keyboard shortcut zoomTimeline (zoomIn / zoomOut / zoomFit).
        session.handleShortcut(DesktopShortcutId.zoomFit);
        expect(session.zoom, 1.0);
        session.handleShortcut(DesktopShortcutId.zoomIn);
        expect(session.zoom, closeTo(1.25, 0.001));
        session.handleShortcut(DesktopShortcutId.zoomOut);
        expect(session.zoom, closeTo(1.0, 0.001));

        // Desktop primary modifier + scroll wheel -> DesktopPointerIntent.zoomTimeline.
        final intent = const DesktopPointerRouter().resolveScroll(
          primaryModifier: true,
          shift: false,
        );
        expect(intent, DesktopPointerIntent.zoomTimeline);
        session.handlePointerScroll(intent: intent, delta: -120);
        expect(session.zoom, greaterThan(1.0));
      },
    );
  });

  group('T3 (P-032): Cross-platform professional capability negotiation table', () {
    testWidgets(
      'T3a: SettingsCapabilityCenter lists all 5 platforms separately and highlights current platform',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controllers = ShellPanelControllers();
        addTearDown(controllers.dispose);
        final linuxProfile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.linuxDesktop,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: SettingsCapabilityCenter(
                profile: linuxProfile,
                controllers: controllers,
                professional: session.professional,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pro-capability-negotiation-table')), findsOneWidget);
        for (final kind in StudioPlatformUxKind.values) {
          expect(find.byKey(Key('capability-platform-row-${kind.name}')), findsOneWidget);
        }
        expect(
          find.byKey(const Key('capability-platform-current-linuxDesktop')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('capability-platform-current-webDesktop')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T3b: Web platform shows filmstrip/waveform/proxy/PCM/ASR/translation/localEncode unavailable with real reasons',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final webProfile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.webDesktop,
        );

        final rows = buildProfessionalCapabilityNegotiationRows(
          profile: webProfile,
          professional: session.professional,
        );
        expect(rows.length, StudioPlatformUxKind.values.length);
        final webRow = rows.firstWhere(
          (r) => r.kind == StudioPlatformUxKind.webDesktop,
        );
        expect(webRow.isCurrentPlatform, isTrue);

        for (final id in const [
          'filmstrip',
          'waveform',
          'proxy',
          'pcm',
          'asr',
          'translation',
          'localEncode',
        ]) {
          final item = webRow.items.firstWhere((i) => i.id == id);
          expect(item.status, ProfessionalCapabilityStatus.unavailable, reason: id);
          expect(item.reason, isNotEmpty, reason: id);
        }
        final interchange = webRow.items.firstWhere((i) => i.id == 'interchange');
        expect(interchange.status, ProfessionalCapabilityStatus.available);

        // macOS and Windows remain honestly unverified.
        for (final kind in const [
          StudioPlatformUxKind.macOSDesktop,
          StudioPlatformUxKind.windowsDesktop,
        ]) {
          final row = rows.firstWhere((r) => r.kind == kind);
          expect(
            row.items.every((i) => i.status == ProfessionalCapabilityStatus.unverified),
            isTrue,
          );
        }
      },
    );
  });

  group('T4 (Layout): 1280x800, 390x844, 844x390 zero overflow & zero modals', () {
    for (final spec in const [
      (label: '1280x800', size: Size(1280, 800), kind: StudioPlatformUxKind.linuxDesktop),
      (label: '390x844', size: Size(390, 844), kind: StudioPlatformUxKind.mobileCompact),
      (label: '844x390', size: Size(844, 390), kind: StudioPlatformUxKind.mobileCompact),
    ]) {
      testWidgets(
        'T4 (${spec.label}): DesktopWorkbenchShell with inline layout bar + SettingsCapabilityCenter zero overflow, zero dialogs',
        (tester) async {
          tester.view.physicalSize = spec.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final drafts = CreationDraftsController();
          addTearDown(drafts.dispose);
          final controllers = ShellPanelControllers();
          addTearDown(controllers.dispose);
          final profile = StudioPlatformUxProfile.forKind(spec.kind);

          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          try {
            await tester.pumpWidget(
              _wrapShell(
                session: session,
                drafts: drafts,
                profile: profile,
                controllers: controllers,
                widthOverride: spec.size.width,
              ),
            );
            await tester.pumpAndSettle();

            // Toggle inline layout bar open and check zero overflow & zero dialogs.
            await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('workbench-layout-inline-bar')), findsOneWidget);
            expect(find.byType(Dialog), findsNothing);
            expect(find.byType(AlertDialog), findsNothing);

            // Open in-page SettingsCapabilityCenter, select capability table, verify zero overflow & zero dialogs.
            await tester.tap(find.byKey(const Key('workbench-settings')));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('pro-capability-negotiation')));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('pro-capability-negotiation-table')), findsOneWidget);
            expect(find.byType(Dialog), findsNothing);
            expect(find.byType(AlertDialog), findsNothing);
          } finally {
            FlutterError.onError = prevOnError;
          }
          expect(
            errors,
            isEmpty,
            reason:
                'Expected zero FlutterError / RenderFlex overflow at ${spec.label}, got: ${errors.map((e) => e.exceptionAsString()).join(" | ")}',
          );
        },
      );
    }
  });

  testWidgets('T1e: save current layout captures session widths without dragging', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final layouts = WorkspaceLayoutController();
    final session = DesktopWorkbenchSession();
    final drafts = CreationDraftsController();
    final controllers = ShellPanelControllers();
    addTearDown(layouts.dispose);
    addTearDown(session.dispose);
    addTearDown(drafts.dispose);
    addTearDown(controllers.dispose);
    session.leftFraction = 0.30;
    session.rightFraction = 0.30;
    await tester.pumpWidget(_wrapShell(
      session: session,
      drafts: drafts,
      profile: StudioPlatformUxProfile.forKind(StudioPlatformUxKind.linuxDesktop),
      controllers: controllers,
      workspaceLayouts: layouts,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('workbench-layout-name-input')), '当前宽度');
    await tester.tap(find.byKey(const Key('workbench-layout-save')));
    await tester.pumpAndSettle();
    expect(layouts.activeLayout.leftRailWidth, closeTo(480, 0.001));
    expect(layouts.activeLayout.rightInspectorWidth, closeTo(480, 0.001));
  });
  _registerD8PersistenceTests();
}

final class _ThrowingWorkspaceLayoutStoragePort
    implements WorkspaceLayoutStoragePort {
  _ThrowingWorkspaceLayoutStoragePort({
    this.throwOnRead = false,
    this.throwOnWrite = false,
  });

  @override
  WorkspaceLayoutStorageMode get storageMode =>
      WorkspaceLayoutStorageMode.nativeConfigFile;
  final bool throwOnRead;
  final bool throwOnWrite;
  String? raw;

  @override
  String? readRawJson() {
    if (throwOnRead) {
      throw StateError('simulated layout read failure');
    }
    return raw;
  }

  @override
  void writeRawJson(String jsonText) {
    if (throwOnWrite) {
      throw StateError('simulated layout write failure');
    }
    raw = jsonText;
  }
}

void _registerD8PersistenceTests() {
  group('D8 Persistence T1 & T5: Controller I/O fallback & shell passthrough', () {
    test('T1: readRawJson exception falls back to edit preset with honest status', () {
      final port = _ThrowingWorkspaceLayoutStoragePort(throwOnRead: true);
      final controller = WorkspaceLayoutController(storage: port);
      addTearDown(controller.dispose);

      expect(controller.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
      expect(controller.customLayouts, isEmpty);
      expect(
        controller.statusMessage,
        '读取本机布局配置失败，已回退默认 Edit 布局',
      );
    });

    test('T1: writeRawJson exception preserves in-memory state and overwrites status', () {
      final port = _ThrowingWorkspaceLayoutStoragePort(throwOnWrite: true);
      final controller = WorkspaceLayoutController(storage: port);
      addTearDown(controller.dispose);

      final saved = controller.saveCurrentLayout('离线剪辑');
      expect(saved, isTrue);
      expect(controller.customLayouts.map((e) => e.name), contains('离线剪辑'));
      expect(controller.activeLayout.name, '离线剪辑');
      expect(
        controller.statusMessage,
        '写入本机布局配置失败，当前改动仅在本次会话内生效',
      );

      controller.resetToDefaultLayout();
      expect(controller.activeLayoutId, WorkbenchWorkspacePreset.edit.id);
      expect(
        controller.statusMessage,
        '写入本机布局配置失败，当前改动仅在本次会话内生效',
      );
    });

    testWidgets(
      'T1/T3/T5: StudioDesktopShellApp passes workspaceLayoutStorage through, restores across route switch & restart, and isolates Undo/project revision',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final storage = InMemoryWorkspaceLayoutStoragePort(
          storageMode: WorkspaceLayoutStorageMode.nativeConfigFile,
        );
        final shellKey1 = GlobalKey<StudioDesktopShellAppState>();
        DesktopWorkbenchSession? session1;

        await tester.pumpWidget(
          StudioDesktopShellApp(
            key: shellKey1,
            initialRoute: StudioDesktopRoute.workbench,
            kindOverride: StudioPlatformUxKind.linuxDesktop,
            workspaceLayoutStorage: storage,
            onWorkbenchSessionBound: (s) => session1 = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(session1, isNotNull);

        final initialSaveCount = session1!.saveCount;
        final initialUndoDepth = session1!.undoDepth;
        expect(session1!.canUndo, isFalse);

        // Adjust widths & collapse left rail, then save named layout.
        session1!.leftFraction = 0.28;
        session1!.rightFraction = 0.31;
        await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('workbench-layout-storage-notice')),
          findsOneWidget,
        );
        expect(find.textContaining('workspace_layouts.json'), findsOneWidget);

        await tester.tap(find.byKey(const Key('workbench-layout-toggle-left')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('workbench-layout-name-input')),
          '剪辑专席',
        );
        await tester.tap(find.byKey(const Key('workbench-layout-save')));
        await tester.pumpAndSettle();

        expect(storage.readRawJson(), isNotNull);
        expect(storage.readRawJson(), contains('剪辑专席'));

        // T5: layout operations do not enter timeline Undo/Redo or dirty project.
        expect(session1!.canUndo, isFalse);
        expect(session1!.undoDepth, initialUndoDepth);
        expect(session1!.saveCount, initialSaveCount);

        // Switch draft: local layout stays active.
        final secondDraft = shellKey1.currentState!.drafts.create(title: '第二个工程');
        await shellKey1.currentState!.openWorkbench(secondDraft);
        await tester.pumpAndSettle();
        expect(session1!.leftCollapsed, isTrue);

        // Route round-trip: workbench -> hub -> workbench restores saved layout.
        await tester.tap(find.byKey(const Key('workbench-back-to-hub')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('workbench-layout-toggle')), findsNothing);

        await shellKey1.currentState!.openWorkbench(secondDraft);
        await tester.pumpAndSettle();
        expect(session1!.leftCollapsed, isTrue);
        expect(session1!.leftFraction, closeTo(0.28, 0.01));
        expect(session1!.rightFraction, closeTo(0.31, 0.01));

        // Simulate full app restart with a brand new StudioDesktopShellApp.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        DesktopWorkbenchSession? session2;
        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            kindOverride: StudioPlatformUxKind.linuxDesktop,
            workspaceLayoutStorage: storage,
            onWorkbenchSessionBound: (s) => session2 = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(session2, isNotNull);
        expect(session2!.leftCollapsed, isTrue);
        expect(session2!.leftFraction, closeTo(0.28, 0.01));
        expect(session2!.rightFraction, closeTo(0.31, 0.01));

        await tester.tap(find.byKey(const Key('workbench-layout-toggle')));
        await tester.pumpAndSettle();
        expect(find.textContaining('剪辑专席'), findsWidgets);
        expect(find.textContaining('workspace_layouts.json'), findsOneWidget);

        // Reset & delete also do not enter timeline Undo/Redo.
        await tester.tap(find.byKey(const Key('workbench-layout-reset')));
        await tester.pumpAndSettle();
        expect(session2!.canUndo, isFalse);
        expect(session2!.undoDepth, 0);
      },
    );
  });
}
