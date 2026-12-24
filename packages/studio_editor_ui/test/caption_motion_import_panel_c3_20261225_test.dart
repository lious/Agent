import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_motion_import_panel.dart';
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

doc.ProjectDocument _loadBaseDocument({bool lockCaptionTrack = false}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'n': '10', 'd': 1};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {'n': '10', 'd': 1};
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {'n': '10', 'd': 1};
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

Widget _wrapPanel(ProfessionalWorkbenchController controller) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionMotionImportPanel(controller: controller),
      ),
    ),
  );
}

List<doc.CaptionCue> _readCues(ProfessionalWorkbenchController c) =>
    (c.nleDocument.toJson()['captions'] as List)
        .map((e) => doc.CaptionCue.fromProjectJson(e as Map<String, dynamic>))
        .toList();

void main() {
  group('Slice C3: CaptionMotionImportPanel', () {
    testWidgets(
      'T1: motion preset & clear commit via SetCaptionMotion with 1-step Undo/Redo and zero burn-in',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapPanel(c));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c3_motion_preset_fade_in')));
        await tester.pumpAndSettle();

        var motionDoc = doc.readProjectCaptionMotion(c.nleDocument.toJson());
        expect(motionDoc.byCaptionId['c-1']?.enter.preset, 'fadeIn');
        expect(
          doc.readProjectCaptionStyle(
            c.nleDocument.toJson(),
            'c-1',
          )?['styleEffectId'],
          isNull,
        );

        c.session.undo();
        await tester.pumpAndSettle();
        motionDoc = doc.readProjectCaptionMotion(c.nleDocument.toJson());
        expect(motionDoc.byCaptionId['c-1'], isNull);

        c.session.redo();
        await tester.pumpAndSettle();
        motionDoc = doc.readProjectCaptionMotion(c.nleDocument.toJson());
        expect(motionDoc.byCaptionId['c-1']?.enter.preset, 'fadeIn');

        await tester.tap(find.byKey(const Key('c3_motion_clear')));
        await tester.pumpAndSettle();
        motionDoc = doc.readProjectCaptionMotion(c.nleDocument.toJson());
        expect(motionDoc.byCaptionId['c-1'], isNull);

        expect(
          find.textContaining('CAPTION_MOTION_DROPPED_FOR_FORMAT'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: locked caption track refuses motion and import inline with FIELD_LOCKED and zero mutation',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument(lockCaptionTrack: true));
        final beforeCanonical = c.nleDocument.canonicalJson;
        await tester.pumpWidget(_wrapPanel(c));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c3_motion_preset_fade_in')));
        await tester.pumpAndSettle();

        expect(c.nleDocument.canonicalJson, beforeCanonical);
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('c3_import_text_field')),
          '1\n00:00:06,000 --> 00:00:07,000\n新导入字幕\n',
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('c3_import_apply_manual')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('c3_import_apply_manual')));
        await tester.pumpAndSettle();

        expect(c.nleDocument.canonicalJson, beforeCanonical);
        expect(find.textContaining('FIELD_LOCKED'), findsWidgets);
      },
    );

    testWidgets(
      'T3: external SRT import diagnostics & manual merge support Emoji/RTL/multiline with 1-step Undo/Redo',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapPanel(c));
        await tester.pumpAndSettle();

        const srtInput = '1\n'
            '00:00:06,000 --> 00:00:08,000\n'
            '你好 🎬 مرحبا\n第二行字幕\n';
        await tester.enterText(
          find.byKey(const Key('c3_import_text_field')),
          srtInput,
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('可导入 1 条'), findsOneWidget);
        expect(find.textContaining('含 RTL'), findsOneWidget);
        expect(find.textContaining('含 Emoji'), findsOneWidget);
        expect(find.textContaining('含多行'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('c3_import_apply_manual')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('c3_import_apply_manual')));
        await tester.pumpAndSettle();

        final cuesAfter = _readCues(c);
        expect(
          cuesAfter.any((cue) => cue.text.contains('你好 🎬 مرحبا\n第二行字幕')),
          isTrue,
        );
        expect(cuesAfter.firstWhere((cue) => cue.id == 'c-1').text, '开场字幕');

        c.session.undo();
        await tester.pumpAndSettle();
        final cuesUndone = _readCues(c);
        expect(cuesUndone.length, 2);
        expect(cuesUndone.any((cue) => cue.text.contains('مرحبا')), isFalse);
      },
    );

    testWidgets(
      'T4: ASR automatic merge preserves manualFields and playhead step keeps unsaved import draft',
      (tester) async {
        final c = _controllerWith(_loadBaseDocument());
        await tester.pumpWidget(_wrapPanel(c));
        await tester.pumpAndSettle();

        const asrSrt = '1\n'
            '00:00:00,500 --> 00:00:01,500\n'
            'ASR 企图覆盖手改\n\n'
            '2\n'
            '00:00:06,000 --> 00:00:08,000\n'
            'ASR 新段落\n';
        await tester.enterText(
          find.byKey(const Key('c3_import_text_field')),
          asrSrt,
        );
        await tester.pumpAndSettle();

        c.session.stepForwardFrame();
        await tester.pumpAndSettle();
        final field = tester.widget<TextField>(
          find.byKey(const Key('c3_import_text_field')),
        );
        expect(field.controller?.text, asrSrt);

        await tester.ensureVisible(find.byKey(const Key('c3_import_apply_asr')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('c3_import_apply_asr')));
        await tester.pumpAndSettle();

        final cuesAfter = _readCues(c);
        expect(cuesAfter.firstWhere((cue) => cue.id == 'c-1').text, '开场字幕');
        expect(
          cuesAfter.any((cue) => cue.text.contains('ASR 企图覆盖手改')),
          isFalse,
        );
        expect(cuesAfter.any((cue) => cue.text == 'ASR 新段落'), isTrue);
      },
    );

    testWidgets(
      'T5: responsive viewports 1280x800, 390x844, 844x390 render >=48dp targets, zero overflow, and 3 honesty locks',
      (tester) async {
        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final c = _controllerWith(_loadBaseDocument());
          await tester.pumpWidget(_wrapPanel(c));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'overflow at $size');
          expect(find.textContaining('captionBurnIn == false'), findsOneWidget);
          expect(
            find.textContaining('arbitraryAssLosslessRoundtrip == false'),
            findsOneWidget,
          );
          expect(
            find.textContaining('previewExportConsistent == false'),
            findsOneWidget,
          );

          for (final key in const <String>[
            'c3_motion_preset_fade_in',
            'c3_motion_clear',
            'c3_import_apply_manual',
            'c3_import_apply_asr',
          ]) {
            final rect = tester.getRect(find.byKey(Key(key)));
            expect(rect.height, greaterThanOrEqualTo(48.0), reason: key);
            expect(rect.width, greaterThanOrEqualTo(48.0), reason: key);
          }
        }
      },
    );

    test('T6: static Web-safe, EditingBayTokens, and zero-burn-in redline guard', () {
      final source =
          File('lib/caption_motion_import_panel.dart').readAsStringSync();
      expect(source.contains('dart:io'), isFalse);
      expect(source.contains('package:flutter/material.dart'), isFalse);
      expect(source.contains('package:studio_sdk/'), isFalse);
      expect(source.contains('showDialog'), isFalse);
      expect(source.contains('Color(0x'), isFalse);
      expect(source.contains('DateTime.now'), isFalse);
      expect(source.contains('EditingBayTokens'), isTrue);
    });
  });
}
