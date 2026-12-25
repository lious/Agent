import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/caption_motion_import_panel.dart';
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

File _resolvePanelsSource() {
  for (final p in const [
    'lib/professional_workbench_panels.dart',
    'packages/studio_editor_ui/lib/professional_workbench_panels.dart',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('professional_workbench_panels.dart not found');
}

doc.ProjectDocument _loadBaseDocument() {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'n': '10', 'd': 1};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '10',
    'd': 1,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '10',
    'd': 1,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '10', 'd': 1};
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
    doc.CaptionCue(
      'c-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '你好 😀 مرحبا',
      manualFields: const <String>{'text', 'timing'},
    ).toProjectJson('t-cap-1'),
    doc.CaptionCue(
      'c-2',
      doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
      '第二段字幕',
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

void main() {
  group(
    'Slice C5: ProfessionalInspector mounts C4 CaptionTimelineDeliveryPanel',
    () {
      testWidgets(
        'T1: 动态字幕 tab mounts C4 default-collapsed without breaking C1/C2/C3',
        (tester) async {
          final c = _controllerWith(_loadBaseDocument());
          await tester.pumpWidget(_wrapInspector(c));
          await tester.pumpAndSettle();

          expect(find.byType(InspectorCaptionStyleControls), findsOneWidget);
          expect(find.byKey(const Key('m4-mount-c2-toggle')), findsOneWidget);
          expect(find.byKey(const Key('m5-mount-c3-toggle')), findsOneWidget);
          expect(find.byKey(const Key('c5-mount-c4-toggle')), findsOneWidget);

          expect(find.byKey(const Key('c5-mount-c4-body')), findsNothing);
          expect(find.byType(CaptionBatchDiagnosticsPanel), findsNothing);
          expect(find.byType(CaptionMotionImportPanel), findsNothing);
          expect(find.byType(CaptionTimelineDeliveryPanel), findsNothing);

          await tester.ensureVisible(
            find.byKey(const Key('c5-mount-c4-toggle')),
          );
          await tester.tap(find.byKey(const Key('c5-mount-c4-toggle')));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('c5-mount-c4-body')), findsOneWidget);
          expect(find.byType(CaptionTimelineDeliveryPanel), findsOneWidget);
          expect(find.byType(CaptionBatchDiagnosticsPanel), findsNothing);
          expect(find.byType(CaptionMotionImportPanel), findsNothing);

          final panel = tester.widget<CaptionTimelineDeliveryPanel>(
            find.byType(CaptionTimelineDeliveryPanel),
          );
          expect(panel.controller, same(c));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'T2: expanded C4 commits add/nudge with 1-step Undo/Redo and zero burn-in',
        (tester) async {
          final c = _controllerWith(_loadBaseDocument());
          await tester.pumpWidget(_wrapInspector(c));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(const Key('c5-mount-c4-toggle')),
          );
          await tester.tap(find.byKey(const Key('c5-mount-c4-toggle')));
          await tester.pumpAndSettle();

          expect(_readCues(c).length, 2);

          final addBtn = find.byKey(const Key('c4-add-cue'));
          await tester.ensureVisible(addBtn);
          await tester.tap(addBtn);
          await tester.pumpAndSettle();

          expect(_readCues(c).length, 3);
          for (final rawCue in (c.nleDocument.toJson()['captions'] as List)) {
            expect((rawCue as Map<String, dynamic>)['styleEffectId'], isNull);
          }

          final undoBtn = find.byKey(const Key('c4-undo'));
          await tester.ensureVisible(undoBtn);
          await tester.tap(undoBtn);
          await tester.pumpAndSettle();
          expect(_readCues(c).length, 2);

          final redoBtn = find.byKey(const Key('c4-redo'));
          await tester.ensureVisible(redoBtn);
          await tester.tap(redoBtn);
          await tester.pumpAndSettle();
          expect(_readCues(c).length, 3);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'T3: expanded C4 surfaces ASS font fallback presets, SHA-256 package, and 3 honesty locks',
        (tester) async {
          final c = _controllerWith(_loadBaseDocument());
          await tester.pumpWidget(_wrapInspector(c));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(const Key('c5-mount-c4-toggle')),
          );
          await tester.tap(find.byKey(const Key('c5-mount-c4-toggle')));
          await tester.pumpAndSettle();

          final fallbackChip = find.byKey(
            const Key('c4-font-preset-crossScriptFallback'),
          );
          await tester.ensureVisible(fallbackChip);
          await tester.tap(fallbackChip);
          await tester.pumpAndSettle();

          final fontSummary = tester.widget<Text>(
            find.byKey(const Key('c4-font-summary')),
          );
          expect(fontSummary.data, contains('Noto Sans'));
          expect(fontSummary.data, contains('回退/脚本告警'));

          final missingChip = find.byKey(
            const Key('c4-font-preset-missingRequested'),
          );
          await tester.ensureVisible(missingChip);
          await tester.tap(missingChip);
          await tester.pumpAndSettle();

          final missingSummary = tester.widget<Text>(
            find.byKey(const Key('c4-font-summary')),
          );
          expect(missingSummary.data, contains('ASS_FONT_UNAVAILABLE'));

          final deliverySummary = tester.widget<Text>(
            find.byKey(const Key('c4-delivery-summary')),
          );
          expect(deliverySummary.data, contains('SHA-256'));

          final gateSummary = tester.widget<Text>(
            find.byKey(const Key('c4-gate-summary')),
          );
          expect(gateSummary.data, contains('previewExportConsistent: false'));
          expect(gateSummary.data, contains('零烧录（styleEffectId: null）'));
          expect(gateSummary.data, contains('arbitraryAssLosslessRoundtrip: false'));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'T4: viewports 1280x800, 390x844, and 844x390 expand C4 with >=48dp toggle and zero overflow',
        (tester) async {
          const cases = <(Size, double, double)>[
            (Size(1280, 800), 420, 760),
            (Size(390, 844), 390, 780),
            (Size(844, 390), 420, 360),
          ];
          for (final (viewport, w, h) in cases) {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            final c = _controllerWith(_loadBaseDocument());
            await tester.pumpWidget(
              _wrapInspector(c, viewport: viewport, width: w, height: h),
            );
            await tester.pumpAndSettle();

            final toggle = find.byKey(const Key('c5-mount-c4-toggle'));
            await tester.ensureVisible(toggle);
            final size = tester.getSize(toggle);
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));

            await tester.tap(toggle);
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('c5-mount-c4-body')), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        },
      );

      test('T5: static redline guard on C5 mount section', () {
        final src = _resolvePanelsSource().readAsStringSync();
        expect(src, contains("import 'caption_timeline_delivery_panel.dart';"));
        expect(src, contains("Key('c5-mount-c4-toggle')"));
        expect(src, contains("Key('c5-mount-c4-body')"));
        expect(src, contains('CaptionTimelineDeliveryPanel(controller: c)'));

        final idx = src.indexOf("Key('c5-mount-c4-toggle')");
        final snippet = src.substring(idx, idx + 450);
        expect(snippet, isNot(contains('dart:io')));
        expect(snippet, isNot(contains('dart:ffi')));
        expect(snippet, isNot(contains('showDialog')));
        expect(snippet, isNot(contains('syncLock')));
        // Only reject hardcoded hex colors, never EditingBayTokens semantic colors.
        expect(RegExp(r'Color\(0x[0-9a-fA-F]+\)').hasMatch(snippet), isFalse);
      });
    },
  );
}
