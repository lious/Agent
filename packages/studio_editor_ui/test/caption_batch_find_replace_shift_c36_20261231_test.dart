import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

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

doc.ProjectDocument _loadDocument({List<doc.CaptionCue>? customCues}) {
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

  final cues =
      customCues ??
      <doc.CaptionCue>[
        doc.CaptionCue(
          'cap-1',
          doc.TimeRange(doc.Q.of(1, 2), doc.Q.of(1)),
          'Hello Studio 🎬\nhello world',
        ),
        doc.CaptionCue(
          'cap-2',
          doc.TimeRange(doc.Q.of(2), doc.Q.of(1)),
          'HELLO 剪映字幕',
          manualFields: const {'timing'},
        ),
        doc.CaptionCue(
          'cap-3',
          doc.TimeRange(doc.Q.of(4), doc.Q.of(1)),
          'مرحبا بالعالم',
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
  Size size = const Size(1280, 800),
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: CaptionBatchDiagnosticsPanel(controller: controller),
        ),
      ),
    ),
  );
}

List<doc.CaptionCue> _readDocCues(ProfessionalWorkbenchController controller) {
  final raw =
      (controller.nleDocument.toJson()['captions'] as List?) ??
      const <Object?>[];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(doc.CaptionCue.fromProjectJson)
      .toList(growable: false);
}

