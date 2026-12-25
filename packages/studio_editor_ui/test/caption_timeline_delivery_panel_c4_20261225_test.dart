import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_timeline_delivery_panel.dart';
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

doc.ProjectDocument _loadBaseDocument({
  bool emptyCaptions = false,
  bool includeShortCue = false,
  bool lockCaptionTrack = false,
  bool multiScript = false,
}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'n': '15', 'd': 1};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '15',
    'd': 1,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '15',
    'd': 1,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '15', 'd': 1};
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

  if (emptyCaptions) {
    raw['captions'] = <Object>[];
  } else if (includeShortCue) {
    raw['captions'] = [
      doc.CaptionCue(
        'c-short',
        doc.TimeRange(doc.Q.of(1), doc.Q.of(150, 1000)),
        '极短字幕',
        manualFields: const <String>{'text'},
      ).toProjectJson('t-cap-1'),
    ];
  } else {
    raw['captions'] = [
      doc.CaptionCue(
        'c-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
        multiScript ? 'Hello 中文 مرحبا 🎬' : '第一条字幕',
        manualFields: const <String>{'text', 'timing'},
      ).toProjectJson('t-cap-1'),
      doc.CaptionCue(
        'c-2',
        doc.TimeRange(doc.Q.of(2100, 1000), doc.Q.of(2)),
        '第二条字幕',
      ).toProjectJson('t-cap-1'),
    ];
  }

  return doc.ProjectDocument.fromJson(raw);
}

ProfessionalWorkbenchController _controllerWith(doc.ProjectDocument document) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(document);
  return session.professional;
}

List<doc.CaptionCue> _readCues(ProfessionalWorkbenchController controller) {
  final d = controller.nleDocument;
  final raw = (d.toJson()['captions'] as List?) ?? const <dynamic>[];
  return [
    for (final item in raw)
      doc.CaptionCue.fromProjectJson(item as Map<String, dynamic>),
  ];
}

