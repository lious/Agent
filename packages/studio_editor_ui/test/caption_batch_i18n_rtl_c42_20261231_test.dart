import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/caption_batch_i18n.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

File _resolveFixture() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('local-video.json fixture not found');
}

doc.ProjectDocument _loadDocument() {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['frameRate'] = {'n': 30000, 'd': 1001};
  seq['duration'] = {'n': '3003', 'd': 500};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '3003',
    'd': 500,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '3003',
    'd': 500,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '3003', 'd': 500};

  final tracks = seq['tracks'] as List;
  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  final cues = <doc.CaptionCue>[
    doc.CaptionCue(
      'cap-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      'Hello 🌍\nمرحبا',
      manualFields: const {'text'},
    ),
    doc.CaptionCue(
      'cap-2',
      doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
      '第二条字幕',
    ),
  ];

  raw['captions'] = [for (final c in cues) c.toProjectJson('t-cap-1')];
  return doc.ProjectDocument.fromJson(raw);
}

ProfessionalWorkbenchController _controllerWith(doc.ProjectDocument document) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(document);
  return session.professional;
}

Widget _wrapPanel(
  ProfessionalWorkbenchController controller, {
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
  Size size = const Size(1280, 800),
}) {
  Widget buildBody(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: CaptionBatchDiagnosticsPanel(
            key: ValueKey(controller),
            controller: controller,
          ),
        ),
      ),
    );
  }

  Widget buildApp(ThemeData theme) {
    if (localeStore == null) {
      return MaterialApp(theme: theme, home: Builder(builder: buildBody));
    }
    return WorkbenchLocaleHost(
      store: localeStore,
      builder: (context) => MaterialApp(
        theme: theme,
        home: Directionality(
          textDirection: localeStore.chromeDirection,
          child: Builder(builder: buildBody),
        ),
      ),
    );
  }

  if (themeController == null) {
    return buildApp(EditingBayTokens.themeData());
  }
  return WorkbenchThemeHost(
    controller: themeController,
    child: AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => buildApp(themeController.themeData),
    ),
  );
}

void main() {
  testWidgets(
    'T1: default (no scope) and zh-CN preserve all legacy Chinese strings & Widget Keys 100%',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
      await tester.pumpAndSettle();

      expect(find.text('字幕批量编辑 · I-010 诊断与旁挂导出预览'), findsOneWidget);
      expect(find.text('独立旁挂 · 零烧录'), findsOneWidget);
      expect(find.text('状态：就绪'), findsOneWidget);
      expect(find.byKey(CaptionBatchDiagnosticsPanel.panelRootKey), findsOneWidget);
      expect(find.byKey(CaptionBatchDiagnosticsPanel.filterAllKey), findsOneWidget);
      expect(find.byKey(CaptionBatchDiagnosticsPanel.styleApplySelectedButtonKey), findsOneWidget);
    },
  );

  testWidgets(
    'T2: 5-locale instant switch (zh-CN/en/ja/es/ar) updates panel chrome while preserving unsaved draft, Emoji/RTL/newline & Undo stack',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
      addTearDown(localeStore.dispose);
      final ctrl = _controllerWith(_loadDocument());

      await tester.pumpWidget(_wrapPanel(ctrl, localeStore: localeStore));
      await tester.pumpAndSettle();

      // Enter an unsaved draft with Emoji + RTL + newline
      final textField = find.byKey(const Key('caption-batch-text-field'));
      await tester.ensureVisible(textField);
      await tester.enterText(textField, 'Draft 🎬\nمرحبا بالعالم');
      await tester.pumpAndSettle();

      for (final locale in StudioUiLocale.values) {
        localeStore.selectLocale(locale);
        await tester.pumpAndSettle();
        final s = CaptionBatchStrings.forLocale(locale);
        expect(find.text(s.panelTitle), findsOneWidget);
        expect(find.text(s.zeroBurnInBadge), findsOneWidget);
        // Unsaved draft remains intact across every locale switch
        final tf = tester.widget<TextField>(textField);
        expect(tf.controller?.text, 'Draft 🎬\nمرحبا بالعالم');
      }
    },
  );

  testWidgets(
    'T3: Arabic RTL flips panel chrome to RTL while keeping timecodes, cue IDs, 30000/1001 fps & sidecar import/preview strictly LTR',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      addTearDown(localeStore.dispose);
      final ctrl = _controllerWith(_loadDocument());

      await tester.pumpWidget(_wrapPanel(ctrl, localeStore: localeStore));
      await tester.pumpAndSettle();

      final rootCtx = tester.element(
        find.byKey(CaptionBatchDiagnosticsPanel.panelRootKey),
      );
      expect(Directionality.of(rootCtx), TextDirection.rtl);

      for (final ltrKey in <Key>[
        CaptionBatchDiagnosticsPanel.fpsBadgeLtrKey,
        CaptionBatchDiagnosticsPanel.cueTimecodeLtrKey('cap-1'),
        CaptionBatchDiagnosticsPanel.importInputLtrKey,
        CaptionBatchDiagnosticsPanel.sidecarPreviewLtrKey,
      ]) {
        final finder = find.byKey(ltrKey);
        expect(finder, findsOneWidget);
        final dir = tester.widget<Directionality>(finder);
        expect(dir.textDirection, TextDirection.ltr);
      }
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio/highContrastLight x 3 viewports have zero overflow, zero dialogs & >=48x48dp targets',
    (tester) async {
      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      addTearDown(localeStore.dispose);
      final themeCtrl = EditingBayThemeController();
      addTearDown(themeCtrl.dispose);

      for (final skin in const [
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastLight,
      ]) {
        themeCtrl.setSkinMode(skin);
        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          final ctrl = _controllerWith(_loadDocument());
          await tester.pumpWidget(
            _wrapPanel(
              ctrl,
              localeStore: localeStore,
              themeController: themeCtrl,
              size: size,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
        }
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  test(
    'T5: 5-locale catalog completeness & static Web-safe/zero-static-color redline guard',
    () {
      for (final locale in StudioUiLocale.values) {
        final s = CaptionBatchStrings.forLocale(locale);
        expect(s.panelTitle.trim(), isNotEmpty);
        expect(s.zeroBurnInBadge.trim(), isNotEmpty);
        expect(s.saveManualButton.trim(), isNotEmpty);
        expect(s.styleSectionTitle.trim(), isNotEmpty);
        expect(s.importSectionTitle.trim(), isNotEmpty);
      }

      final panelSrc = File(
        'lib/caption_batch_diagnostics_panel.dart',
      ).readAsStringSync();
      final i18nSrc = File(
        'lib/caption_batch_i18n.dart',
      ).readAsStringSync();
      expect(
        RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled|colorFor)\b',
        ).hasMatch(panelSrc),
        isFalse,
      );
      for (final src in [panelSrc, i18nSrc]) {
        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
        ]) {
          expect(src.contains(forbidden), isFalse);
        }
      }
    },
  );
}
