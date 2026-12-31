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
          '今天天气真不错',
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
    'T1: split uses playhead/midpoint, splits CJK/English/Emoji/combining/RTL proportionally without duplication, merges back cleanly & supports 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1) Pure planner checks for single-line CJK, English word boundary, Emoji ZWJ + combining + RTL, and 1-grapheme fail-closed
      final cjkCue = doc.CaptionCue(
        'cjk-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
        '今天天气真不错',
      );
      final cjkSplit = CaptionBatchDiagnosticsPanel.planSplitSelectedCue(
        [cjkCue],
        targetId: 'cjk-1',
        playhead: doc.Q.of(1),
      );
      expect(cjkSplit.errorMessage, isNull);
      expect(cjkSplit.cues.length, 2);
      expect(cjkSplit.cues[0].text, isNot(cjkSplit.cues[1].text));
      expect(cjkSplit.cues[0].text + cjkSplit.cues[1].text, '今天天气真不错');
      final cjkMerged = CaptionBatchDiagnosticsPanel.planMergeWithNextCue(
        cjkSplit.cues,
        targetId: 'cjk-1',
      );
      expect(cjkMerged.errorMessage, isNull);
      expect(cjkMerged.cues.single.text, '今天天气真不错');

      final enCue = doc.CaptionCue(
        'en-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
        'Hello world again',
      );
      final enSplit = CaptionBatchDiagnosticsPanel.planSplitSelectedCue(
        [enCue],
        targetId: 'en-1',
        playhead: doc.Q.of(1),
      );
      expect(enSplit.errorMessage, isNull);
      expect(enSplit.cues[0].text, 'Hello');
      expect(enSplit.cues[1].text, 'world again');
      final enMerged = CaptionBatchDiagnosticsPanel.planMergeWithNextCue(
        enSplit.cues,
        targetId: 'en-1',
      );
      expect(enMerged.errorMessage, isNull);
      expect(enMerged.cues.single.text, 'Hello world again');

      const emojiRtlText = 'مرحبا 👨‍👩‍👧‍👦 e\u0301 بالعالم';
      final rtlCue = doc.CaptionCue(
        'rtl-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(4)),
        emojiRtlText,
      );
      final rtlSplit = CaptionBatchDiagnosticsPanel.planSplitSelectedCue(
        [rtlCue],
        targetId: 'rtl-1',
        playhead: doc.Q.of(2),
      );
      expect(rtlSplit.errorMessage, isNull);
      expect(rtlSplit.cues[0].text, contains('👨‍👩‍👧‍👦'));
      expect(rtlSplit.cues[1].text, contains('بالعالم'));
      final rtlMerged = CaptionBatchDiagnosticsPanel.planMergeWithNextCue(
        rtlSplit.cues,
        targetId: 'rtl-1',
      );
      expect(rtlMerged.errorMessage, isNull);
      expect(rtlMerged.cues.single.text, emojiRtlText);

      // Single grapheme cluster (ZWJ family emoji = 1 grapheme) fails closed with inline hint
      final oneGrapheme = doc.CaptionCue(
        'one-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
        '👨‍👩‍👧‍👦',
      );
      final oneSplit = CaptionBatchDiagnosticsPanel.planSplitSelectedCue(
        [oneGrapheme],
        targetId: 'one-1',
        playhead: doc.Q.of(1),
      );
      expect(oneSplit.errorMessage, isNotNull);
      expect(oneSplit.cues.length, 1);

      // 2) Widget interaction: playhead split + 1-step Undo/Redo + user-facing label
      final controller = _controllerWith(_loadDocument());
      controller.session.scrubTo(500000);
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      expect(find.text('字幕拆分与合并：'), findsOneWidget);
      expect(find.textContaining('剪映式'), findsNothing);

      final splitBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.splitCueButtonKey,
      );
      await tester.ensureVisible(splitBtn);
      await tester.pumpAndSettle();
      await tester.tap(splitBtn);
      await tester.pumpAndSettle();

      final cues = _readDocCues(controller);
      expect(cues.length, 3);
      expect(cues[0].id, 'cap-1');
      expect(cues[0].range.start, doc.Q.of(0));
      expect(cues[0].range.duration, doc.Q.of(1, 2));
      expect(cues[0].text, '第一行 🎬');
      expect(cues[1].id, 'cap-1-p2');
      expect(cues[1].range.start, doc.Q.of(1, 2));
      expect(cues[1].range.duration, doc.Q.of(3, 2));
      expect(cues[1].text, '第二行 مرحبا');

      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 2);
      expect(_readDocCues(controller)[0].text, '第一行 🎬\n第二行 مرحبا');

      controller.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 3);
    },
  );

  testWidgets(
    'T2: split marks manualFields for ASR protection, single-grapheme & locked track refuse split fail-closed',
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

      // Single-grapheme cue in widget refuses split inline with zero undo push
      final singleChar = _controllerWith(
        _loadDocument(
          customCues: [
            doc.CaptionCue('cap-one', doc.TimeRange(doc.Q.of(0), doc.Q.of(2)), '🎬'),
          ],
        ),
      );
      await tester.pumpWidget(_wrapPanel(singleChar));
      await tester.pumpAndSettle();
      final undoBeforeOne = singleChar.session.undoDepth;
      await tester.ensureVisible(splitBtn);
      await tester.pumpAndSettle();
      await tester.tap(splitBtn);
      await tester.pumpAndSettle();
      expect(_readDocCues(singleChar).length, 1);
      expect(singleChar.session.undoDepth, undoBeforeOne);
      expect(find.textContaining('字素'), findsOneWidget);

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
    'T3: merge combines time/text/manualFields, expands same anchor or falls back to absolute, blocks >4096 chars inline & supports 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1) Same clipLocal anchor expands anchorRange
      final sameAnchor = CaptionBatchDiagnosticsPanel.planMergeWithNextCue(
        [
          doc.CaptionCue(
            'a1',
            doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
            '前半句',
            anchorKind: 'clipLocal',
            anchorClipId: 'clip-v1',
            anchorRange: doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
          ),
          doc.CaptionCue(
            'a2',
            doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
            '后半句',
            anchorKind: 'clipLocal',
            anchorClipId: 'clip-v1',
            anchorRange: doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
          ),
        ],
        targetId: 'a1',
      );
      expect(sameAnchor.errorMessage, isNull);
      expect(sameAnchor.cues.single.anchorKind, 'clipLocal');
      expect(sameAnchor.cues.single.anchorClipId, 'clip-v1');
      expect(sameAnchor.cues.single.anchorRange!.start, doc.Q.of(0));
      expect(sameAnchor.cues.single.anchorRange!.duration, doc.Q.of(4));

      // 2) Different clip anchors fall back to absolute with null clipId/range
      final diffAnchor = CaptionBatchDiagnosticsPanel.planMergeWithNextCue(
        [
          doc.CaptionCue(
            'b1',
            doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
            '第一段',
            anchorKind: 'clipLocal',
            anchorClipId: 'clip-v1',
            anchorRange: doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
          ),
          doc.CaptionCue(
            'b2',
            doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
            '第二段',
            anchorKind: 'clipLocal',
            anchorClipId: 'clip-v2',
            anchorRange: doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
          ),
        ],
        targetId: 'b1',
      );
      expect(diffAnchor.errorMessage, isNull);
      expect(diffAnchor.cues.single.anchorKind, 'absolute');
      expect(diffAnchor.cues.single.anchorClipId, isNull);
      expect(diffAnchor.cues.single.anchorRange, isNull);

      // 3) Merge > 4096 chars fails closed inline without throwing or pushing undo
      final overLimitController = _controllerWith(
        _loadDocument(
          customCues: [
            doc.CaptionCue(
              'long-1',
              doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
              'a' * 3000,
            ),
            doc.CaptionCue(
              'long-2',
              doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
              'b' * 2000,
            ),
          ],
        ),
      );
      await tester.pumpWidget(_wrapPanel(overLimitController));
      await tester.pumpAndSettle();
      final undoBeforeLong = overLimitController.session.undoDepth;
      final mergeBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.mergeNextCueButtonKey,
      );
      await tester.ensureVisible(mergeBtn);
      await tester.pumpAndSettle();
      await tester.tap(mergeBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_readDocCues(overLimitController).length, 2);
      expect(overLimitController.session.undoDepth, undoBeforeLong);
      expect(find.textContaining('4096'), findsOneWidget);

      // 4) Normal widget merge + last-cue fail-closed + 1-step Undo/Redo
      final controller = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      await tester.ensureVisible(mergeBtn);
      await tester.pumpAndSettle();
      await tester.tap(mergeBtn);
      await tester.pumpAndSettle();

      final cues = _readDocCues(controller);
      expect(cues.length, 1);
      expect(cues[0].id, 'cap-1');
      expect(cues[0].range.start, doc.Q.of(0));
      expect(cues[0].range.duration, doc.Q.of(4));
      expect(cues[0].text, '第一行 🎬\n第二行 مرحبا\n今天天气真不错');
      expect(cues[0].manualFields, containsAll(const ['text', 'timing']));

      final undoAfterMerge = controller.session.undoDepth;
      await tester.ensureVisible(mergeBtn);
      await tester.pumpAndSettle();
      await tester.tap(mergeBtn);
      await tester.pumpAndSettle();
      expect(controller.session.undoDepth, undoAfterMerge);
      expect(_readDocCues(controller).length, 1);

      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 2);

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
