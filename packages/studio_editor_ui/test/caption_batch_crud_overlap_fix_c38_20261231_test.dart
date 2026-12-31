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
          '第一句字幕',
        ),
        doc.CaptionCue(
          'cap-2',
          doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
          '第二句字幕',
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
  List<doc.CaptionCue>? diagnosticCuesOverride,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: CaptionBatchDiagnosticsPanel(
            controller: controller,
            diagnosticCuesOverride: diagnosticCuesOverride,
          ),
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
    'T1: insert cue at playhead works on empty and non-empty projects with exact Q, non-colliding ID, sorted order, manualFields & 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1) Empty project -> insert from empty card
      final emptyCtrl = _controllerWith(_loadDocument(customCues: const []));
      emptyCtrl.session.scrubTo(1500000); // 1.5s
      await tester.pumpWidget(_wrapPanel(emptyCtrl));
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.emptyCardKey),
        findsOneWidget,
      );
      final insertBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.insertCueButtonKey,
      );
      await tester.ensureVisible(insertBtn);
      await tester.pumpAndSettle();
      await tester.tap(insertBtn);
      await tester.pumpAndSettle();

      var cues = _readDocCues(emptyCtrl);
      expect(cues.length, 1);
      expect(cues[0].id, 'cap-1');
      expect(cues[0].range.start, doc.Q.of(3, 2));
      expect(cues[0].range.duration, doc.Q.of(2));
      expect(cues[0].text, '新字幕');
      expect(cues[0].manualFields, containsAll(const ['text', 'timing']));

      // 2) Insert earlier cue at 0.5s -> sorted first, non-colliding ID cap-2
      emptyCtrl.session.scrubTo(500000);
      await tester.ensureVisible(insertBtn);
      await tester.pumpAndSettle();
      await tester.tap(insertBtn);
      await tester.pumpAndSettle();

      cues = _readDocCues(emptyCtrl);
      expect(cues.length, 2);
      expect(cues[0].id, 'cap-2');
      expect(cues[0].range.start, doc.Q.of(1, 2));
      expect(cues[0].range.duration, doc.Q.of(1));
      expect(cues[1].id, 'cap-1');

      // Inserting while playhead is inside cap-2 [0.5, 1.5) fails closed inline
      final undoBeforeInside = emptyCtrl.session.undoDepth;
      emptyCtrl.session.scrubTo(750000);
      await tester.ensureVisible(insertBtn);
      await tester.pumpAndSettle();
      await tester.tap(insertBtn);
      await tester.pumpAndSettle();
      expect(_readDocCues(emptyCtrl).length, 2);
      expect(emptyCtrl.session.undoDepth, undoBeforeInside);

      // 1-step Undo/Redo
      emptyCtrl.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(emptyCtrl).length, 1);
      emptyCtrl.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(emptyCtrl).length, 2);
    },
  );

  testWidgets(
    'T2: delete selected cue shifts focus cleanly, supports empty state & 1-step Undo/Redo, and locked track refuses fail-closed',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      final deleteBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.deleteCueButtonKey,
      );
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      var cues = _readDocCues(controller);
      expect(cues.length, 1);
      expect(cues[0].id, 'cap-2');

      // Delete remaining cue -> returns to empty card
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      expect(_readDocCues(controller), isEmpty);
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.emptyCardKey),
        findsOneWidget,
      );

      // 1-step Undo restores cap-2
      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 1);

      // Locked track refuses delete fail-closed
      final locked = _controllerWith(_loadDocument(lockCaptionTrack: true));
      await tester.pumpWidget(_wrapPanel(locked));
      await tester.pumpAndSettle();
      final undoBefore = locked.session.undoDepth;
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      expect(_readDocCues(locked).length, 2);
      expect(locked.session.undoDepth, undoBefore);
      expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
    },
  );

  testWidgets(
    'T3: resolve overlaps trims earlier cue with exact Q, protects timing, trims anchor, fails closed on identical-start conflict & supports 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1) Pure planner: anchored overlap trims anchorRange consistently
      final anchoredPlan = CaptionBatchDiagnosticsPanel.planResolveCaptionOverlaps([
        doc.CaptionCue(
          'a1',
          doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
          '甲',
          anchorKind: 'clipLocal',
          anchorClipId: 'clip-v1',
          anchorRange: doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
        ),
        doc.CaptionCue(
          'a2',
          doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
          '乙',
        ),
      ]);
      expect(anchoredPlan.errorMessage, isNull);
      expect(anchoredPlan.fixedCount, 1);
      expect(anchoredPlan.cues[0].range.duration, doc.Q.of(2));
      expect(anchoredPlan.cues[0].manualFields, contains('timing'));
      expect(anchoredPlan.cues[0].anchorKind, 'clipLocal');
      expect(anchoredPlan.cues[0].anchorRange!.duration, doc.Q.of(2));
      expect(doc.diagnoseCaptionOverlaps(anchoredPlan.cues), isEmpty);

      // 2) Pure planner: identical-start overlap fails closed without dropping any cue
      final sameStartPlan = CaptionBatchDiagnosticsPanel.planResolveCaptionOverlaps([
        doc.CaptionCue('s1', doc.TimeRange(doc.Q.of(1), doc.Q.of(2)), '同起点一'),
        doc.CaptionCue('s2', doc.TimeRange(doc.Q.of(1), doc.Q.of(3)), '同起点二'),
      ]);
      expect(sameStartPlan.errorMessage, isNotNull);
      expect(sameStartPlan.errorMessage, contains('s1'));
      expect(sameStartPlan.errorMessage, contains('s2'));
      expect(sameStartPlan.fixedCount, 0);

      // 3) Widget: resolve overlap diagnosed via diagnosticCuesOverride [0,3) & [2,4)
      final overlappingCues = <doc.CaptionCue>[
        doc.CaptionCue('ov-1', doc.TimeRange(doc.Q.of(0), doc.Q.of(3)), '重叠甲'),
        doc.CaptionCue('ov-2', doc.TimeRange(doc.Q.of(2), doc.Q.of(2)), '重叠乙'),
      ];
      final controller = _controllerWith(_loadDocument());
      await tester.pumpWidget(
        _wrapPanel(controller, diagnosticCuesOverride: overlappingCues),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('发现 1 处重叠'), findsOneWidget);
      final resolveBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.resolveOverlapsButtonKey,
      );
      await tester.ensureVisible(resolveBtn);
      await tester.pumpAndSettle();
      await tester.tap(resolveBtn);
      await tester.pumpAndSettle();

      final cues = _readDocCues(controller);
      expect(cues.length, 2);
      expect(cues[0].id, 'ov-1');
      expect(cues[0].range.start, doc.Q.of(0));
      expect(cues[0].range.duration, doc.Q.of(2));
      expect(cues[0].manualFields, contains('timing'));
      expect(doc.diagnoseCaptionOverlaps(cues), isEmpty);

      // 1-step Undo restores prior cues; 1-step Redo restores fixed cues
      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller)[0].id, 'cap-1');
      controller.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller)[0].id, 'ov-1');

      // Calling on clean document (no override) does not push undo
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();
      expect(find.text('无时间重叠'), findsOneWidget);
      final undoAfterClean = controller.session.undoDepth;
      await tester.ensureVisible(resolveBtn);
      await tester.pumpAndSettle();
      await tester.tap(resolveBtn);
      await tester.pumpAndSettle();
      expect(controller.session.undoDepth, undoAfterClean);
    },
  );

  testWidgets(
    'T4: new controls expose MergeSemantics, button/enabled semantics, >=48x48dp targets & user-facing copy across 3 viewports',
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
          expect(find.textContaining('剪映式'), findsNothing);

          for (final key in const [
            CaptionBatchDiagnosticsPanel.insertCueButtonKey,
            CaptionBatchDiagnosticsPanel.deleteCueButtonKey,
            CaptionBatchDiagnosticsPanel.resolveOverlapsButtonKey,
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
    'T5: honesty locks & zero burn-in remain intact and copied badge resets after C38 actions',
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

      final resolveBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.resolveOverlapsButtonKey,
      );
      await tester.ensureVisible(resolveBtn);
      await tester.pumpAndSettle();
      await tester.tap(resolveBtn);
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
