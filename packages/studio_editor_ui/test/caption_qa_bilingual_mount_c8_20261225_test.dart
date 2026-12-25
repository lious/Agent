import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/caption_bilingual_export_panel.dart';
import 'package:studio_editor_ui/caption_motion_import_panel.dart';
import 'package:studio_editor_ui/caption_qa_autofix_panel.dart';
import 'package:studio_editor_ui/caption_timeline_delivery_panel.dart';
import 'package:studio_editor_ui/inspector_caption_style_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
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

File _resolveSource(String filename) {
  for (final p in [
    'lib/$filename',
    'packages/studio_editor_ui/lib/$filename',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('$filename not found');
}

doc.ProjectDocument _loadBaseDocument() {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'n': '12', 'd': 1};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '12',
    'd': 1,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '12',
    'd': 1,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '12', 'd': 1};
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
    'syncLock': false,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  raw['captions'] = [
    // Manual-locked cue with intentionally long line so C6 must preserve it.
    doc.CaptionCue(
      'c-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '手动锁定字幕不会被自动折行或覆盖即使超长也保持原样',
      manualFields: const <String>{'text', 'timing'},
    ).toProjectJson('t-cap-1'),
    // Non-manual cue with short duration & overlapping start so C6 auto-fix mutates it.
    doc.CaptionCue(
      'c-2',
      doc.TimeRange(doc.Q.of(3), doc.Q.of(3, 10)),
      'This is an intentionally very long automatic caption line that exceeds thirty-two characters for C6 autofix',
    ).toProjectJson('t-cap-1'),
  ];

  return doc.ProjectDocument.fromJson(raw);
}

ProfessionalWorkbenchController _controllerWith(doc.ProjectDocument document) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(document);
  return session.professional;
}

Widget _wrapInspector(
  ProfessionalWorkbenchController controller, {
  Size viewport = const Size(1280, 800),
  double width = 420,
  double height = 760,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: viewport),
      child: Scaffold(
        body: SizedBox(
          width: width,
          height: height,
          child: ProfessionalInspector(controller: controller, tab: '动态字幕'),
        ),
      ),
    ),
  );
}

List<doc.CaptionCue> _readCues(ProfessionalWorkbenchController c) =>
    (c.nleDocument.toJson()['captions'] as List)
        .map((e) => doc.CaptionCue.fromProjectJson(e as Map<String, dynamic>))
        .toList();