void main() {
  testWidgets(
    'T1: keyword search filters cue list with 4-state chips, shows empty state & clears cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('caption-batch-row-cap-1')), findsOneWidget);
      expect(find.byKey(const Key('caption-batch-row-cap-2')), findsOneWidget);
      expect(find.byKey(const Key('caption-batch-row-cap-3')), findsOneWidget);

      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.searchInputKey),
        'hello',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('caption-batch-row-cap-1')), findsOneWidget);
      expect(find.byKey(const Key('caption-batch-row-cap-2')), findsOneWidget);
      expect(find.byKey(const Key('caption-batch-row-cap-3')), findsNothing);

      // Combine with manual filter chip -> only cap-2 has manualFields
      final manualBtn = find.byKey(CaptionBatchDiagnosticsPanel.filterManualKey);
      await tester.ensureVisible(manualBtn);
      await tester.pumpAndSettle();
      await tester.tap(manualBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('caption-batch-row-cap-1')), findsNothing);
      expect(find.byKey(const Key('caption-batch-row-cap-2')), findsOneWidget);

      // Non-matching keyword -> inline filterEmptyKey
      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.searchInputKey),
        '不存在的关键词',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.filterEmptyKey),
        findsOneWidget,
      );

      // Clear search and switch back to All -> all 3 cues restored
      final clearBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.searchClearButtonKey,
      );
      await tester.ensureVisible(clearBtn);
      await tester.pumpAndSettle();
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      final allBtn = find.byKey(CaptionBatchDiagnosticsPanel.filterAllKey);
      await tester.ensureVisible(allBtn);
      await tester.pumpAndSettle();
      await tester.tap(allBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('caption-batch-row-cap-1')), findsOneWidget);
      expect(find.byKey(const Key('caption-batch-row-cap-2')), findsOneWidget);
      expect(find.byKey(const Key('caption-batch-row-cap-3')), findsOneWidget);
    },
  );

  testWidgets(
    'T2: batch find & replace protects manualFields against ASR, fails closed on empty/0-hit & supports 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      // Empty query fails closed without mutating undo stack
      final initialUndoCount = controller.session.undoDepth;
      final replaceBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.replaceAllButtonKey,
      );
      await tester.ensureVisible(replaceBtn);
      await tester.pumpAndSettle();
      await tester.tap(replaceBtn);
      await tester.pumpAndSettle();
      expect(controller.session.undoDepth, initialUndoCount);

      // 0-match query fails closed without mutating undo stack
      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.findInputKey),
        'NO_SUCH_TOKEN',
      );
      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.replaceInputKey),
        'REPLACED',
      );
      await tester.ensureVisible(replaceBtn);
      await tester.pumpAndSettle();
      await tester.tap(replaceBtn);
      await tester.pumpAndSettle();
      expect(controller.session.undoDepth, initialUndoCount);

      // Case-sensitive replace: only exact 'Hello' in cap-1 matches
      final caseToggle = find.byKey(
        CaptionBatchDiagnosticsPanel.caseSensitiveToggleKey,
      );
      await tester.ensureVisible(caseToggle);
      await tester.pumpAndSettle();
      await tester.tap(caseToggle);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.findInputKey),
        'Hello',
      );
      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.replaceInputKey),
        '你好',
      );
      await tester.ensureVisible(replaceBtn);
      await tester.pumpAndSettle();
      await tester.tap(replaceBtn);
      await tester.pumpAndSettle();

      var cues = _readDocCues(controller);
      expect(cues[0].text, '你好 Studio 🎬\nhello world');
      expect(cues[0].manualFields, contains('text'));
      expect(cues[1].text, 'HELLO 剪映字幕');
      expect(cues[1].manualFields, isNot(contains('text')));
      expect(controller.session.canUndo, isTrue);

      // ASR rerun on cap-1 must be refused because batch replace marked 'text' manual
      final asrBtn = find.byKey(const Key('caption-batch-asr-rerun'));
      await tester.ensureVisible(asrBtn);
      await tester.pumpAndSettle();
      await tester.tap(asrBtn);
      await tester.pumpAndSettle();
      expect(_readDocCues(controller)[0].text, '你好 Studio 🎬\nhello world');

      // 1-step Undo restores original text and manualFields
      controller.session.undo();
      await tester.pumpAndSettle();
      cues = _readDocCues(controller);
      expect(cues[0].text, 'Hello Studio 🎬\nhello world');
      expect(cues[0].manualFields, isEmpty);

      // 1-step Redo restores replaced text
      controller.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller)[0].text, '你好 Studio 🎬\nhello world');

      // Case-insensitive replace: toggle off caseSensitive, replace 'hello' -> 'Hi'
      await tester.ensureVisible(caseToggle);
      await tester.pumpAndSettle();
      await tester.tap(caseToggle);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.findInputKey),
        'hello',
      );
      await tester.enterText(
        find.byKey(CaptionBatchDiagnosticsPanel.replaceInputKey),
        'Hi',
      );
      await tester.ensureVisible(replaceBtn);
      await tester.pumpAndSettle();
      await tester.tap(replaceBtn);
      await tester.pumpAndSettle();

      cues = _readDocCues(controller);
      expect(cues[0].text, '你好 Studio 🎬\nHi world');
      expect(cues[1].text, 'Hi 剪映字幕');
      expect(cues[1].manualFields, containsAll(const ['timing', 'text']));
      expect(cues[2].text, 'مرحبا بالعالم');
      expect(cues[2].manualFields, isEmpty);
    },
  );

  testWidgets(
    'T3: batch timing shift moves all cues with exact Q, fails closed on negative start & supports 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _controllerWith(
        _loadDocument(
          customCues: <doc.CaptionCue>[
            doc.CaptionCue(
              'cap-early',
              doc.TimeRange(doc.Q.of(1, 5), doc.Q.of(1)), // 0.200s
              '早起点字幕',
              manualFields: const {'text'},
            ),
            doc.CaptionCue(
              'cap-late',
              doc.TimeRange(doc.Q.of(2), doc.Q.of(3, 2)), // 2.000s, dur 1.5s
              '后段字幕',
            ),
          ],
        ),
      );
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      // -500ms would put cap-early at -0.300s -> must fail closed!
      final initialUndoCount = controller.session.undoDepth;
      final minus500 = find.byKey(CaptionBatchDiagnosticsPanel.shiftMinus500Key);
      await tester.ensureVisible(minus500);
      await tester.pumpAndSettle();
      await tester.tap(minus500);
      await tester.pumpAndSettle();

      expect(controller.session.undoDepth, initialUndoCount);
      expect(_readDocCues(controller)[0].range.start, doc.Q.of(1, 5));
      expect(find.textContaining('cap-early'), findsWidgets);

      // +500ms succeeds: cap-early -> 0.700s (7/10), cap-late -> 2.500s (5/2)
      final plus500 = find.byKey(CaptionBatchDiagnosticsPanel.shiftPlus500Key);
      await tester.ensureVisible(plus500);
      await tester.pumpAndSettle();
      await tester.tap(plus500);
      await tester.pumpAndSettle();

      var cues = _readDocCues(controller);
      expect(cues[0].range.start, doc.Q.of(7, 10));
      expect(cues[0].range.duration, doc.Q.of(1));
      expect(cues[0].manualFields, contains('text'));
      expect(cues[1].range.start, doc.Q.of(5, 2));
      expect(cues[1].range.duration, doc.Q.of(3, 2));
      expect(controller.session.canUndo, isTrue);

      // -100ms succeeds: cap-early -> 0.600s (3/5), cap-late -> 2.400s (12/5)
      final minus100 = find.byKey(CaptionBatchDiagnosticsPanel.shiftMinus100Key);
      await tester.ensureVisible(minus100);
      await tester.pumpAndSettle();
      await tester.tap(minus100);
      await tester.pumpAndSettle();

      cues = _readDocCues(controller);
      expect(cues[0].range.start, doc.Q.of(3, 5));
      expect(cues[1].range.start, doc.Q.of(12, 5));

      // 1-step Undo reverts -100ms back to +500ms state
      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller)[0].range.start, doc.Q.of(7, 10));

      // 1-step Redo restores -100ms state
      controller.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller)[0].range.start, doc.Q.of(3, 5));
    },
  );

  testWidgets(
    'T4: new controls expose button/selected semantics, liveRegion status & >=48x48dp touch targets across 3 viewports',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        await tester.binding.setSurfaceSize(size);
        final controller = _controllerWith(_loadDocument());
        await tester.pumpWidget(_wrapPanel(controller, size: size));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(Dialog), findsNothing);

        for (final key in const [
          CaptionBatchDiagnosticsPanel.caseSensitiveToggleKey,
          CaptionBatchDiagnosticsPanel.replaceAllButtonKey,
          CaptionBatchDiagnosticsPanel.shiftMinus500Key,
          CaptionBatchDiagnosticsPanel.shiftMinus100Key,
          CaptionBatchDiagnosticsPanel.shiftPlus100Key,
          CaptionBatchDiagnosticsPanel.shiftPlus500Key,
        ]) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget);
          final rect = tester.getSize(finder);
          expect(rect.width, greaterThanOrEqualTo(48.0));
          expect(rect.height, greaterThanOrEqualTo(48.0));

          final node = tester.getSemantics(finder);
          expect(
            node.flagsCollection.isButton,
            isTrue,
            reason: 'Expected button semantics on $key',
          );
          expect(
            node.flagsCollection.isEnabled,
            ui.Tristate.isTrue,
            reason: 'Expected enabled semantics on $key',
          );
        }

        // Trigger status banner and verify liveRegion semantics
        final plus100 = find.byKey(CaptionBatchDiagnosticsPanel.shiftPlus100Key);
        await tester.ensureVisible(plus100);
        await tester.pumpAndSettle();
        await tester.tap(plus100);
        await tester.pumpAndSettle();

        final statusFinder = find.byKey(
          const Key('caption-batch-status-banner'),
        );
        expect(statusFinder, findsOneWidget);
        expect(
          tester.getSemantics(statusFinder).flagsCollection.isLiveRegion,
          isTrue,
        );
      }

      await tester.binding.setSurfaceSize(null);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'T5: honesty locks & zero burn-in remain intact and copied badge resets after batch actions',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      expect(
        CaptionBatchDiagnosticsPanel.permanentHonestyLocks,
        equals(const <String>[
          'sidecarOnlyNoBurnIn=true',
          'asrManualEditProtected=true',
          'arbitraryAssLosslessRoundtrip=false',
          'previewExportConsistent=false',
          'sixPlatformHardwareVerified=false',
          'verifiedOnLinuxOnly=true',
        ]),
      );

      final controller = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      final copyBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.copyPreviewButtonKey,
      );
      await tester.ensureVisible(copyBtn);
      await tester.pumpAndSettle();
      await tester.tap(copyBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
        findsOneWidget,
      );

      final plus100 = find.byKey(CaptionBatchDiagnosticsPanel.shiftPlus100Key);
      await tester.ensureVisible(plus100);
      await tester.pumpAndSettle();
      await tester.tap(plus100);
      await tester.pumpAndSettle();
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
        findsNothing,
      );

      // Verify zero burn-in badge still active
      expect(find.text('独立旁挂 · 零烧录'), findsOneWidget);
    },
  );

  test('T6: static Web-safe & redline guard on caption_batch_diagnostics_panel.dart', () {
    final source = File(
      'lib/caption_batch_diagnostics_panel.dart',
    ).readAsStringSync();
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
      expect(
        source.contains(forbidden),
        isFalse,
        reason: 'Forbidden token found: $forbidden',
      );
    }
  });
}
