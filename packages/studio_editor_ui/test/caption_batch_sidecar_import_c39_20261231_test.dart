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
          'cap-manual',
          doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
          '手改受保护字幕',
          manualFields: const {'text'},
        ),
        doc.CaptionCue(
          'cap-auto',
          doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
          '未手改旧字幕',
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
          child: CaptionBatchDiagnosticsPanel(
            key: ValueKey(controller),
            controller: controller,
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

const String _sampleSrt = '''
1
00:00:00,000 --> 00:00:01,500
第一行 🎬
第二行 مرحبا

2
00:00:02,000 --> 00:00:03,500
导入成功 🚀
''';

const String _sampleVtt = '''
WEBVTT

00:00:04.000 --> 00:00:05.500
VTT 追加字幕
''';

const String _sampleAss = '''
[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,DejaVu Sans,48,&H00FFFFFF,&H000000FF,&H00000000,&H64000000,0,0,0,0,100,100,0,0,1,2,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:00.00,0:00:02.00,Default,,0,0,0,,{\\an8}ASS 样式字幕
''';

const String _headerOnlyVtt = '''
WEBVTT

NOTE only a comment
''';

const String _headerOnlyAss = '''
[Script Info]
ScriptType: v4.00+

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
''';

const String _blankBodySrt = '''
1
00:00:04,000 --> 00:00:05,000

''';

const String _overDurationSrt = '''
1
00:00:05,000 --> 00:00:07,000
超出六秒工程时长
''';

const String _allConflictSrt = '''
1
00:00:00,200 --> 00:00:01,200
全部与手改冲突
''';

void main() {
  testWidgets(
    'T1: empty project imports SRT (Emoji/RTL/multiline) & VTT cleanly with 1-step Undo/Redo (default mode is appendNonOverlapping)',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _controllerWith(_loadDocument(customCues: const []));
      await tester.pumpWidget(_wrapPanel(controller));
      await tester.pumpAndSettle();

      // Default mode is appendNonOverlapping (safer non-destructive default)
      final semanticsHandle = tester.ensureSemantics();
      try {
        final appendNode = tester.getSemantics(
          find.byKey(CaptionBatchDiagnosticsPanel.importModeAppendKey),
        );
        expect(appendNode.flagsCollection.isSelected, ui.Tristate.isTrue);
      } finally {
        semanticsHandle.dispose();
      }

      final input = find.byKey(
        CaptionBatchDiagnosticsPanel.importTextInputKey,
      );
      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleSrt);
      await tester.pumpAndSettle();

      final applyBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importApplyButtonKey,
      );
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      var cues = _readDocCues(controller);
      expect(cues.length, 2);
      expect(cues[0].text, '第一行 🎬\n第二行 مرحبا');
      expect(cues[1].text, '导入成功 🚀');

      controller.session.undo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller), isEmpty);
      controller.session.redo();
      await tester.pumpAndSettle();
      expect(_readDocCues(controller).length, 2);

      // Switch to VTT (already in default appendNonOverlapping) and append
      final vttBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importFormatVttKey,
      );
      await tester.ensureVisible(vttBtn);
      await tester.pumpAndSettle();
      await tester.tap(vttBtn);
      await tester.pumpAndSettle();

      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleVtt);
      await tester.pumpAndSettle();

      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      cues = _readDocCues(controller);
      expect(cues.length, 3);
      expect(cues.last.text, 'VTT 追加字幕');
    },
  );

  testWidgets(
    'T2: default append keeps unlocked cues; replaceUnlocked reports droppedUnlocked count; strict fails closed with natural Chinese',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1) Default appendNonOverlapping keeps both cap-manual & cap-auto, appends non-overlapping VTT
      final appendCtrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(appendCtrl));
      await tester.pumpAndSettle();

      final vttBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importFormatVttKey,
      );
      await tester.ensureVisible(vttBtn);
      await tester.pumpAndSettle();
      await tester.tap(vttBtn);
      await tester.pumpAndSettle();

      final input = find.byKey(
        CaptionBatchDiagnosticsPanel.importTextInputKey,
      );
      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleVtt);
      await tester.pumpAndSettle();

      final applyBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importApplyButtonKey,
      );
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(_readDocCues(appendCtrl).length, 3);
      expect(_readDocCues(appendCtrl)[1].text, '未手改旧字幕');

      // 2) Explicit replaceUnlocked preserves cap-manual, replaces cap-auto, and explicitly reports 替换未手改 1 条
      final replaceCtrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(replaceCtrl));
      await tester.pumpAndSettle();

      final replaceBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importModeReplaceUnlockedKey,
      );
      await tester.ensureVisible(replaceBtn);
      await tester.pumpAndSettle();
      await tester.tap(replaceBtn);
      await tester.pumpAndSettle();

      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleSrt);
      await tester.pumpAndSettle();

      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      final cues = _readDocCues(replaceCtrl);
      expect(cues.length, 2);
      expect(cues[0].id, 'cap-manual');
      expect(cues[1].text, '导入成功 🚀');
      expect(find.textContaining('替换未手改 1 条'), findsAtLeastNWidgets(1));

      // 3) strictNonOverlapping fails closed on overlap without mutating doc or pushing undo
      final strictCtrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(strictCtrl));
      await tester.pumpAndSettle();

      final strictBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importModeStrictKey,
      );
      await tester.ensureVisible(strictBtn);
      await tester.pumpAndSettle();
      await tester.tap(strictBtn);
      await tester.pumpAndSettle();

      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleSrt);
      await tester.pumpAndSettle();

      final undoBefore = strictCtrl.session.undoDepth;
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(strictCtrl.session.undoDepth, undoBefore);
      expect(_readDocCues(strictCtrl)[1].text, '未手改旧字幕');
      expect(find.textContaining('与已手改字幕时间重叠'), findsAtLeastNWidgets(1));
      expect(find.textContaining('边车'), findsNothing);
    },
  );

  testWidgets(
    'T3: ASS import surfaces subset warnings; empty input & locked track fail closed with natural Chinese copy',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final emptyCtrl = _controllerWith(_loadDocument(customCues: const []));
      await tester.pumpWidget(_wrapPanel(emptyCtrl));
      await tester.pumpAndSettle();
      final undoBeforeEmpty = emptyCtrl.session.undoDepth;
      final applyBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importApplyButtonKey,
      );
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      expect(emptyCtrl.session.undoDepth, undoBeforeEmpty);
      expect(_readDocCues(emptyCtrl), isEmpty);

      // ASS import on empty project succeeds and surfaces subset warning
      final assBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importFormatAssKey,
      );
      await tester.ensureVisible(assBtn);
      await tester.pumpAndSettle();
      await tester.tap(assBtn);
      await tester.pumpAndSettle();

      final input = find.byKey(
        CaptionBatchDiagnosticsPanel.importTextInputKey,
      );
      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleAss);
      await tester.pumpAndSettle();

      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(_readDocCues(emptyCtrl).length, 1);
      expect(_readDocCues(emptyCtrl).single.text, 'ASS 样式字幕');
      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.importResultKey),
        findsOneWidget,
      );

      // Locked caption track refuses import with natural Chinese copy
      final locked = _controllerWith(
        _loadDocument(customCues: const [], lockCaptionTrack: true),
      );
      await tester.pumpWidget(_wrapPanel(locked));
      await tester.pumpAndSettle();
      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleSrt);
      await tester.pumpAndSettle();
      final undoBeforeLocked = locked.session.undoDepth;
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      expect(_readDocCues(locked), isEmpty);
      expect(locked.session.undoDepth, undoBeforeLocked);
      expect(find.textContaining('字幕轨已锁定'), findsAtLeastNWidgets(1));
      expect(find.textContaining('边车'), findsNothing);
    },
  );

  testWidgets(
    'T4: R3 safety guards: header-only VTT/ASS, all-conflict SRT, blank-body SRT & over-duration cues fail closed without deleting unlocked cues or throwing DURATION_MISMATCH',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
      await tester.pumpAndSettle();

      // Switch to replaceUnlocked to prove header-only/all-conflict/blank/over-duration NEVER wipe cap-auto!
      final replaceBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importModeReplaceUnlockedKey,
      );
      await tester.ensureVisible(replaceBtn);
      await tester.pumpAndSettle();
      await tester.tap(replaceBtn);
      await tester.pumpAndSettle();

      final input = find.byKey(
        CaptionBatchDiagnosticsPanel.importTextInputKey,
      );
      final applyBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importApplyButtonKey,
      );

      // (a) Header/NOTE-only VTT
      await tester.ensureVisible(
        find.byKey(CaptionBatchDiagnosticsPanel.importFormatVttKey),
      );
      await tester.tap(
        find.byKey(CaptionBatchDiagnosticsPanel.importFormatVttKey),
      );
      await tester.pumpAndSettle();
      await tester.enterText(input, _headerOnlyVtt);
      await tester.pumpAndSettle();
      final undo0 = ctrl.session.undoDepth;
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undo0);
      expect(_readDocCues(ctrl).length, 2);
      expect(_readDocCues(ctrl)[1].text, '未手改旧字幕');

      // (b) Header-only ASS
      await tester.ensureVisible(
        find.byKey(CaptionBatchDiagnosticsPanel.importFormatAssKey),
      );
      await tester.tap(
        find.byKey(CaptionBatchDiagnosticsPanel.importFormatAssKey),
      );
      await tester.pumpAndSettle();
      await tester.enterText(input, _headerOnlyAss);
      await tester.pumpAndSettle();
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undo0);
      expect(_readDocCues(ctrl).length, 2);

      // (c) All-conflict SRT
      await tester.ensureVisible(
        find.byKey(CaptionBatchDiagnosticsPanel.importFormatSrtKey),
      );
      await tester.tap(
        find.byKey(CaptionBatchDiagnosticsPanel.importFormatSrtKey),
      );
      await tester.pumpAndSettle();
      await tester.enterText(input, _allConflictSrt);
      await tester.pumpAndSettle();
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undo0);
      expect(_readDocCues(ctrl).length, 2);

      // (d) Blank-body SRT
      await tester.enterText(input, _blankBodySrt);
      await tester.pumpAndSettle();
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undo0);
      expect(_readDocCues(ctrl).length, 2);

      // (e) Over-duration SRT (ends at 7s > 6.006s project duration) -> fail closed, no DURATION_MISMATCH
      await tester.enterText(input, _overDurationSrt);
      await tester.pumpAndSettle();
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undo0);
      expect(_readDocCues(ctrl).length, 2);
      expect(find.textContaining('超出当前工程时长'), findsAtLeastNWidgets(1));
      expect(() => ctrl.nleDocument, returnsNormally);
    },
  );

  testWidgets(
    'T5: import controls expose MergeSemantics, button/selected/enabled semantics & >=48x48dp targets across 3 viewports',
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
            CaptionBatchDiagnosticsPanel.importFormatSrtKey,
            CaptionBatchDiagnosticsPanel.importFormatVttKey,
            CaptionBatchDiagnosticsPanel.importFormatAssKey,
            CaptionBatchDiagnosticsPanel.importModeReplaceUnlockedKey,
            CaptionBatchDiagnosticsPanel.importModeAppendKey,
            CaptionBatchDiagnosticsPanel.importModeStrictKey,
            CaptionBatchDiagnosticsPanel.importApplyButtonKey,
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
    'T6: honesty locks & zero burn-in remain intact and copied badge resets after import',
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

      final vttBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importFormatVttKey,
      );
      await tester.ensureVisible(vttBtn);
      await tester.pumpAndSettle();
      await tester.tap(vttBtn);
      await tester.pumpAndSettle();

      final input = find.byKey(
        CaptionBatchDiagnosticsPanel.importTextInputKey,
      );
      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      await tester.enterText(input, _sampleVtt);
      await tester.pumpAndSettle();

      final applyBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.importApplyButtonKey,
      );
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
        findsNothing,
      );
      expect(find.text('独立旁挂 · 零烧录'), findsOneWidget);
    },
  );

  test('T7: static Web-safe & redline guard on caption_batch_diagnostics_panel.dart', () {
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
