import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/caption_motion_import_panel.dart';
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

doc.ProjectDocument _loadBaseDocument({bool lockCaptionTrack = false}) {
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
    'locked': lockCaptionTrack,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  raw['captions'] = [
    doc.CaptionCue(
      'c-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '开场字幕',
      manualFields: const <String>{'text', 'timing'},
    ).toProjectJson('t-cap-1'),
    doc.CaptionCue(
      'c-2',
      doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
      '自动识别段落',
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
  group('Slice M5: ProfessionalInspector mounts C3 CaptionMotionImportPanel', () {
    testWidgets(
      'T1: 动态字幕 tab mounts C3 default-collapsed inline without interfering with C2',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapInspector(c));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('m4-mount-c2-toggle')), findsOneWidget);
        expect(find.byKey(const Key('m5-mount-c3-toggle')), findsOneWidget);
        expect(find.byType(CaptionBatchDiagnosticsPanel), findsNothing);
        expect(find.byType(CaptionMotionImportPanel), findsNothing);

        await tester.ensureVisible(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.tap(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('m5-mount-c3-body')), findsOneWidget);
        expect(find.byType(CaptionMotionImportPanel), findsOneWidget);
        expect(find.byType(CaptionBatchDiagnosticsPanel), findsNothing);

        final panel = tester.widget<CaptionMotionImportPanel>(
          find.byType(CaptionMotionImportPanel),
        );
        expect(panel.controller, same(c));
        expect(panel.assFontPolicy, isNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: mounted C3 commits SetCaptionMotion with 1-step Undo/Redo via workbench controller',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapInspector(c));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.tap(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.pumpAndSettle();

        final fadeInFinder = find.byKey(const Key('c3_motion_preset_fade_in'));
        await tester.ensureVisible(fadeInFinder);
        await tester.tap(fadeInFinder);
        await tester.pumpAndSettle();

        var motionDoc = doc.readProjectCaptionMotion(c.nleDocument.toJson());
        expect(motionDoc.byCaptionId['c-1']?.enter.preset, 'fadeIn');

        c.session.undo();
        await tester.pumpAndSettle();
        motionDoc = doc.readProjectCaptionMotion(c.nleDocument.toJson());
        expect(motionDoc.byCaptionId['c-1'], isNull);

        c.session.redo();
        await tester.pumpAndSettle();
        motionDoc = doc.readProjectCaptionMotion(c.nleDocument.toJson());
        expect(motionDoc.byCaptionId['c-1']?.enter.preset, 'fadeIn');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: mounted C3 supports SRT import merge with ASR manualFields protection and FIELD_LOCKED refusal',
      (tester) async {
        const srtSample = '''
1
00:00:00,000 --> 00:00:02,000
ASR 试图覆盖手改

2
00:00:03,000 --> 00:00:05,000
ASR 更新未锁定段落
''';

        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapInspector(c));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.tap(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.pumpAndSettle();

        final fieldFinder = find.byKey(const Key('c3_import_text_field'));
        await tester.ensureVisible(fieldFinder);
        await tester.enterText(fieldFinder, srtSample);
        await tester.pumpAndSettle();

        final asrButton = find.byKey(const Key('c3_import_apply_asr'));
        await tester.ensureVisible(asrButton);
        await tester.tap(asrButton);
        await tester.pumpAndSettle();

        final cues = _readCues(c);
        final c1 = cues.firstWhere((e) => e.id == 'c-1');
        expect(c1.text, '开场字幕');
        expect(cues.any((e) => e.text == 'ASR 更新未锁定段落'), isTrue);

        // Locked caption track refuses inline with FIELD_LOCKED and zero mutation.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        final lockedController = _controllerWith(
          _loadBaseDocument(lockCaptionTrack: true),
        );
        final beforeRaw = lockedController.nleDocument.hash;
        await tester.pumpWidget(_wrapInspector(lockedController));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.tap(find.byKey(const Key('m5-mount-c3-toggle')));
        await tester.pumpAndSettle();

        final lockedFadeIn = find.byKey(const Key('c3_motion_preset_fade_in'));
        await tester.ensureVisible(lockedFadeIn);
        await tester.tap(lockedFadeIn);
        await tester.pumpAndSettle();

        expect(lockedController.nleDocument.hash, beforeRaw);
        expect(find.textContaining('FIELD_LOCKED'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: responsive 1280x800, 390x844, 844x390 render >=48x48dp toggle, zero overflow, and 3 honesty locks',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          final c = _controllerWith(_loadBaseDocument());
          await tester.pumpWidget(
            _wrapInspector(
              c,
              viewport: vp,
              width: vp.width < 420 ? vp.width : 420,
              height: vp.height,
            ),
          );
          await tester.pumpAndSettle();

          final toggleFinder = find.byKey(const Key('m5-mount-c3-toggle'));
          await tester.ensureVisible(toggleFinder);
          final toggleSize = tester.getSize(toggleFinder);
          expect(toggleSize.width, greaterThanOrEqualTo(48));
          expect(toggleSize.height, greaterThanOrEqualTo(48));

          await tester.tap(toggleFinder);
          await tester.pumpAndSettle();

          expect(find.byType(CaptionMotionImportPanel), findsOneWidget);
          expect(find.text('captionBurnIn == false'), findsOneWidget);
          expect(
            find.text('arbitraryAssLosslessRoundtrip == false'),
            findsOneWidget,
          );
          expect(
            find.text('previewExportConsistent == false'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('T5: static Web-safe & EditingBayTokens redline guard on professional_workbench_panels.dart', () {
      File resolveUiFile() {
        for (final p in const [
          'lib/professional_workbench_panels.dart',
          'packages/studio_editor_ui/lib/professional_workbench_panels.dart',
        ]) {
          final f = File(p);
          if (f.existsSync()) return f;
        }
        throw StateError('professional_workbench_panels.dart not found');
      }

      final src = resolveUiFile().readAsStringSync();
      expect(src, contains("import 'caption_motion_import_panel.dart';"));
      expect(src, contains("Key('m5-mount-c3-toggle')"));
      expect(src, contains('CaptionMotionImportPanel(controller: c)'));
      expect(src, isNot(contains("import 'dart:io'")));
      expect(src, isNot(contains("import 'dart:ffi'")));
      expect(src, isNot(contains("import 'dart:isolate'")));
      expect(src, isNot(contains('package:flutter/material.dart')));
      expect(src, isNot(contains('showModalBottomSheet')));
      final c3Src = File(
        resolveUiFile().path.replaceAll(
          'professional_workbench_panels.dart',
          'caption_motion_import_panel.dart',
        ),
      ).readAsStringSync();
      expect(c3Src, isNot(contains('showDialog')));
      expect(c3Src, isNot(contains('Color(0x')));
    });
  });
}