Widget _wrapPanel(
  ProfessionalWorkbenchController controller, {
  CaptionFontFallbackPreset initialFontPreset =
      CaptionFontFallbackPreset.crossScriptFallback,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionTimelineDeliveryPanel(
          controller: controller,
          initialFontPreset: initialFontPreset,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice C4: CaptionTimelineDeliveryPanel', () {
    testWidgets(
      'T1: add and delete caption cues use deterministic IDs and 1-step Undo/Redo',
      (tester) async {
        final controller = _controllerWith(
          _loadBaseDocument(emptyCaptions: true),
        );
        await tester.pumpWidget(_wrapPanel(controller));

        expect(_readCues(controller), isEmpty);

        // Add first cue in empty document -> deterministic cap-1.
        await tester.ensureVisible(find.byKey(const Key('c4-add-cue')));
        await tester.tap(find.byKey(const Key('c4-add-cue')));
        await tester.pumpAndSettle();

        var cues = _readCues(controller);
        expect(cues.length, 1);
        expect(cues.first.id, 'cap-1');
        expect(cues.first.manualFields, contains('text'));

        // Add second cue -> deterministic cap-2 placed after cap-1 without overlap.
        await tester.ensureVisible(find.byKey(const Key('c4-add-cue')));
        await tester.tap(find.byKey(const Key('c4-add-cue')));
        await tester.pumpAndSettle();

        cues = _readCues(controller);
        expect(cues.length, 2);
        expect(cues[1].id, 'cap-2');
        expect(cues[1].range.start >= cues[0].range.end, isTrue);

        // Delete currently selected cue (cap-2) -> 1 cue left, Undo restores cap-2.
        await tester.ensureVisible(find.byKey(const Key('c4-delete-cue')));
        await tester.tap(find.byKey(const Key('c4-delete-cue')));
        await tester.pumpAndSettle();
        expect(_readCues(controller).map((c) => c.id), ['cap-1']);

        await tester.ensureVisible(find.byKey(const Key('c4-undo')));
        await tester.tap(find.byKey(const Key('c4-undo')));
        await tester.pumpAndSettle();
        expect(_readCues(controller).map((c) => c.id), ['cap-1', 'cap-2']);

        await tester.ensureVisible(find.byKey(const Key('c4-redo')));
        await tester.tap(find.byKey(const Key('c4-redo')));
        await tester.pumpAndSettle();
        expect(_readCues(controller).map((c) => c.id), ['cap-1']);
      },
    );

    testWidgets(
      'T2: split (midpoint/playhead) and merge next preserve manualFields and short cue is rejected honestly',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapPanel(controller));

        // Select c-1 and split -> c-1 + c-1-part2, both retain manualFields.
        await tester.ensureVisible(find.byKey(const Key('c4-split-cue')));
        await tester.tap(find.byKey(const Key('c4-split-cue')));
        await tester.pumpAndSettle();

        var cues = _readCues(controller);
        expect(cues.map((c) => c.id).toList(), ['c-1', 'c-1-part2', 'c-2']);
        expect(cues[0].range.end, cues[1].range.start);
        expect(cues[0].manualFields, containsAll(const ['text', 'timing']));
        expect(cues[1].manualFields, containsAll(const ['text', 'timing']));

        // Merge c-1 with c-1-part2 -> back to 2 cues with newline text; Undo restores 3.
        await tester.ensureVisible(find.byKey(const Key('c4-merge-next-cue')));
        await tester.tap(find.byKey(const Key('c4-merge-next-cue')));
        await tester.pumpAndSettle();

        cues = _readCues(controller);
        expect(cues.length, 2);
        expect(cues[0].id, 'c-1');
        expect(cues[0].text, '第一条字幕\n第一条字幕');
        expect(cues[0].range.end, doc.Q.of(2));

        await tester.ensureVisible(find.byKey(const Key('c4-undo')));
        await tester.tap(find.byKey(const Key('c4-undo')));
        await tester.pumpAndSettle();
        expect(_readCues(controller).length, 3);

        // Short cue (<200ms) split is rejected cleanly without mutating document.
        final shortCtrl = _controllerWith(
          _loadBaseDocument(includeShortCue: true),
        );
        await tester.pumpWidget(_wrapPanel(shortCtrl));
        await tester.ensureVisible(find.byKey(const Key('c4-split-cue')));
        await tester.tap(find.byKey(const Key('c4-split-cue')));
        await tester.pumpAndSettle();

        expect(_readCues(shortCtrl).length, 1);
        expect(find.textContaining('过短'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: +/-100ms timing nudge updates range with Undo and fails closed on overlap',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapPanel(controller));

        // c-1 is [0, 2.0s], c-2 is [2.1s, 4.1s]. First +100ms extends c-1 to 2.1s (valid).
        await tester.ensureVisible(find.byKey(const Key('c4-end-plus')));
        await tester.tap(find.byKey(const Key('c4-end-plus')));
        await tester.pumpAndSettle();
        expect(_readCues(controller)[0].range.end, doc.Q.of(2100, 1000));

        // Second +100ms would push c-1 to 2.2s overlapping c-2 -> fail closed!
        await tester.ensureVisible(find.byKey(const Key('c4-end-plus')));
        await tester.tap(find.byKey(const Key('c4-end-plus')));
        await tester.pumpAndSettle();
        expect(_readCues(controller)[0].range.end, doc.Q.of(2100, 1000));
        expect(find.textContaining('CAPTION_OVERLAP'), findsOneWidget);

        // Undo restores original 2.0s end.
        await tester.ensureVisible(find.byKey(const Key('c4-undo')));
        await tester.tap(find.byKey(const Key('c4-undo')));
        await tester.pumpAndSettle();
        expect(_readCues(controller)[0].range.end, doc.Q.of(2));
      },
    );

    testWidgets(
      'T4: ASS font fallback presets surface strictNone, crossScriptFallback, and missingRequested honestly',
      (tester) async {
        final controller = _controllerWith(
          _loadBaseDocument(multiScript: true),
        );
        await tester.pumpWidget(
          _wrapPanel(
            controller,
            initialFontPreset: CaptionFontFallbackPreset.strictNone,
          ),
        );

        // strictNone -> ASS_EXPORT_FONT_POLICY_REQUIRED
        expect(
          find.textContaining('ASS_EXPORT_FONT_POLICY_REQUIRED'),
          findsAtLeastNWidgets(1),
        );

        // Switch to crossScriptFallback -> resolved fallback font & valid package
        await tester.ensureVisible(
          find.byKey(const Key('c4-font-preset-crossScriptFallback')),
        );
        await tester.tap(
          find.byKey(const Key('c4-font-preset-crossScriptFallback')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Noto Sans'), findsAtLeastNWidgets(1));

        // Switch to missingRequested -> honest fallback unavailable failure
        await tester.ensureVisible(
          find.byKey(const Key('c4-font-preset-missingRequested')),
        );
        await tester.tap(
          find.byKey(const Key('c4-font-preset-missingRequested')),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('ASS_FONT_UNAVAILABLE'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets(
      'T5: delivery package SHA-256 verification, release gate, and honesty locks render accurately',
      (tester) async {
        final controller = _controllerWith(
          _loadBaseDocument(multiScript: true),
        );
        await tester.pumpWidget(_wrapPanel(controller));

        expect(find.byKey(const Key('c4-delivery-summary')), findsOneWidget);
        expect(find.byKey(const Key('c4-gate-summary')), findsOneWidget);
        expect(find.textContaining('SHA-256'), findsAtLeastNWidgets(1));
        expect(find.textContaining('校验通过'), findsAtLeastNWidgets(1));
        expect(find.textContaining('零烧录'), findsAtLeastNWidgets(1));
        expect(
          find.textContaining('previewExportConsistent: false'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T6: responsive >=48dp touch targets, zero burn-in, and static Web-safe redline guard',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument());
        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapPanel(controller));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const [
            'c4-add-cue',
            'c4-delete-cue',
            'c4-split-cue',
            'c4-merge-next-cue',
            'c4-start-minus',
            'c4-start-plus',
            'c4-end-minus',
            'c4-end-plus',
            'c4-font-preset-strictNone',
            'c4-font-preset-crossScriptFallback',
            'c4-font-preset-missingRequested',
          ]) {
            final rect = tester.getRect(find.byKey(Key(keyName)));
            expect(
              rect.height >= EditingBayTokens.minTouch,
              isTrue,
              reason: '$keyName height ${rect.height} < 48 on $size',
            );
            expect(
              rect.width >= EditingBayTokens.minTouch,
              isTrue,
              reason: '$keyName width ${rect.width} < 48 on $size',
            );
          }
        }

        // Zero burn-in check on document caption styles
        final docJson = controller.nleDocument.toJson();
        for (final cue in _readCues(controller)) {
          final style = doc.readProjectCaptionStyle(docJson, cue.id);
          expect(style?['styleEffectId'], isNull);
        }

        // Static Web-safe & redline guard on caption_timeline_delivery_panel.dart
        final sourceFile = File('lib/caption_timeline_delivery_panel.dart');
        expect(sourceFile.existsSync(), isTrue);
        final source = sourceFile.readAsStringSync();
        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:html',
          'package:flutter/material.dart',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'package:studio_sdk/studio_sdk.dart',
        ]) {
          expect(
            source.contains(forbidden),
            isFalse,
            reason: 'Forbidden token $forbidden found in C4 panel',
          );
        }
        expect(RegExp(r'Color\s*\(\s*0x').hasMatch(source), isFalse);
      },
    );
  });
}
