import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

const String _i18nBase = String.fromEnvironment(
  'I18N_BASE',
  defaultValue: '8e2f496732153a0121efa4310aeafa833c18e951',
);

Future<void> _pumpApp(
  WidgetTester tester, {
  required Size size,
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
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
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: kind,
      initialRoute: route,
      initialWidth: size.width,
      drafts: drafts,
      session: session,
    ),
  );
  await tester.pump();
}

CreationDraftsController _emptyDrafts() => CreationDraftsController(
  seed: const [],
  clock: () => DateTime(2026, 12, 31, 12),
);

CreationDraftsController _seededDrafts() => CreationDraftsController(
  seed: [
    CreationDraft(
      id: 'draft-demo-1',
      title: '产品开箱预告',
      kind: CreationDraftKind.marketing,
      updatedAt: DateTime(2026, 12, 31, 10),
    ),
  ],
  clock: () => DateTime(2026, 12, 31, 12),
);

Future<void> _tapKey(WidgetTester tester, String keyName) async {
  final finder = find.byKey(Key(keyName));
  expect(finder, findsOneWidget, reason: 'Expected widget with Key($keyName)');
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _chooseLocale(
  WidgetTester tester,
  String toggleKey,
  String bcp47,
) async {
  await _tapKey(tester, toggleKey);
  await _tapKey(tester, 'workbench-language-option-$bcp47');
  expect(find.byType(Dialog), findsNothing);
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(BottomSheet), findsNothing);
}