Future<void> _scrollAndTap(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice C8: ProfessionalInspector mounts C6 QA & C7 Bilingual panels', () {
    testWidgets(
      'T1: C6 & C7 drawers are default-collapsed and C1/C2/C3/C4 remain intact',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapInspector(c));
        await tester.pumpAndSettle();

        expect(find.byType(InspectorCaptionStyleControls), findsOneWidget);
        expect(find.byKey(const Key('m4-mount-c2-toggle')), findsOneWidget);
        expect(find.byKey(const Key('m5-mount-c3-toggle')), findsOneWidget);
        expect(find.byKey(const Key('c5-mount-c4-toggle')), findsOneWidget);
        expect(find.byKey(const Key('c8-mount-c6-toggle')), findsOneWidget);
        expect(find.byKey(const Key('c8-mount-c7-toggle')), findsOneWidget);

        expect(find.byKey(const Key('m4-mount-c2-body')), findsNothing);
        expect(find.byKey(const Key('m5-mount-c3-body')), findsNothing);
        expect(find.byKey(const Key('c5-mount-c4-body')), findsNothing);
        expect(find.byKey(const Key('c8-mount-c6-body')), findsNothing);
        expect(find.byKey(const Key('c8-mount-c7-body')), findsNothing);

        expect(find.byType(CaptionBatchDiagnosticsPanel), findsNothing);
        expect(find.byType(CaptionMotionImportPanel), findsNothing);
        expect(find.byType(CaptionTimelineDeliveryPanel), findsNothing);
        expect(find.byType(CaptionQaAutoFixPanel), findsNothing);
        expect(find.byType(CaptionBilingualExportPanel), findsNothing);
      },
    );

    testWidgets(
      'T2: expanding C6 runs real QA auto-fix with manualFields protection, Undo/Redo, and zero burn-in',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapInspector(c));
        await tester.pumpAndSettle();

        await _scrollAndTap(tester, find.byKey(const Key('c8-mount-c6-toggle')));
        expect(find.byKey(const Key('c8-mount-c6-body')), findsOneWidget);
        expect(find.byType(CaptionQaAutoFixPanel), findsOneWidget);

        final beforeCues = _readCues(c);
        final beforeC1Text = beforeCues.firstWhere((e) => e.id == 'c-1').text;
        final beforeC2 = beforeCues.firstWhere((e) => e.id == 'c-2');

        await _scrollAndTap(
          tester,
          find.byKey(const Key('c6-qa-preset-shortVideoVertical')),
        );
        await _scrollAndTap(tester, find.byKey(const Key('c6-qa-autofix-btn')));

        final afterFix = _readCues(c);
        final afterC1 = afterFix.firstWhere((e) => e.id == 'c-1');
        final afterFixJson = jsonEncode(c.nleDocument.toJson()['captions']);

        // Manual cue is strictly protected; automatic cue is fixed; zero burn-in.
        expect(afterC1.text, beforeC1Text);
        expect(afterC1.manualFields, containsAll(const ['text', 'timing']));
        expect(
          afterFix.any((e) => e.id == 'c-2' && e.text == beforeC2.text && e.range == beforeC2.range),
          isFalse,
        );
        final rawCaptions = c.nleDocument.toJson()['captions'] as List;
        expect(rawCaptions.every((m) => (m as Map)['styleEffectId'] == null), isTrue);

        // One-step Undo restores original c-2, Redo reapplies the exact fix.
        await _scrollAndTap(tester, find.byKey(const Key('c6-qa-undo-btn')));
        final afterUndo = _readCues(c).firstWhere((e) => e.id == 'c-2');
        expect(afterUndo.text, beforeC2.text);
        expect(afterUndo.range.start, beforeC2.range.start);
        expect(afterUndo.range.duration, beforeC2.range.duration);

        await _scrollAndTap(tester, find.byKey(const Key('c6-qa-redo-btn')));
        expect(jsonEncode(c.nleDocument.toJson()['captions']), afterFixJson);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T3: expanding C7 runs bilingual RTL & ASS font fallback sidecar audit without mutating timeline captions',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        final beforeSnapshot = jsonEncode(c.nleDocument.toJson()['captions']);
        await tester.pumpWidget(_wrapInspector(c));
        await tester.pumpAndSettle();

        await _scrollAndTap(tester, find.byKey(const Key('c8-mount-c7-toggle')));
        expect(find.byKey(const Key('c8-mount-c7-body')), findsOneWidget);
        expect(find.byType(CaptionBilingualExportPanel), findsOneWidget);

        await _scrollAndTap(tester, find.byKey(const Key('c7-lang-ar')));
        await _scrollAndTap(tester, find.byKey(const Key('c7-dir-rtl')));
        await _scrollAndTap(
          tester,
          find.byKey(const Key('c7-font-crossScriptFallback')),
        );

        final inputFinder = find.byKey(const Key('c7-secondary-input-c-1'));
        await tester.scrollUntilVisible(
          inputFinder,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.enterText(inputFinder, 'مرحبا بالعالم');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('c7-audit-srt')), findsOneWidget);
        expect(find.byKey(const Key('c7-audit-vtt')), findsOneWidget);
        expect(find.byKey(const Key('c7-audit-ass')), findsOneWidget);
        expect(find.byKey(const Key('c7-honesty-locks')), findsOneWidget);

        // Timeline captions remain completely untouched and zero burn-in.
        expect(jsonEncode(c.nleDocument.toJson()['captions']), beforeSnapshot);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T4: 1280x800, 390x844, 844x390 viewports render both C6 & C7 expanded with >=48x48dp toggles, zero overflow, zero dialogs',
      (tester) async {
        final viewports = <({Size size, double width, double height})>[
          (size: const Size(1280, 800), width: 420, height: 760),
          (size: const Size(390, 844), width: 390, height: 800),
          (size: const Size(844, 390), width: 420, height: 360),
        ];

        for (final vp in viewports) {
          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details);
          try {
            final c = _controllerWith(_loadBaseDocument());
            await tester.pumpWidget(
              _wrapInspector(
                c,
                viewport: vp.size,
                width: vp.width,
                height: vp.height,
              ),
            );
            await tester.pumpAndSettle();

            final c6Toggle = find.byKey(const Key('c8-mount-c6-toggle'));
            await tester.scrollUntilVisible(
              c6Toggle,
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            final c6Size = tester.getSize(c6Toggle);
            expect(c6Size.width, greaterThanOrEqualTo(48.0));
            expect(c6Size.height, greaterThanOrEqualTo(48.0));
            await tester.tap(c6Toggle);
            await tester.pumpAndSettle();

            final c7Toggle = find.byKey(const Key('c8-mount-c7-toggle'));
            await tester.scrollUntilVisible(
              c7Toggle,
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            final c7Size = tester.getSize(c7Toggle);
            expect(c7Size.width, greaterThanOrEqualTo(48.0));
            expect(c7Size.height, greaterThanOrEqualTo(48.0));
            await tester.tap(c7Toggle);
            await tester.pumpAndSettle();

            expect(find.byKey(const Key('c8-mount-c6-body')), findsOneWidget);
            expect(find.byKey(const Key('c8-mount-c7-body')), findsOneWidget);
            expect(find.byType(Dialog), findsNothing);
            expect(
              errors.where(
                (e) => e.exceptionAsString().contains('RenderFlex overflowed'),
              ),
              isEmpty,
              reason: 'Unexpected overflow at viewport ${vp.size}',
            );
          } finally {
            FlutterError.onError = prevOnError;
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      },
    );

    test('T5: static Web-safe and redline guard on C8 mount and panels', () {
      for (final fileName in const [
        'professional_workbench_panels.dart',
        'caption_qa_autofix_panel.dart',
        'caption_bilingual_export_panel.dart',
      ]) {
        final src = _resolveSource(fileName).readAsStringSync();
        expect(src.contains("import 'dart:io'"), isFalse, reason: '$fileName dart:io');
        expect(src.contains('import "dart:io"'), isFalse, reason: '$fileName dart:io');
        expect(src.contains('dart:ffi'), isFalse, reason: '$fileName dart:ffi');
        expect(
          src.contains('dart:isolate'),
          isFalse,
          reason: '$fileName dart:isolate',
        );
        expect(
          src.contains('dart:html'),
          isFalse,
          reason: '$fileName dart:html',
        );
        expect(
          src.contains('syncLock'),
          isFalse,
          reason: '$fileName syncLock',
        );
      }

      final panelsSrc = _resolveSource(
        'professional_workbench_panels.dart',
      ).readAsStringSync();
      expect(panelsSrc.contains("caption_qa_autofix_panel.dart"), isTrue);
      expect(panelsSrc.contains("caption_bilingual_export_panel.dart"), isTrue);
      expect(panelsSrc.contains("Key('c8-mount-c6-toggle')"), isTrue);
      expect(panelsSrc.contains("Key('c8-mount-c7-toggle')"), isTrue);
    });
  });
}
