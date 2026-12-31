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

doc.ProjectDocument _loadDocument({
  List<doc.CaptionCue>? customCues,
  bool lockCaptionTrack = false,
}) {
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
    'locked': lockCaptionTrack,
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
          doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
          '第一行 🎬\n第二行 مرحبا',
        ),
        doc.CaptionCue(
          'cap-2',
          doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
          '单行字幕 🚀 بالعالم',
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
    'T1: split uses playhead inside cue or midpoint outside, splits multiline text cleanly, preserves Emoji/RTL & supports 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _controllerWith(_loadDocument());
      // Playhead at 0.5s (500000us), strictly inside cap-1 [0, 2)
      controller.session.scrubTo(500000);
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      final splitBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.splitCueButtonKey,
      );
      await tester.ensureVisible(splitBtn);
      await tester.pumpAndSettle();
      await tester.tap(splitBtn);
      await tester.pumpAndSettle();

      var cues = _readDocCues(controller);
      expect(cues.length, 3);
      expect(cues[0].id, 'cap-1');
      expect(cues[0].range.start, doc.Q.of(0));
      expect(cues[0].range.duration, doc.Q.of(1, 2));
      expect(cues[0].text, '第一行 🎬');
      expect(cues[1].id, 'cap-1-p2');
      expect(cues[1].range.start, doc.Q.of(1, 2));
      expect(cues[1].range.duration, doc.Q.of(3, 2));
      expect(cues[1].text, '第二行 مرحبا');

      // 1-step Undo restores original 2 cues
      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 2);
      expect(_readDocCues(controller)[0].text, '第一行 🎬\n第二行 مرحبا');

      // 1-step Redo restores split
      controller.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 3);

      // Select single-line Emoji/RTL cue cap-2 [2, 4) while playhead is at 0.5s (outside) -> midpoint 3.0s, intact text
      final row2 = find.byKey(const Key('caption-batch-row-cap-2'));
      await tester.ensureVisible(row2);
      await tester.pumpAndSettle();
      await tester.tap(row2);
      await tester.pumpAndSettle();

      await tester.ensureVisible(splitBtn);
      await tester.pumpAndSettle();
      await tester.tap(splitBtn);
      await tester.pumpAndSettle();

      cues = _readDocCues(controller);
      expect(cues.length, 4);
      expect(cues[2].id, 'cap-2');
      expect(cues[2].range.start, doc.Q.of(2));
      expect(cues[2].range.duration, doc.Q.of(1));
      expect(cues[2].text, '单行字幕 🚀 بالعالم');
      expect(cues[3].id, 'cap-2-p2');
      expect(cues[3].range.start, doc.Q.of(3));
      expect(cues[3].range.duration, doc.Q.of(1));
      expect(cues[3].text, '单行字幕 🚀 بالعالم');
    },
  );

  testWidgets(
    'T2: split marks manualFields for ASR protection and locked caption track refuses split fail-closed',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final unlocked = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(unlocked));
      await tester.pumpAndSettle();

      final splitBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.splitCueButtonKey,
      );
      await tester.ensureVisible(splitBtn);
      await tester.pumpAndSettle();
      await tester.tap(splitBtn);
      await tester.pumpAndSettle();

      final cues = _readDocCues(unlocked);
      expect(cues[0].manualFields, containsAll(const ['timing', 'text']));
      expect(cues[1].manualFields, containsAll(const ['timing', 'text']));

      // Locked track refuses split with zero mutation
      final locked = _controllerWith(_loadDocument(lockCaptionTrack: true));
      await tester.pumpWidget(_wrapPanel(locked));
      await tester.pumpAndSettle();

      final initialUndo = locked.session.undoDepth;
      await tester.ensureVisible(splitBtn);
      await tester.pumpAndSettle();
      await tester.tap(splitBtn);
      await tester.pumpAndSettle();

      expect(_readDocCues(locked).length, 2);
      expect(locked.session.undoDepth, initialUndo);
      expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
    },
  );

  testWidgets(
    'T3: merge with next cue combines time & text with manualFields, fails closed on last cue & supports 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      // Merge cap-1 with cap-2
      final mergeBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.mergeNextCueButtonKey,
      );
      await tester.ensureVisible(mergeBtn);
      await tester.pumpAndSettle();
      await tester.tap(mergeBtn);
      await tester.pumpAndSettle();

      var cues = _readDocCues(controller);
      expect(cues.length, 1);
      expect(cues[0].id, 'cap-1');
      expect(cues[0].range.start, doc.Q.of(0));
      expect(cues[0].range.duration, doc.Q.of(4));
      expect(cues[0].text, '第一行 🎬\n第二行 مرحبا\n单行字幕 🚀 بالعالم');
      expect(cues[0].manualFields, containsAll(const ['text', 'timing']));

      // Merging when selected cue is already the last cue fails closed without pushing undo
      final undoAfterMerge = controller.session.undoDepth;
      await tester.ensureVisible(mergeBtn);
      await tester.pumpAndSettle();
      await tester.tap(mergeBtn);
      await tester.pumpAndSettle();
      expect(controller.session.undoDepth, undoAfterMerge);
      expect(_readDocCues(controller).length, 1);

      // 1-step Undo restores both cues
      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 2);

      // 1-step Redo restores merged cue
      controller.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 1);
    },
  );

  testWidgets(
    'T4: split & merge controls expose MergeSemantics, button/enabled semantics & >=48x48dp touch targets across 3 viewports',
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
            CaptionBatchDiagnosticsPanel.splitCueButtonKey,
            CaptionBatchDiagnosticsPanel.mergeNextCueButtonKey,
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            final rect = tester.getSize(finder);
            expect(rect.width, greaterThanOrEqualTo(48.0));
            expect(rect.height, greaterThanOrEqualTo(48.0));
            final node = tester.getSemantics(finder);
            expect(node.flagsCollection.isButton, isTrue);
            expect(node.flagsCollection.isEnabled, ui.Tristate.isTrue);
          }
        }
        await tester.binding.setSurfaceSize(null);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'T5: honesty locks & zero burn-in remain intact and copied badge resets after split/merge',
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

      final splitBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.splitCueButtonKey,
      );
      await tester.ensureVisible(splitBtn);
      await tester.pumpAndSettle();
      await tester.tap(splitBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
        findsNothing,
      );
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
      expect(source.contains(forbidden), isFalse);
    }
  });
}