Directory _findRepoRoot() {
  var dir = Directory.current.absolute;
  for (var i = 0; i < 8; i++) {
    if (Directory('${dir.path}/.git').existsSync() ||
        File('${dir.path}/.git').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  throw StateError('Could not locate git root from ${Directory.current.path}');
}

void main() {
  setUp(() {
    WorkbenchLocaleStore.shared.resetForTest();
  });

  tearDown(() {
    WorkbenchLocaleStore.shared.resetForTest();
  });

  testWidgets('T1: creation hub switches all 5 locales live', (tester) async {
    final drafts = _emptyDrafts();
    addTearDown(drafts.dispose);
    await _pumpApp(tester, size: const Size(1440, 900), drafts: drafts);

    const expected = <(String, String, String, String)>[
      ('en', 'Start creating (video editing)', 'Drafts', 'No drafts yet'),
      ('ja', '作成を開始（動画編集）', '下書き', '下書きはまだありません'),
      ('es', 'Empezar a crear (edición de vídeo)', 'Borradores', 'Aún no hay borradores'),
      ('ar', 'ابدأ الإنشاء (تحرير الفيديو)', 'المسودات', 'لا توجد مسودات بعد'),
      ('zh-Hans', '开始创作（视频剪辑）', '草稿', '草稿箱是空的'),
    ];

    for (final (code, startLabel, draftsLabel, emptyLabel) in expected) {
      await _chooseLocale(tester, 'creation-hub-language-toggle', code);
      expect(
        find.descendant(
          of: find.byKey(const Key('creation-hub-start')),
          matching: find.text(startLabel),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('creation-hub-nav-drafts')),
          matching: find.text(draftsLabel),
        ),
        findsOneWidget,
      );
      expect(find.text(emptyLabel), findsOneWidget);
    }

    final seeded = _seededDrafts();
    addTearDown(seeded.dispose);
    await _pumpApp(tester, size: const Size(1440, 900), drafts: seeded);
    await _chooseLocale(tester, 'creation-hub-language-toggle', 'es');
    await _tapKey(tester, 'creation-hub-nav-drafts');
    await tester.enterText(
      find.byKey(const Key('creation-hub-search')),
      'no-such-draft-xyz',
    );
    await tester.pump();
    expect(find.text('No hay borradores coincidentes'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('creation-hub-search')), '');
    await tester.pump();
    expect(find.text('产品开箱预告'), findsOneWidget);

    await _chooseLocale(tester, 'creation-hub-language-toggle', 'en');
    await _tapKey(tester, 'creation-hub-nav-home');
    await _tapKey(tester, 'creation-hub-start');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  });

  testWidgets('T2: workbench chrome switches 5 locales and keeps editing state', (
    tester,
  ) async {
    final drafts = _seededDrafts();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pumpApp(
      tester,
      size: const Size(1440, 900),
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
    );

    final initialPlayhead = session.playheadUs;
    final initialSelected = [for (final c in session.selected) c.id];
    final initialUndoDepth = session.undoDepth;

    const checks = <(String, String, String, String, String, String, String)>[
      ('en', 'Export', 'Undo', 'Redo', 'Back to home', 'Presets', 'Media bin'),
      ('ja', '書き出し', '元に戻す', 'やり直す', 'ホームに戻る', 'プリセット', 'メディアビン'),
      ('es', 'Exportar', 'Deshacer', 'Rehacer', 'Volver al inicio', 'Ajustes preestablecidos', 'Bandeja de medios'),
      ('ar', 'تصدير', 'تراجع', 'إعادة', 'العودة إلى الرئيسية', 'الإعدادات المسبقة', 'سلة الوسائط'),
      ('zh-Hans', '导出', '撤销', '重做', '返回创作首页', '预制', '素材箱'),
    ];

    for (final (code, exportLabel, undoTip, redoTip, backTip, presetsTab, binTab) in checks) {
      await _chooseLocale(tester, 'workbench-language-toggle', code);
      expect(
        find.descendant(
          of: find.byKey(const Key('workbench-export')),
          matching: find.textContaining(exportLabel),
        ),
        findsOneWidget,
      );
      final undoWidget = tester.widget<IconButton>(
        find.byKey(const Key('workbench-undo')),
      );
      expect(undoWidget.tooltip, contains(undoTip));
      final redoWidget = tester.widget<IconButton>(
        find.byKey(const Key('workbench-redo')),
      );
      expect(redoWidget.tooltip, contains(redoTip));
      final backWidget = tester.widget<IconButton>(
        find.byKey(const Key('workbench-back-to-hub')),
      );
      expect(backWidget.tooltip, backTip);
      expect(find.text(presetsTab), findsWidgets);
      expect(find.text(binTab), findsWidgets);
    }

    await _chooseLocale(tester, 'workbench-language-toggle', 'ja');
    await _tapKey(tester, 'pro-tab-调色');
    expect(session.professional.inspectorTab, '调色');
    expect(
      find.descendant(
        of: find.byKey(const Key('pro-tab-调色')),
        matching: find.text('カラー'),
      ),
      findsOneWidget,
    );
    await _tapKey(tester, 'pro-tab-基础');

    await tester.enterText(
      find.byKey(const Key('workbench-rail-search')),
      '素材 A',
    );
    await tester.pump();
    await _chooseLocale(tester, 'workbench-language-toggle', 'ar');
    final searchEditable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('workbench-rail-search')),
        matching: find.byType(EditableText),
      ),
    );
    expect(searchEditable.controller.text, '素材 A');

    expect(session.playheadUs, initialPlayhead);
    expect([for (final c in session.selected) c.id], initialSelected);
    expect(session.undoDepth, initialUndoDepth);

    await _tapKey(tester, 'media-insert');
    final afterInsertDepth = session.undoDepth;
    expect(afterInsertDepth, greaterThan(initialUndoDepth));
    await _chooseLocale(tester, 'workbench-language-toggle', 'en');
    await _tapKey(tester, 'workbench-undo');
    expect(session.undoDepth, lessThan(afterInsertDepth));
  });

  testWidgets('T3: Arabic RTL mirrors chrome, splitter drag, and compact drawer', (
    tester,
  ) async {
    final drafts = _seededDrafts();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pumpApp(
      tester,
      size: const Size(1440, 900),
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
    );

    await _chooseLocale(tester, 'workbench-language-toggle', 'ar');
    final backCenter = tester.getCenter(find.byKey(const Key('workbench-back-to-hub')));
    final titleCenter = tester.getCenter(find.byKey(const Key('workbench-title')));
    expect(backCenter.dx, greaterThan(titleCenter.dx));

    final leftPaneCenter = tester.getCenter(find.byKey(const Key('workbench-left-pane')));
    final rightPaneCenter = tester.getCenter(find.byKey(const Key('workbench-right-pane')));
    expect(leftPaneCenter.dx, greaterThan(rightPaneCenter.dx));

    final widthBefore = tester.getSize(find.byKey(const Key('workbench-left-pane'))).width;
    final fracBefore = session.leftFraction;
    await tester.drag(
      find.byKey(const Key('workbench-splitter-left')),
      const Offset(-60, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final widthExpanded = tester.getSize(find.byKey(const Key('workbench-left-pane'))).width;
    expect(
      widthExpanded,
      greaterThan(widthBefore),
      reason: 'fracBefore=$fracBefore fracAfter=${session.leftFraction}',
    );

    await tester.drag(
      find.byKey(const Key('workbench-splitter-left')),
      const Offset(60, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final widthRestored = tester.getSize(find.byKey(const Key('workbench-left-pane'))).width;
    expect(widthRestored, lessThan(widthExpanded));

    await _chooseLocale(tester, 'workbench-language-toggle', 'en');
    expect(
      tester.getCenter(find.byKey(const Key('workbench-left-pane'))).dx,
      lessThan(tester.getCenter(find.byKey(const Key('workbench-right-pane'))).dx),
    );
    final widthEnBefore = tester.getSize(find.byKey(const Key('workbench-left-pane'))).width;
    await tester.drag(
      find.byKey(const Key('workbench-splitter-left')),
      const Offset(60, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.getSize(find.byKey(const Key('workbench-left-pane'))).width,
      greaterThan(widthEnBefore),
    );

    await _pumpApp(
      tester,
      size: const Size(320, 800),
      kind: StudioPlatformUxKind.mobileCompact,
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
    );
    await _chooseLocale(tester, 'workbench-language-toggle', 'ar');
    for (final entry in const {
      'workbench-compact-preview-tab': 'wb.preview',
      'workbench-compact-media-tab': 'wb.media',
      'workbench-compact-inspector-tab': 'wb.inspector',
    }.entries) {
      expect(
        tester.widget<Tab>(find.byKey(Key(entry.key))).text,
        WorkbenchLocaleStore.shared.t(entry.value),
      );
      expect(
        tester.widget<Tab>(find.byKey(Key(entry.key))).text,
        isNot(const WorkbenchCatalog().message(
          entry.value,
          locale: StudioUiLocale.zhHans,
        )),
      );
    }
    await _tapKey(tester, 'compact-bottom-inspector-drawer-btn');
    final drawerFinder = find.byKey(const Key('compact-inspector-drawer'));
    expect(drawerFinder, findsOneWidget);
    final drawerContext = tester.element(drawerFinder);
    expect(Directionality.of(drawerContext), TextDirection.rtl);
    final drawerTitleFinder = find.descendant(
      of: drawerFinder,
      matching: find.text('المفتش'),
    );
    expect(drawerTitleFinder, findsOneWidget);
    final closeFinder = find.byKey(const Key('compact-inspector-drawer-close'));
    expect(
      tester.getCenter(closeFinder).dx,
      lessThan(tester.getCenter(drawerTitleFinder).dx),
    );
    expect(find.text('تحرير'), findsWidgets);
    expect(find.text('الصوت'), findsWidgets);
    await _tapKey(tester, 'compact-inspector-drawer-close');
    await _chooseLocale(tester, 'workbench-language-toggle', 'zh-Hans');
  });

  testWidgets('T4: timeline and transport remain strictly LTR under Arabic', (
    tester,
  ) async {
    final drafts = _seededDrafts();
    final session = DesktopWorkbenchSession();
    addTearDown(drafts.dispose);
    addTearDown(session.dispose);
    await _pumpApp(
      tester,
      size: const Size(1440, 900),
      route: StudioDesktopRoute.workbench,
      drafts: drafts,
      session: session,
    );

    for (final code in ['ar', 'en']) {
      await _chooseLocale(tester, 'workbench-language-toggle', code);
      final ltrWrap = find.byKey(const Key('workbench-timeline-ltr'));
      expect(ltrWrap, findsOneWidget);
      final timelineFinder = find.byType(ProTimelineEditor);
      expect(timelineFinder, findsOneWidget);
      expect(
        find.descendant(of: ltrWrap, matching: timelineFinder),
        findsOneWidget,
      );
      expect(Directionality.of(tester.element(timelineFinder)), TextDirection.ltr);
    }

    await _chooseLocale(tester, 'workbench-language-toggle', 'ar');
    final backX = tester.getCenter(find.byKey(const Key('workbench-frame-back'))).dx;
    final playX = tester.getCenter(find.byKey(const Key('workbench-play'))).dx;
    final fwdX = tester.getCenter(find.byKey(const Key('workbench-frame-forward'))).dx;
    final tcFinder = find.byKey(const Key('workbench-timecode'));
    final tcX = tester.getCenter(tcFinder).dx;
    expect(backX, lessThan(playX));
    expect(playX, lessThan(fwdX));
    expect(fwdX, lessThan(tcX));
    expect(Directionality.of(tester.element(tcFinder)), TextDirection.ltr);

    final playheadBefore = session.playheadUs;
    await _tapKey(tester, 'workbench-frame-forward');
    expect(session.playheadUs, greaterThan(playheadBefore));
  });

  testWidgets('T5: hub-to-workbench persistence and LocaleAccessibilityPanel sync', (
    tester,
  ) async {
    final drafts = _seededDrafts();
    addTearDown(drafts.dispose);
    await _pumpApp(tester, size: const Size(1440, 900), drafts: drafts);

    await _chooseLocale(tester, 'creation-hub-language-toggle', 'ja');
    await _tapKey(tester, 'creation-hub-start');
    expect(
      find.descendant(
        of: find.byKey(const Key('workbench-export')),
        matching: find.textContaining('書き出し'),
      ),
      findsOneWidget,
    );

    await _tapKey(tester, 'workbench-settings');
    await _tapKey(tester, 'settings-entry-localeA11y');
    await _tapKey(tester, 'locale-accessibility-panel');
    await tester.pumpAndSettle();
    await _tapKey(tester, 'i055-locale-ar');
    await _tapKey(tester, 'settings-close');
    expect(
      find.descendant(
        of: find.byKey(const Key('workbench-export')),
        matching: find.textContaining('تصدير'),
      ),
      findsOneWidget,
    );
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('desktop-workbench-shell'))),
      ),
      TextDirection.rtl,
    );

    await _chooseLocale(tester, 'workbench-language-toggle', 'es');
    await _tapKey(tester, 'workbench-settings');
    await _tapKey(tester, 'settings-entry-localeA11y');
    if (find.byKey(const Key('i055-locale-es')).evaluate().isEmpty) {
      await _tapKey(tester, 'locale-accessibility-panel');
      await tester.pumpAndSettle();
    }
    final legacyPanel = tester.widget<LocaleAccessibilityPanel>(
      find.byType(LocaleAccessibilityPanel),
    );
    expect(legacyPanel.controller.locale, StudioUiLocale.es);
    expect(WorkbenchLocaleStore.shared.locale, StudioUiLocale.es);
    for (final locale in StudioUiLocale.values) {
      final option = find.byKey(Key('i055-locale-${locale.bcp47}'));
      expect(option, findsOneWidget);
      final semantics = tester.widget<Semantics>(
        find.ancestor(of: option, matching: find.byType(Semantics)).first,
      );
      expect(
        semantics.properties.selected,
        locale == StudioUiLocale.es,
        reason: 'Locale panel selection for ${locale.bcp47}',
      );
    }
    await _tapKey(tester, 'settings-close');

    await _tapKey(tester, 'workbench-back-to-hub');
    expect(
      find.descendant(
        of: find.byKey(const Key('creation-hub-start')),
        matching: find.text('Empezar a crear (edición de vídeo)'),
      ),
      findsOneWidget,
    );

    await _chooseLocale(tester, 'creation-hub-language-toggle', 'en');
    await _tapKey(tester, 'creation-hub-draft-menu-draft-demo-1');
    await _tapKey(tester, 'draft-menu-open');
    expect(drafts.openDraftId, 'draft-demo-1');
    expect(
      find.descendant(
        of: find.byKey(const Key('workbench-export')),
        matching: find.textContaining('Export'),
      ),
      findsOneWidget,
    );

    await _tapKey(tester, 'workbench-language-toggle');
    expect(find.byKey(const Key('workbench-language-picker')), findsOneWidget);
    await _tapKey(tester, 'workbench-layout-toggle');
    expect(find.byKey(const Key('workbench-language-picker')), findsNothing);
    expect(find.byKey(const Key('workbench-layout-inline-bar')), findsOneWidget);
  });

  testWidgets(
    'T6: three viewports, >=48x48dp targets, textScale 1.5, catalog parity, and static redlines',
    (tester) async {
      final viewports = <(Size, StudioPlatformUxKind, bool)>[
        (const Size(320, 800), StudioPlatformUxKind.mobileCompact, false),
        (const Size(844, 390), StudioPlatformUxKind.mobileCompact, true),
        (const Size(1440, 900), StudioPlatformUxKind.linuxDesktop, false),
      ];

      for (final (size, kind, tapPreviewTab) in viewports) {
        final drafts = _seededDrafts();
        addTearDown(drafts.dispose);

        // Hub check
        await _pumpApp(
          tester,
          size: size,
          kind: kind,
          route: StudioDesktopRoute.hub,
          drafts: drafts,
        );
        final hubToggle = find.byKey(const Key('creation-hub-language-toggle'));
        expect(hubToggle, findsOneWidget);
        final hubRect = tester.getRect(hubToggle);
        expect(hubRect.width, greaterThanOrEqualTo(47.99));
        expect(hubRect.height, greaterThanOrEqualTo(47.99));
        await _tapKey(tester, 'creation-hub-language-toggle');
        for (final loc in StudioUiLocale.values) {
          final opt = find.byKey(Key('workbench-language-option-${loc.bcp47}'));
          expect(opt, findsOneWidget);
          final rect = tester.getRect(opt);
          expect(rect.width, greaterThanOrEqualTo(47.99));
          expect(rect.height, greaterThanOrEqualTo(47.99));
        }
        await _tapKey(tester, 'workbench-language-close');
        expect(tester.takeException(), isNull);

        // Workbench check
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        await _pumpApp(
          tester,
          size: size,
          kind: kind,
          route: StudioDesktopRoute.workbench,
          drafts: drafts,
          session: session,
        );
        if (tapPreviewTab) {
          await _tapKey(tester, 'workbench-compact-preview-tab');
        }
        final wbToggle = find.byKey(const Key('workbench-language-toggle'));
        expect(wbToggle, findsOneWidget);
        final wbRect = tester.getRect(wbToggle);
        expect(wbRect.width, greaterThanOrEqualTo(47.99));
        expect(wbRect.height, greaterThanOrEqualTo(47.99));
        await _tapKey(tester, 'workbench-language-toggle');
        for (final loc in StudioUiLocale.values) {
          final opt = find.byKey(Key('workbench-language-option-${loc.bcp47}'));
          expect(opt, findsOneWidget);
          final rect = tester.getRect(opt);
          expect(rect.width, greaterThanOrEqualTo(47.99));
          expect(rect.height, greaterThanOrEqualTo(47.99));
        }
        await _tapKey(tester, 'workbench-language-close');
        expect(tester.takeException(), isNull);
      }

      // 320dp with textScaleFactor 1.5 under es and ar
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final draftsScale = _seededDrafts();
      final sessionScale = DesktopWorkbenchSession();
      addTearDown(draftsScale.dispose);
      addTearDown(sessionScale.dispose);
      await _pumpApp(
        tester,
        size: const Size(320, 800),
        kind: StudioPlatformUxKind.mobileCompact,
        route: StudioDesktopRoute.workbench,
        drafts: draftsScale,
        session: sessionScale,
      );
      await _chooseLocale(tester, 'workbench-language-toggle', 'es');
      expect(tester.takeException(), isNull);
      await _chooseLocale(tester, 'workbench-language-toggle', 'ar');
      expect(tester.takeException(), isNull);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);

      // Catalog parity & unknown key fail-closed
      const catalog = WorkbenchCatalog();
      final enKeys = catalog.keysFor(StudioUiLocale.en);
      expect(enKeys, isNotEmpty);
      final phRe = RegExp(r'\{([A-Za-z0-9_]+)\}');
      for (final loc in StudioUiLocale.values) {
        final keys = catalog.keysFor(loc);
        expect(keys, equals(enKeys), reason: 'Key mismatch for ${loc.bcp47}');
        for (final k in enKeys) {
          final v = WorkbenchCatalog.tables[loc]![k]!;
          expect(v.trim(), isNotEmpty, reason: 'Empty value for $k in ${loc.bcp47}');
          final enPh = phRe
              .allMatches(WorkbenchCatalog.tables[StudioUiLocale.en]![k]!)
              .map((m) => m[1]!)
              .toSet();
          final locPh = phRe.allMatches(v).map((m) => m[1]!).toSet();
          expect(locPh, equals(enPh), reason: 'Placeholder mismatch for $k in ${loc.bcp47}');
        }
      }
      expect(
        () => catalog.message('nonexistent.i18n.key', locale: StudioUiLocale.en),
        throwsA(isA<StudioException>()),
      );

      // Static redline checks (constructed dynamically so test does not self-trigger)
      final forbidden = <String>[
        'package:' 'flutter/material.dart',
        'dart:' 'io',
        'dart:' 'ffi',
        'dart:' 'isolate',
        'dart:' 'html',
        'Color(' '0x',
        'DateTime.' 'now',
        'Timer' '.',
        'show' 'Dialog',
        'showModal' 'BottomSheet',
        'Alert' 'Dialog',
      ];
      final root = _findRepoRoot();
      final newImplFiles = [
        'packages/studio_i18n_a11y/lib/src/workbench_catalog.dart',
        'packages/studio_editor_ui/lib/workbench_locale.dart',
      ];
      for (final rel in newImplFiles) {
        final content = File('${root.path}/$rel').readAsStringSync();
        for (final token in forbidden) {
          expect(
            content.contains(token),
            isFalse,
            reason: 'Forbidden token "$token" found in $rel',
          );
        }
      }
      final modifiedImplFiles = [
        'packages/studio_i18n_a11y/lib/studio_i18n_a11y.dart',
        'packages/studio_editor_ui/lib/creation_hub.dart',
        'packages/studio_editor_ui/lib/desktop_workbench_shell.dart',
        'packages/studio_editor_ui/lib/compact_workbench_drawer.dart',
      ];
      final diffResult = Process.runSync(
        'git',
        ['diff', '-U0', _i18nBase, '--', ...modifiedImplFiles],
        workingDirectory: root.path,
      );
      expect(diffResult.exitCode, 0, reason: 'git diff failed: ${diffResult.stderr}');
      final addedLines = (diffResult.stdout as String)
          .split('\n')
          .where((l) => l.startsWith('+') && !l.startsWith('+++'));
      for (final line in addedLines) {
        for (final token in forbidden) {
          expect(
            line.contains(token),
            isFalse,
            reason: 'Forbidden token "$token" found in added diff line: $line',
          );
        }
      }
    },
  );
}
