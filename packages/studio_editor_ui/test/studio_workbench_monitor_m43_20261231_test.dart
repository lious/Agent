import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_monitor.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

void main() {
  Widget wrapMonitor(StudioWorkbenchController controller) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) =>
              WorkbenchProgramMonitor(controller: controller),
        ),
      ),
    );
  }

  group('Slice M43: WorkbenchProgramMonitor CapCut dark & a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, antiAlias Material shell & 3 liveRegions',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = StudioWorkbenchController();
        addTearDown(controller.dispose);

        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(wrapMonitor(controller));

        expect(
          WorkbenchProgramMonitor.monitorKey,
          const Key('workbench-program-monitor'),
        );
        expect(
          WorkbenchProgramMonitor.overlayKey,
          const Key('workbench-monitor-overlay'),
        );
        expect(
          WorkbenchProgramMonitor.honestyMonitorKey,
          const Key('live-preview-honesty-monitor'),
        );
        expect(
          WorkbenchProgramMonitor.timecodeKey,
          const Key('workbench-timecode'),
        );
        expect(
          WorkbenchProgramMonitor.safeTitleKey,
          const Key('workbench-safe-title'),
        );
        expect(
          WorkbenchProgramMonitor.safeActionKey,
          const Key('workbench-safe-action'),
        );
        expect(
          WorkbenchProgramMonitor.zoomLabelKey,
          const Key('workbench-monitor-zoom-label'),
        );
        expect(
          WorkbenchProgramMonitor.zoomSliderKey,
          const Key('workbench-monitor-zoom'),
        );

        final shellMaterial = tester.widget<Material>(
          find.byKey(WorkbenchProgramMonitor.monitorKey),
        );
        expect(shellMaterial.color, const Color(EditingBayTokens.canvas));
        expect(shellMaterial.clipBehavior, Clip.antiAlias);

        expect(find.byKey(WorkbenchProgramMonitor.overlayKey), findsOneWidget);
        expect(
          find.byKey(WorkbenchProgramMonitor.zoomSliderKey),
          findsOneWidget,
        );

        for (final key in const <Key>[
          WorkbenchProgramMonitor.honestyMonitorKey,
          WorkbenchProgramMonitor.timecodeKey,
          WorkbenchProgramMonitor.zoomLabelKey,
        ]) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget);
          final data = tester.getSemantics(finder).getSemanticsData();
          expect(
            data.flagsCollection.isLiveRegion,
            isTrue,
            reason: 'Expected liveRegion=true on $key',
          );
        }

        semantics.dispose();
      },
    );

    testWidgets(
      'T2: safe-area & aspect toggles expose MergeSemantics, button/enabled/selected & >=48x48dp',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = StudioWorkbenchController();
        addTearDown(controller.dispose);

        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(wrapMonitor(controller));

        final titleFinder = find.byKey(WorkbenchProgramMonitor.safeTitleKey);
        final actionFinder = find.byKey(WorkbenchProgramMonitor.safeActionKey);
        final aspect169Finder = find.byKey(
          Key(WorkbenchAspectRatio.values.first.keyName),
        );

        for (final finder in <Finder>[
          titleFinder,
          actionFinder,
          aspect169Finder,
        ]) {
          expect(finder, findsOneWidget);
          expect(
            find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
            findsAtLeastNWidgets(1),
          );
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          final data = tester.getSemantics(finder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isEnabled, Tristate.isTrue);
        }

        final beforeTitle = controller.titleSafe;
        expect(
          tester.getSemantics(titleFinder).getSemanticsData().flagsCollection.isSelected,
          beforeTitle ? Tristate.isTrue : Tristate.isFalse,
        );

        await tester.ensureVisible(titleFinder);
        await tester.tap(titleFinder);
        await tester.pump();

        expect(controller.titleSafe, !beforeTitle);
        expect(
          tester.getSemantics(titleFinder).getSemanticsData().flagsCollection.isSelected,
          !beforeTitle ? Tristate.isTrue : Tristate.isFalse,
        );

        final beforeAction = controller.actionSafe;
        await tester.ensureVisible(actionFinder);
        await tester.tap(actionFinder);
        await tester.pump();

        expect(controller.actionSafe, !beforeAction);
        expect(
          tester.getSemantics(actionFinder).getSemanticsData().flagsCollection.isSelected,
          !beforeAction ? Tristate.isTrue : Tristate.isFalse,
        );

        semantics.dispose();
      },
    );

    test(
      'T3: 6 permanentHonestyLocks & zero-clock buildDeterministicMonitorSummary idempotence',
      () {
        final controller = StudioWorkbenchController();
        addTearDown(controller.dispose);

        expect(
          WorkbenchProgramMonitor.permanentHonestyLocks,
          equals(const <String>[
            'schematicPreviewOnly=true',
            'burnsCaptionsIntoFrame=false',
            'directRtcAvailable=false',
            'verifiedOnCloudLinuxOnly=true',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
          ]),
        );

        final first = WorkbenchProgramMonitor.buildDeterministicMonitorSummary(
          controller,
        );
        final second = WorkbenchProgramMonitor.buildDeterministicMonitorSummary(
          controller,
        );
        expect(first, equals(second));
        for (final lock in WorkbenchProgramMonitor.permanentHonestyLocks) {
          expect(first, contains(lock));
        }
        expect(first, contains(controller.timecode));
        expect(first, contains(controller.aspect.label));
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & zero modals',
      (tester) async {
        final controller = StudioWorkbenchController();
        addTearDown(controller.dispose);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(wrapMonitor(controller));
          expect(tester.takeException(), isNull);
          expect(find.byKey(WorkbenchProgramMonitor.monitorKey), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);
        }

        tester.view.reset();
      },
    );

    test(
      'T5: static Web-safe, zero added imports, redline, Clip.antiAlias & 6 honesty locks guard',
      () {
        final file = File('lib/studio_workbench_monitor.dart');
        expect(file.existsSync(), isTrue);
        final src = file.readAsStringSync();
        final codeLines = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        final importLines = src
            .split('\n')
            .where((line) => line.trimLeft().startsWith('import '))
            .toList();
        expect(importLines.length, 6);

        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
        ]) {
          expect(
            codeLines.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found in code: $forbidden',
          );
        }

        expect(codeLines.contains('Clip.antiAlias'), isTrue);
        expect(codeLines.contains('MergeSemantics'), isTrue);
        expect(codeLines.contains('liveRegion: true'), isTrue);
        expect(codeLines.contains('permanentHonestyLocks'), isTrue);
        expect(codeLines.contains('schematicPreviewOnly=true'), isTrue);
        expect(codeLines.contains('burnsCaptionsIntoFrame=false'), isTrue);
        expect(codeLines.contains('previewExportConsistent=false'), isTrue);
      },
    );
  });
}
