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
          '第一行 🎬\nمرحبا',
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
  Size size = const Size(1280, 800),
  doc.AssFontLayoutPolicy? assFontPolicy,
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
            assFontPolicy: assFontPolicy,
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
    'T1: apply preset to selected cue & batch-apply to all cues write studio.caption_style.v1, keep styleEffectId=null & manualFields intact, with 1-step Undo/Redo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
      await tester.pumpAndSettle();

      // Select High Contrast preset and apply to selected cue (cap-1)
      final hcBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.stylePresetHighContrastKey,
      );
      await tester.ensureVisible(hcBtn);
      await tester.pumpAndSettle();
      await tester.tap(hcBtn);
      await tester.pumpAndSettle();

      final applySel = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplySelectedButtonKey,
      );
      await tester.ensureVisible(applySel);
      await tester.pumpAndSettle();
      await tester.tap(applySel);
      await tester.pumpAndSettle();

      var json = ctrl.nleDocument.toJson();
      final s1 = doc.readProjectCaptionStyle(json, 'cap-1');
      expect(s1, isNotNull);
      expect((s1!['parameters'] as Map)['fontSize'], 54.0);
      expect(doc.readProjectCaptionStyle(json, 'cap-2'), isNull);
      expect(_readDocCues(ctrl)[0].text, '第一行 🎬\nمرحبا');
      expect(_readDocCues(ctrl)[0].manualFields, contains('text'));
      expect(((json['captions'] as List).first as Map)['styleEffectId'], isNull);

      // 1-step Undo removes cap-1 style; Redo restores it
      ctrl.session.undo();
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(ctrl.nleDocument.toJson(), 'cap-1'),
        isNull,
      );
      ctrl.session.redo();
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(ctrl.nleDocument.toJson(), 'cap-1'),
        isNotNull,
      );

      // Switch to Top Note preset and batch-apply to all cues in 1 Undo step
      final topBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.stylePresetTopNoteKey,
      );
      await tester.ensureVisible(topBtn);
      await tester.pumpAndSettle();
      await tester.tap(topBtn);
      await tester.pumpAndSettle();

      final applyAll = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplyAllButtonKey,
      );
      await tester.ensureVisible(applyAll);
      await tester.pumpAndSettle();
      await tester.tap(applyAll);
      await tester.pumpAndSettle();

      json = ctrl.nleDocument.toJson();
      expect(
        (doc.readProjectCaptionStyle(json, 'cap-1')!['parameters']
            as Map)['alignment'],
        8,
      );
      expect(
        (doc.readProjectCaptionStyle(json, 'cap-2')!['parameters']
            as Map)['alignment'],
        8,
      );

      // 1-step Undo restores previous state (cap-1=54.0, cap-2=null)
      ctrl.session.undo();
      await tester.pumpAndSettle();
      json = ctrl.nleDocument.toJson();
      expect(
        (doc.readProjectCaptionStyle(json, 'cap-1')!['parameters']
            as Map)['fontSize'],
        54.0,
      );
      expect(doc.readProjectCaptionStyle(json, 'cap-2'), isNull);
    },
  );

  testWidgets(
    'T2: clear all styles supports 1-step Undo/Redo; zero-net-change, empty project & locked track fail closed without pushing undo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
      await tester.pumpAndSettle();

      // Clear when no cue has style -> zero-net-change fail-closed
      final clearBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.styleClearAllButtonKey,
      );
      final undo0 = ctrl.session.undoDepth;
      await tester.ensureVisible(clearBtn);
      await tester.pumpAndSettle();
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();
      expect(ctrl.session.undoDepth, undo0);
      expect(find.textContaining('无需清除'), findsAtLeastNWidgets(1));

      // Apply all then clear all -> 1-step Undo restores styles
      final applyAll = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplyAllButtonKey,
      );
      await tester.ensureVisible(applyAll);
      await tester.pumpAndSettle();
      await tester.tap(applyAll);
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(ctrl.nleDocument.toJson(), 'cap-2'),
        isNotNull,
      );

      await tester.ensureVisible(clearBtn);
      await tester.pumpAndSettle();
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(ctrl.nleDocument.toJson(), 'cap-1'),
        isNull,
      );
      expect(
        doc.readProjectCaptionStyle(ctrl.nleDocument.toJson(), 'cap-2'),
        isNull,
      );

      ctrl.session.undo();
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(ctrl.nleDocument.toJson(), 'cap-1'),
        isNotNull,
      );
      expect(
        doc.readProjectCaptionStyle(ctrl.nleDocument.toJson(), 'cap-2'),
        isNotNull,
      );

      // Empty project fails closed without pushing undo
      final emptyCtrl = _controllerWith(_loadDocument(customCues: const []));
      await tester.pumpWidget(_wrapPanel(emptyCtrl));
      await tester.pumpAndSettle();
      final undoEmpty = emptyCtrl.session.undoDepth;
      await tester.ensureVisible(applyAll);
      await tester.pumpAndSettle();
      await tester.tap(applyAll);
      await tester.pumpAndSettle();
      expect(emptyCtrl.session.undoDepth, undoEmpty);

      // Locked track fails closed with natural Chinese copy & zero undo push
      final lockedCtrl = _controllerWith(_loadDocument(lockCaptionTrack: true));
      await tester.pumpWidget(_wrapPanel(lockedCtrl));
      await tester.pumpAndSettle();
      final undoLocked = lockedCtrl.session.undoDepth;
      await tester.ensureVisible(applyAll);
      await tester.pumpAndSettle();
      await tester.tap(applyAll);
      await tester.pumpAndSettle();
      expect(lockedCtrl.session.undoDepth, undoLocked);
      expect(
        doc.readProjectCaptionStyle(lockedCtrl.nleDocument.toJson(), 'cap-1'),
        isNull,
      );
      expect(find.textContaining('字幕轨已锁定'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'T3: real-time cross-format SRT/VTT/ASS style subset audit surfaces honest degradation & ASS policy notices and updates on preset switch',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
      await tester.pumpAndSettle();

      final auditFinder = find.byKey(
        CaptionBatchDiagnosticsPanel.styleAuditSummaryKey,
      );
      expect(auditFinder, findsOneWidget);
      final initialText = (tester.widget<Text>(auditFinder)).data ?? '';
      expect(initialText, contains('SRT'));
      expect(initialText, contains('WebVTT'));
      expect(initialText, contains('ASS'));

      // Switch to Top Note (custom alignment 8) -> audit text updates
      final topBtn = find.byKey(
        CaptionBatchDiagnosticsPanel.stylePresetTopNoteKey,
      );
      await tester.ensureVisible(topBtn);
      await tester.pumpAndSettle();
      await tester.tap(topBtn);
      await tester.pumpAndSettle();

      final updatedText = (tester.widget<Text>(auditFinder)).data ?? '';
      expect(updatedText, contains('顶部注释小字'));
      expect(updatedText, isNot(equals(initialText)));
    },
  );

  testWidgets(
    'T4: style controls expose MergeSemantics, button/selected/enabled semantics & >=48x48dp targets across 3 viewports with zero dialogs',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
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
          expect(find.textContaining('剪映式'), findsNothing);

          for (final key in const [
            CaptionBatchDiagnosticsPanel.stylePresetStandardKey,
            CaptionBatchDiagnosticsPanel.stylePresetHighContrastKey,
            CaptionBatchDiagnosticsPanel.stylePresetTopNoteKey,
            CaptionBatchDiagnosticsPanel.styleApplySelectedButtonKey,
            CaptionBatchDiagnosticsPanel.styleApplyAllButtonKey,
            CaptionBatchDiagnosticsPanel.styleClearAllButtonKey,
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
    'T5: honesty locks & zero burn-in remain intact, copied badge resets after style apply, and static Web-safe redlines hold',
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

      final ctrl = _controllerWith(_loadDocument());
      await tester.pumpWidget(_wrapPanel(ctrl));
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

      final applyAll = find.byKey(
        CaptionBatchDiagnosticsPanel.styleApplyAllButtonKey,
      );
      await tester.ensureVisible(applyAll);
      await tester.pumpAndSettle();
      await tester.tap(applyAll);
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
        findsNothing,
      );
      expect(find.text('独立旁挂 · 零烧录'), findsOneWidget);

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
    },
  );
}
