import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/keyframe_curve_mini_graph.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group('UI Batch 46: EditingBayTokens convergence & smart captions right rail', () {
    testWidgets(
      'T1: smartCaptions right rail replaces placeholder with inline ProfessionalInspector and >=48dp close',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        final drafts = CreationDraftsController();
        addTearDown(session.dispose);
        addTearDown(drafts.dispose);
        session.rightRail = WorkbenchRightRailKind.smartCaptions;
        final profile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.linuxDesktop,
        );
        final controllers = ShellPanelControllers();

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: EditingBayTheme(
              child: Scaffold(
                body: DesktopWorkbenchShell(
                session: session,
                drafts: drafts,
                profile: profile,
                controllers: controllers,
                onBackToHub: () {},
                onOpenSettings: () {},
              ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('shell-smart-captions-rail')), findsOneWidget);
        expect(find.text('字幕条目面占位；不映射 qaErase。'), findsNothing);
        expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
        expect(find.byKey(const Key('pro-caption-export-srt')), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);

        final closeBtn = find.byKey(const Key('shell-smart-captions-rail-close'));
        expect(closeBtn, findsOneWidget);
        final closeSize = tester.getSize(closeBtn);
        expect(closeSize.width, greaterThanOrEqualTo(48));
        expect(closeSize.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: smartCaptions right rail passes through captionDeliveryDiagnostics when provided',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        final drafts = CreationDraftsController();
        addTearDown(session.dispose);
        addTearDown(drafts.dispose);
        session.rightRail = WorkbenchRightRailKind.smartCaptions;
        final profile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.linuxDesktop,
        );
        final controllers = ShellPanelControllers(
          captionDeliveryDiagnostics: const CaptionDeliveryDiagnosticsData(
            readinessLabel: 'Batch46 实时字幕诊断',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: EditingBayTheme(
              child: Scaffold(
                body: DesktopWorkbenchShell(
                session: session,
                drafts: drafts,
                profile: profile,
                controllers: controllers,
                onBackToHub: () {},
                onOpenSettings: () {},
              ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('shell-smart-captions-rail')), findsOneWidget);
        expect(
          find.byKey(const Key('caption-delivery-diagnostics-dock')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'T3: EditorLocaleA11yController.themeOr preserves EditingBayTokens dark default and high-contrast toggle',
      () {
        final a11y = EditorLocaleA11yController();
        addTearDown(a11y.dispose);
        final base = EditingBayTokens.themeData();

        final normal = a11y.themeOr(base);
        expect(normal.brightness, Brightness.dark);
        expect(
          normal.scaffoldBackgroundColor,
          const Color(EditingBayTokens.canvas),
        );

        a11y.setHighContrast(true);
        final hc = a11y.themeOr(base);
        expect(hc.colorScheme.primary, const Color(0xFF000000));
      },
    );

    testWidgets(
      'T4: KeyframeCurveMiniGraph renders cleanly at 390x844 under EditingBayTheme with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: EditingBayTheme(
              child: Scaffold(
                body: Center(
                  child: KeyframeCurveMiniGraph(
                    marks: const [],
                    channel: AdmittedKeyframeChannel.opacity,
                    playheadSeconds: 0.5,
                    startSeconds: 0,
                    endSeconds: 2,
                    currentValue: 1,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(KeyframeCurveMiniGraph), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
