import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_transport.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _wrap(StudioWorkbenchController c,
    {VoidCallback? onExport, VoidCallback? onUndo, VoidCallback? onRedo}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => Column(
          children: [
            WorkbenchTransportBar(
              controller: c,
              onExport: onExport,
              onUndo: onUndo,
              onRedo: onRedo,
            ),
          ],
        ),
      ),
    ),
  );
}

Finder _mergeAncestor(Key key) =>
    find.ancestor(of: find.byKey(key), matching: find.byType(MergeSemantics));

const _legacyKeys = <Key>[
  Key('workbench-top-transport'),
  Key('workbench-project-title'),
  Key('workbench-undo'),
  Key('workbench-redo'),
  Key('workbench-export'),
  Key('workbench-status-resolution'),
  Key('workbench-status-framerate'),
  Key('workbench-status-colorspace'),
  Key('workbench-honesty-badge'),
  Key('workbench-preset-edit'),
  Key('workbench-preset-color'),
  Key('workbench-preset-captions'),
  Key('workbench-preset-play'),
  Key('workbench-preset-diagnostics'),
];

void main() {
  group('Slice U12: WorkbenchTransportBar CapCut undo/redo polish', () {
    testWidgets(
      'T1: legacy keys stay; disabled undo/redo stay visible; taps call existing undo/redo and callbacks',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final c = StudioWorkbenchController();
        addTearDown(c.dispose);
        var undoCalls = 0;
        var redoCalls = 0;
        var exportCalls = 0;
        await tester.pumpWidget(_wrap(
          c,
          onExport: () => exportCalls++,
          onUndo: () => undoCalls++,
          onRedo: () => redoCalls++,
        ));
        await tester.pumpAndSettle();

        for (final key in _legacyKeys) {
          expect(find.byKey(key), findsOneWidget, reason: 'missing $key');
        }
        for (final preset in WorkbenchWorkspacePreset.values) {
          expect(find.byKey(Key(preset.keyName)), findsOneWidget);
        }
        expect(find.text('Export'), findsOneWidget);
        expect(find.byTooltip('Undo'), findsOneWidget);
        expect(find.byTooltip('Redo'), findsOneWidget);

        // Fresh controller: nothing to undo or redo. Buttons stay visible, disabled.
        expect(c.canUndo, isFalse);
        expect(c.canRedo, isFalse);
        expect(
          tester.widget<IconButton>(find.byKey(const Key('workbench-undo'))).onPressed,
          isNull,
        );
        expect(
          tester.widget<IconButton>(find.byKey(const Key('workbench-redo'))).onPressed,
          isNull,
        );
        await tester.tap(find.byKey(const Key('workbench-undo')), warnIfMissed: false);
        await tester.tap(find.byKey(const Key('workbench-redo')), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(undoCalls, 0);
        expect(redoCalls, 0);

        await tester.tap(find.byKey(const Key('workbench-export')));
        await tester.pumpAndSettle();
        expect(exportCalls, 1);

        // One undoable edit.
        c.setSnapEnabled(!c.snapEnabled);
        final snapAfterEdit = c.snapEnabled;
        await tester.pumpAndSettle();
        expect(c.canUndo, isTrue);
        expect(
          tester.widget<IconButton>(find.byKey(const Key('workbench-undo'))).onPressed,
          isNotNull,
        );
        await tester.tap(find.byKey(const Key('workbench-undo')));
        await tester.pumpAndSettle();
        expect(undoCalls, 1);
        expect(c.canUndo, isFalse);
        expect(c.canRedo, isTrue);
        expect(c.snapEnabled, isNot(snapAfterEdit));

        expect(find.byKey(const Key('workbench-redo')), findsOneWidget);
        await tester.tap(find.byKey(const Key('workbench-redo')));
        await tester.pumpAndSettle();
        expect(redoCalls, 1);
        expect(c.canRedo, isFalse);
        expect(c.canUndo, isTrue);
        expect(c.snapEnabled, snapAfterEdit);
      },
    );

    testWidgets(
      'T2: undo, redo, export expose MergeSemantics + Semantics(button, enabled) and >=48x48dp',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        final c = StudioWorkbenchController();
        addTearDown(c.dispose);
        await tester.pumpWidget(_wrap(c, onExport: () {}));
        await tester.pumpAndSettle();

        const undo = Key('workbench-undo');
        const redo = Key('workbench-redo');
        const export = Key('workbench-export');
        for (final key in const [undo, redo, export]) {
          expect(_mergeAncestor(key), findsWidgets, reason: 'no MergeSemantics for $key');
          expect(
            tester.getSemantics(find.byKey(key)).flagsCollection.isButton,
            isTrue,
            reason: 'not a button: $key',
          );
          final size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48), reason: 'width $key');
          expect(size.height, greaterThanOrEqualTo(48), reason: 'height $key');
        }
        expect(
          tester.getSemantics(find.byKey(undo)).flagsCollection.isEnabled,
          Tristate.isFalse,
        );
        expect(
          tester.getSemantics(find.byKey(redo)).flagsCollection.isEnabled,
          Tristate.isFalse,
        );
        expect(
          tester.getSemantics(find.byKey(export)).flagsCollection.isEnabled,
          Tristate.isTrue,
        );

        // Accessibility labels add 撤销 / 重做 without replacing tooltip text.
        expect(find.byTooltip('Undo'), findsOneWidget);
        expect(find.byTooltip('Redo'), findsOneWidget);
        expect(tester.getSemantics(find.byKey(undo)).label, contains('撤销'));
        expect(tester.getSemantics(find.byKey(redo)).label, contains('重做'));

        c.setSnapEnabled(!c.snapEnabled);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.byKey(undo)).flagsCollection.isEnabled,
          Tristate.isTrue,
        );
        semantics.dispose();
      },
    );

    testWidgets(
      'T3: preset chips follow controller.preset; honesty badge and title are liveRegion; outer Material antiAlias',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        final c = StudioWorkbenchController();
        addTearDown(c.dispose);
        await tester.pumpWidget(_wrap(c));
        await tester.pumpAndSettle();

        for (final preset in WorkbenchWorkspacePreset.values) {
          final key = Key(preset.keyName);
          expect(_mergeAncestor(key), findsWidgets, reason: 'no MergeSemantics for $key');
          expect(
            tester.getSemantics(find.byKey(key)).flagsCollection.isSelected,
            preset == c.preset ? Tristate.isTrue : Tristate.isFalse,
            reason: 'selected mismatch $key',
          );
          final size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48), reason: 'width $key');
          expect(size.height, greaterThanOrEqualTo(48), reason: 'height $key');
        }

        await tester.tap(find.byKey(const Key('workbench-preset-color')));
        await tester.pumpAndSettle();
        expect(c.preset, WorkbenchWorkspacePreset.color);
        expect(
          tester
              .getSemantics(find.byKey(const Key('workbench-preset-color')))
              .flagsCollection
              .isSelected,
          Tristate.isTrue,
        );
        expect(
          tester
              .getSemantics(find.byKey(const Key('workbench-preset-edit')))
              .flagsCollection
              .isSelected,
          Tristate.isFalse,
        );

        expect(
          tester
              .getSemantics(find.byKey(const Key('workbench-honesty-badge')))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );
        expect(
          tester
              .getSemantics(find.byKey(const Key('workbench-project-title')))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        final outer = tester.widget(find.byKey(const Key('workbench-top-transport')));
        expect(outer, isA<Material>());
        expect((outer as Material).clipBehavior, Clip.antiAlias);
        expect(outer.color, const Color(EditingBayTokens.surface));
        semantics.dispose();
      },
    );

    test('T4: six honesty locks are fixed and summary is zero-clock and deterministic', () {
      final c = StudioWorkbenchController(projectTitle: 'U12 Sequence');
      addTearDown(c.dispose);

      expect(WorkbenchTransportBar.permanentHonestyLocks, const <String, bool>{
        'undoHistoryRewritten': false,
        'previewExportConsistent': false,
        'subtitleBurnInActive': false,
        'verifiedOnCloudLinuxOnly': true,
        'sixPlatformVerified': false,
        'directRtcAvailable': false,
      });

      final a = WorkbenchTransportBar.buildDeterministicSummaryText(c);
      final b = WorkbenchTransportBar.buildDeterministicSummaryText(c);
      expect(a, b);
      expect(a, contains('U12 Sequence'));
      expect(a, contains('canUndo=false'));
      expect(a, contains('canRedo=false'));
      expect(a, contains(c.preset.id));
      for (final e in WorkbenchTransportBar.permanentHonestyLocks.entries) {
        expect(a, contains('${e.key}=${e.value}'));
      }

      c.setSnapEnabled(!c.snapEnabled);
      final after = WorkbenchTransportBar.buildDeterministicSummaryText(c);
      expect(after, contains('canUndo=true'));
      expect(after, contains('canRedo=false'));
      expect(
        WorkbenchTransportBar.buildDeterministicSummaryText(c),
        after,
      );
    });

    testWidgets(
      'T5: three viewports have no overflow and no dialogs; library redlines are clean',
      (tester) async {
        final c = StudioWorkbenchController();
        addTearDown(c.dispose);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(_wrap(c, onExport: () {}));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'size=$size');
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);
          expect(find.byType(Dialog), findsNothing);
          for (final key in _legacyKeys) {
            expect(find.byKey(key), findsOneWidget, reason: 'missing $key at $size');
          }
        }

        final src = File('lib/studio_workbench_transport.dart').readAsStringSync();
        for (final forbidden in const [
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(src.contains(forbidden), isFalse, reason: forbidden);
        }
        final imports = src
            .split('\n')
            .where((l) => l.trimLeft().startsWith('import '))
            .map((l) => l.trim())
            .toList();
        expect(imports, const [
          "import 'package:material_ui/material_ui.dart';",
          "import 'package:studio_editor_ui/playback_controls_i18n.dart';",
          "import 'package:studio_editor_ui/studio_workbench_models.dart';",
          "import 'package:studio_editor_ui/workbench_editing_bay_components.dart';",
          "import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';",
          "import 'package:studio_editor_ui/workbench_visual_language.dart';",
        ]);
      },
    );
  });
}
