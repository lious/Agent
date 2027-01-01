import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_hub.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

final _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

Widget _wrap({
  required Widget child,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
  Size viewport = const Size(1280, 1400),
}) {
  Widget inner = MediaQuery(
    data: MediaQueryData(size: viewport),
    child: Scaffold(body: child),
  );
  if (localeStore != null) {
    final base = inner;
    inner = WorkbenchLocaleHost(
      store: localeStore,
      builder: (context) => base,
    );
  }
  if (themeController != null) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) => MaterialApp(
        theme: themeController.themeData,
        themeAnimationDuration: Duration.zero,
        home: inner,
      ),
    );
  }
  return MaterialApp(home: EditingBayTheme(child: inner));
}

void main() {
  group(
    'Slice M68: Desktop Shell / Model Pack / Dispatch Dock / Panel Host / Creation Hub 5-Locale + RTL',
    () {
      testWidgets(
        'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 1400);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final catalog = EditorModelCatalogController();
          await tester.pumpWidget(
            _wrap(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    ModelPackManagerPanel(controller: catalog),
                    const CrossDeviceDispatchDiagnosticsDock(
                      sessionId: 'm68-s1',
                      localRole: ComputeSessionRole.standalone,
                      connectedPeerCount: 0,
                      initiallyExpanded: true,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 120));

          expect(find.byKey(const Key('model-pack-manager-panel')), findsOneWidget);
          expect(find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey), findsOneWidget);
          await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
          await tester.pump(const Duration(milliseconds: 120));
          expect(find.text('未安装 · 手动剪辑可用'), findsOneWidget);
          expect(find.text('复制目录摘要'), findsOneWidget);
        },
      );

      testWidgets(
        'T2: 5-locale bidirectional hot switch updates ModelPack, Dock & PanelHost with zero CJK in en/es/ar',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 1600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final localeStore = WorkbenchLocaleStore(
            initial: StudioUiLocale.zhHans,
          );
          addTearDown(localeStore.dispose);

          final catalog = EditorModelCatalogController();
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final controllers = ShellPanelControllers(workbenchSession: session);
          addTearDown(controllers.dispose);

          await tester.pumpWidget(
            _wrap(
              localeStore: localeStore,
              viewport: const Size(1280, 1600),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    ModelPackManagerPanel(controller: catalog),
                    const CrossDeviceDispatchDiagnosticsDock(
                      sessionId: 'm68-s2',
                      localRole: ComputeSessionRole.standalone,
                      connectedPeerCount: 0,
                      initiallyExpanded: true,
                    ),
                    controllers.buildPanel(StudioFeatureEntry.devicePairing),
                  ],
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 120));
          await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
          await tester.pump(const Duration(milliseconds: 120));

          expect(find.text('复制目录摘要'), findsOneWidget);
          expect(find.text('同会话跨端算力与工程打包交接（X2）'), findsOneWidget);

          for (final loc in <StudioUiLocale>[
            StudioUiLocale.en,
            StudioUiLocale.ja,
            StudioUiLocale.es,
            StudioUiLocale.ar,
            StudioUiLocale.zhHans,
          ]) {
            localeStore.selectLocale(loc);
            await tester.pump(const Duration(milliseconds: 120));

            if (loc == StudioUiLocale.en ||
                loc == StudioUiLocale.es ||
                loc == StudioUiLocale.ar) {
              expect(find.text('未安装 · 手动剪辑可用'), findsNothing);
              expect(find.text('复制目录摘要'), findsNothing);
              expect(find.text('同会话跨端算力与工程打包交接（X2）'), findsNothing);
              expect(
                find.text(CrossDeviceDispatchDiagnosticsDock.honestyLocks.first),
                findsNothing,
              );
            }
            if (loc == StudioUiLocale.zhHans) {
              expect(find.text('未安装 · 手动剪辑可用'), findsOneWidget);
              expect(find.text('复制目录摘要'), findsOneWidget);
              expect(find.text('同会话跨端算力与工程打包交接（X2）'), findsOneWidget);
            }
          }
        },
      );

      testWidgets(
        'T3: Arabic RTL flips outer directionality while all 5 permanent pure-technical LTR guards stay LTR',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 2200);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final localeStore = WorkbenchLocaleStore(
            initial: StudioUiLocale.ar,
          );
          addTearDown(localeStore.dispose);

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final drafts = CreationDraftsController();
          addTearDown(drafts.dispose);
          final controllers = ShellPanelControllers(workbenchSession: session);
          addTearDown(controllers.dispose);
          final catalog = EditorModelCatalogController();
          final profile = StudioPlatformUxProfile.resolve(targetPlatform: TargetPlatform.linux, isWeb: false, width: 1280);

          await tester.pumpWidget(
            _wrap(
              localeStore: localeStore,
              viewport: const Size(1280, 2200),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 480,
                      child: DesktopWorkbenchShell(
                        session: session,
                        drafts: drafts,
                        controllers: controllers,
                        profile: profile,
                        onBackToHub: () {},
                        onOpenSettings: () {},
                      ),
                    ),
                    ModelPackManagerPanel(controller: catalog),
                    const CrossDeviceDispatchDiagnosticsDock(
                      sessionId: 'm68-s3',
                      localRole: ComputeSessionRole.standalone,
                      connectedPeerCount: 0,
                      initiallyExpanded: true,
                    ),
                    controllers.buildPanel(StudioFeatureEntry.devicePairing),
                    SizedBox(
                      height: 360,
                      child: CreationHubScreen(
                        drafts: drafts,
                        profile: profile,
                        localeStore: localeStore,
                        onOpenDraft: (_) {},
                        onHubAction: (_) {},
                        onOpenSettings: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 120));

          expect(
            Directionality.of(
              tester.element(find.byKey(const Key('model-pack-manager-panel'))),
            ),
            TextDirection.rtl,
          );

          final arModelPackTitle = find.text(
            'حزم النماذج وجاهزية قدرات الذكاء الاصطناعي المحلي',
          );
          expect(arModelPackTitle, findsOneWidget);
          expect(
            Directionality.of(tester.element(arModelPackTitle)),
            TextDirection.rtl,
          );

          const guardExpected = <String, String>{
            'm68_desktop_workbench_shell_technical_ltr': 'STUDIO:SHELL',
            'm68_model_pack_manager_technical_ltr': 'LOCAL_ONLY',
            'm68_dispatch_diagnostics_dock_technical_ltr': 'RTC:FALSE',
            'm68_shell_panel_host_technical_ltr': 'HOST:X2',
            'm68_creation_hub_technical_ltr': 'HUB:STUDIO',
          };
          for (final entry in guardExpected.entries) {
            final finder = find.byKey(Key(entry.key));
            expect(finder, findsWidgets, reason: 'Missing LTR guard ${entry.key}');
            final dir = tester.widget<Directionality>(finder.first);
            expect(dir.textDirection, TextDirection.ltr);
            final textFinder = find.descendant(
              of: finder.first,
              matching: find.byType(Text),
            );
            expect(
              textFinder,
              findsWidgets,
              reason: '${entry.key} must wrap real pure-technical Text',
            );
            final text = tester.widget<Text>(textFinder.first).data ?? '';
            expect(text.trim(), isNotEmpty);
            expect(
              text.contains(entry.value),
              isTrue,
              reason: '${entry.key} expected ${entry.value}, got $text',
            );
            expect(
              RegExp(r'[\u4e00-\u9fff]').hasMatch(text),
              isFalse,
              reason: '${entry.key} must contain zero CJK',
            );
          }
        },
      );

      testWidgets(
        'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
        (tester) async {
          final localeStore = WorkbenchLocaleStore(
            initial: StudioUiLocale.ar,
          );
          addTearDown(localeStore.dispose);

          for (final skin in const <EditingBaySkinMode>[
            EditingBaySkinMode.lightStudio,
            EditingBaySkinMode.highContrastLight,
          ]) {
            final themeCtrl = EditingBayThemeController(initial: EditingBayThemePreferences(skinMode: skin));
            addTearDown(themeCtrl.dispose);

            for (final sz in const <Size>[
              Size(1280, 800),
              Size(390, 844),
              Size(844, 390),
            ]) {
              tester.view.physicalSize = sz;
              tester.view.devicePixelRatio = 1.0;

              final catalog = EditorModelCatalogController();
              await tester.pumpWidget(
                _wrap(
                  localeStore: localeStore,
                  themeController: themeCtrl,
                  viewport: sz,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        ModelPackManagerPanel(controller: catalog),
                        const CrossDeviceDispatchDiagnosticsDock(
                          sessionId: 'm68-s4',
                          localRole: ComputeSessionRole.standalone,
                          connectedPeerCount: 0,
                          initiallyExpanded: false,
                        ),
                      ],
                    ),
                  ),
                ),
              );
              await tester.pump(const Duration(milliseconds: 120));
              expect(tester.takeException(), isNull);
            }
          }
          tester.view.reset();
        },
      );

      test(
        'T5: zero non-comment hardcoded Chinese remains in all 5 M68 target source files',
        () {
          const targets = <String>[
            'lib/desktop_workbench_shell.dart',
            'lib/model_pack_manager.dart',
            'lib/cross_device_dispatch_diagnostics_dock.dart',
            'lib/shell_panel_host.dart',
            'lib/creation_hub.dart',
          ];
          for (final rel in targets) {
            final lines = File(rel).readAsLinesSync();
            final bad = <String>[];
            for (var i = 0; i < lines.length; i++) {
              final trimmed = lines[i].trimLeft();
              if (trimmed.startsWith('//')) continue;
              if (_cjkRegex.hasMatch(lines[i])) {
                bad.add('${i + 1}: $trimmed');
              }
            }
            expect(bad, isEmpty, reason: 'Hardcoded CJK in $rel: $bad');
          }
        },
      );

      test(
        'T6: Web-safe, commercial redlines & zero runtimeType.toString across all 6 M68 source files',
        () {
          const files = <String>[
            'lib/workbench_shell_modelpack_dock_host_hub_5panels_i18n.dart',
            'lib/desktop_workbench_shell.dart',
            'lib/model_pack_manager.dart',
            'lib/cross_device_dispatch_diagnostics_dock.dart',
            'lib/shell_panel_host.dart',
            'lib/creation_hub.dart',
          ];
          for (final rel in files) {
            final f = File(rel);
            expect(f.existsSync(), isTrue, reason: 'Missing $rel');
            final src = f.readAsStringSync();
            expect(src.contains("import 'dart:io'"), isFalse, reason: rel);
            expect(src.contains("import 'dart:ffi'"), isFalse, reason: rel);
            expect(src.contains("import 'dart:isolate'"), isFalse, reason: rel);
            expect(src.contains("import 'dart:html'"), isFalse, reason: rel);
            expect(
              src.contains("import 'package:flutter/material.dart'"),
              isFalse,
              reason: rel,
            );
            expect(
              src.contains('runtimeType.toString()'),
              isFalse,
              reason: rel,
            );
            if (rel ==
                'lib/workbench_shell_modelpack_dock_host_hub_5panels_i18n.dart') {
              expect(src.contains('Color(0x'), isFalse, reason: rel);
              expect(src.contains('showDialog('), isFalse, reason: rel);
              expect(src.contains('AlertDialog('), isFalse, reason: rel);
              expect(src.contains('showModalBottomSheet('), isFalse, reason: rel);
              expect(src.contains('DateTime.now'), isFalse, reason: rel);
              expect(src.contains('Timer.'), isFalse, reason: rel);
            }
          }
        },
      );
    },
  );
}
