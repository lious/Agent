import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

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
      '第一条字幕',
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
  EditingBayThemeController? themeController,
  Size size = const Size(1280, 800),
}) {
  Widget app(ThemeData theme) {
    return MaterialApp(
      theme: theme,
      home: MediaQuery(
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
      ),
    );
  }

  if (themeController == null) {
    return app(EditingBayTokens.themeData());
  }
  return WorkbenchThemeHost(
    controller: themeController,
    child: AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => app(themeController.themeData),
    ),
  );
}

void main() {
  testWidgets(
    'T1: repeat apply of identical style preset (selected & all) is zero-net-change and preserves Redo stack',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
      await tester.pumpAndSettle();

      // Apply standard preset to selected (cap-1)
      final applySel = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplySelectedButtonKey,
      );
      await tester.ensureVisible(applySel);
      await tester.pumpAndSettle();
      await tester.tap(applySel);
      await tester.pumpAndSettle();

      // Create a Redo entry by applying High Contrast to cap-1, then undoing back to Standard
      final hcBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.stylePresetHighContrastKey,
      );
      await tester.ensureVisible(hcBtn);
      await tester.tap(hcBtn);
      await tester.pumpAndSettle();
      await tester.ensureVisible(applySel);
      await tester.tap(applySel);
      await tester.pumpAndSettle();
      ctrl.session.undo();
      await tester.pumpAndSettle();
      expect(ctrl.session.canRedo, isTrue);

      // Select Standard preset again (cap-1 already has Standard) and tap applySel -> zero-net-change, Redo preserved!
      final stdBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.stylePresetStandardKey,
      );
      await tester.ensureVisible(stdBtn);
      await tester.tap(stdBtn);
      await tester.pumpAndSettle();

      final undoBefore = ctrl.session.undoDepth;
      await tester.ensureVisible(applySel);
      await tester.tap(applySel);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undoBefore);
      expect(ctrl.session.canRedo, isTrue);
      expect(find.textContaining('无需重复应用'), findsAtLeastNWidgets(1));

      // Apply Standard to all, then create Redo, undo, and repeat applyAll -> zero-net-change, Redo preserved!
      final applyAll = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplyAllButtonKey,
      );
      await tester.ensureVisible(applyAll);
      await tester.tap(applyAll);
      await tester.pumpAndSettle();

      await tester.ensureVisible(hcBtn);
      await tester.tap(hcBtn);
      await tester.pumpAndSettle();
      await tester.ensureVisible(applyAll);
      await tester.tap(applyAll);
      await tester.pumpAndSettle();
      ctrl.session.undo();
      await tester.pumpAndSettle();
      expect(ctrl.session.canRedo, isTrue);

      await tester.ensureVisible(stdBtn);
      await tester.tap(stdBtn);
      await tester.pumpAndSettle();
      final undoBeforeAll = ctrl.session.undoDepth;
      await tester.ensureVisible(applyAll);
      await tester.tap(applyAll);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undoBeforeAll);
      expect(ctrl.session.canRedo, isTrue);
      expect(find.textContaining('无需重复应用'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'T2: batch apply when cap-1 already matches updates only cap-2 with 1-step Undo and displays inline style badge',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
      await tester.pumpAndSettle();

      final applySel = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplySelectedButtonKey,
      );
      await tester.ensureVisible(applySel);
      await tester.tap(applySel);
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.cueStyleBadgeKey('cap-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.cueStyleBadgeKey('cap-2')),
        findsNothing,
      );

      final applyAll = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplyAllButtonKey,
      );
      await tester.ensureVisible(applyAll);
      await tester.tap(applyAll);
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.cueStyleBadgeKey('cap-2')),
        findsOneWidget,
      );

      ctrl.session.undo();
      await tester.pumpAndSettle();
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.cueStyleBadgeKey('cap-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.cueStyleBadgeKey('cap-2')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'T3: M47 dynamic skins (lightStudio, highContrastDark, highContrastLight) update panel surfaces & contrast live while default darkPro stays identical',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final themeCtrl = EditingBayThemeController();
      addTearDown(themeCtrl.dispose);

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl, themeController: themeCtrl));
      await tester.pumpAndSettle();

      Color readRootBg() {
        final c = tester.widget<Container>(
          find.byKey(CaptionBatchDiagnosticsPanel.panelRootKey),
        );
        return (c.decoration as BoxDecoration).color!;
      }

      // Default darkPro matches legacy EditingBayTokens.surface
      expect(readRootBg(), const Color(EditingBayTokens.surface));

      // Switch to lightStudio -> surface updates to lightStudio palette surface
      themeCtrl.setSkinMode(EditingBaySkinMode.lightStudio);
      await tester.pumpAndSettle();
      final lightPalette = themeCtrl.palette;
      expect(readRootBg(), lightPalette.surfaceColor);
      expect(readRootBg(), isNot(const Color(EditingBayTokens.surface)));
      expect(
        WorkbenchVisualAuditor.contrastRatio(
          lightPalette.textPrimary,
          lightPalette.surface,
        ),
        greaterThanOrEqualTo(4.5),
      );

      // Switch to highContrastLight -> surface updates and contrast >= 7.0
      themeCtrl.setSkinMode(EditingBaySkinMode.highContrastLight);
      await tester.pumpAndSettle();
      final hcLight = themeCtrl.palette;
      expect(readRootBg(), hcLight.surfaceColor);
      expect(
        WorkbenchVisualAuditor.contrastRatio(hcLight.textPrimary, hcLight.surface),
        greaterThanOrEqualTo(7.0),
      );

      // Switch to highContrastDark
      themeCtrl.setSkinMode(EditingBaySkinMode.highContrastDark);
      await tester.pumpAndSettle();
      expect(
        readRootBg(),
        themeCtrl.palette.surfaceColor,
      );
    },
  );

  testWidgets(
    'T4: 3-viewport zero overflow, zero dialogs, zero residual static Color(EditingBayTokens.*) & Web-safe redlines',
    (tester) async {
      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        await tester.binding.setSurfaceSize(size);
        final ctrl = _controllerWith(_loadDocument());
        await tester.pumpWidget(_wrapPanel(ctrl, size: size));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(Dialog), findsNothing);
        expect(find.text('独立旁挂 · 零烧录'), findsOneWidget);
      }
      await tester.binding.setSurfaceSize(null);

      final source = File(
        'lib/caption_batch_diagnostics_panel.dart',
      ).readAsStringSync();
      // Zero residual static Color(EditingBayTokens.*) in caption_batch_diagnostics_panel.dart
      expect(
        RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled|colorFor)\b',
        ).hasMatch(source),
        isFalse,
      );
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
        expect(source.contains(forbidden), isFalse);
      }
    },
  );
}
