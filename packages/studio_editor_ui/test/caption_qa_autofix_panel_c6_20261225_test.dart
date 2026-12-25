import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_qa_autofix_panel.dart';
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
  bool omitCaptionTrack = false,
  bool twoCaptionTracks = false,
  bool lockCaptionTrack = false,
  bool cleanOnly = false,
}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'n': '20', 'd': 1};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '20',
    'd': 1,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '20',
    'd': 1,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '20', 'd': 1};
  final tracks = seq['tracks'] as List;

  if (!omitCaptionTrack) {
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
    if (twoCaptionTracks) {
      tracks.add({
        'id': 't-cap-2',
        'sequenceId': seq['id'],
        'name': 'Captions Secondary',
        'kind': 'caption',
        'order': tracks.length,
        'locked': false,
        'muted': false,
        'solo': false,
        'syncLock': true,
        'targeted': false,
        'busId': null,
        'items': <Object>[],
      });
    }
  }

  if (omitCaptionTrack) {
    raw['captions'] = <Object>[];
  } else if (cleanOnly) {
    raw['captions'] = [
      doc.CaptionCue(
        'cap-clean-1',
        doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
        '正常合规字幕',
        language: 'zh',
      ).toProjectJson('t-cap-1'),
    ];
  } else {
    raw['captions'] = [
      doc.CaptionCue(
        'cap-auto-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
        'This is an unedited automatic subtitle sentence that intentionally exceeds the single line character limit so the auto fixer wraps it into two clean lines.',
        language: 'en',
      ).toProjectJson('t-cap-1'),
      doc.CaptionCue(
        'cap-manual-2',
        doc.TimeRange(doc.Q.of(4), doc.Q.of(3)),
        '🎬 手改字幕 مرحبا 第一行\n第二行绝对不能被自动修复覆盖的超长超长超长超长超长超长测试文本',
        language: 'zh',
        manualFields: const <String>{'text', 'timing'},
      ).toProjectJson('t-cap-1'),
    ];
  }

  return doc.ProjectDocument.fromJson(raw);
}

ProfessionalWorkbenchController _createController({
  bool omitCaptionTrack = false,
  bool twoCaptionTracks = false,
  bool lockCaptionTrack = false,
  bool cleanOnly = false,
}) {
  final document = _loadBaseDocument(
    omitCaptionTrack: omitCaptionTrack,
    twoCaptionTracks: twoCaptionTracks,
    lockCaptionTrack: lockCaptionTrack,
    cleanOnly: cleanOnly,
  );
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(document);
  return session.professional;
}

List<doc.CaptionCue> _readDocumentCues(
  ProfessionalWorkbenchController controller,
) {
  final raw =
      (controller.nleDocument.toJson()['captions'] as List?) ??
      const <dynamic>[];
  return [
    for (final item in raw)
      doc.CaptionCue.fromProjectJson(item as Map<String, dynamic>),
  ];
}

Widget _wrapPanel(
  ProfessionalWorkbenchController controller, {
  Size size = const Size(1280, 800),
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: SingleChildScrollView(
          child: CaptionQaAutoFixPanel(controller: controller),
        ),
      ),
    ),
  );
}

void main() {
  group('Slice C6: CaptionQaAutoFixPanel', () {
    testWidgets(
      'T1: inspects real timeline captions across Netflix, YouTube, and ShortVideo presets',
      (tester) async {
        final controller = _createController();
        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c6-qa-inspect-btn')));
        await tester.pumpAndSettle();

        final summary = tester.widget<Text>(
          find.byKey(const Key('c6-qa-summary')),
        );
        expect(summary.data, contains('netflix'));
        expect(summary.data, contains('受影响字幕'));
        expect(find.byKey(const Key('c6-qa-violations')), findsOneWidget);

        await tester.tap(find.byKey(const Key('c6-qa-preset-youtube')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('c6-qa-inspect-btn')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const Key('c6-qa-summary'))).data,
          contains('youtube'),
        );

        await tester.tap(
          find.byKey(const Key('c6-qa-preset-shortVideoVertical')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('c6-qa-inspect-btn')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const Key('c6-qa-summary'))).data,
          contains('short_video_vertical'),
        );
      },
    );

    testWidgets(
      'T2: auto-fix commits via SetCaptions(automatic: true), protects manualFields verbatim, keeps zero burn-in, and supports 1-step Undo/Redo',
      (tester) async {
        final controller = _createController();
        final undoDepthBefore = controller.session.undoDepth;
        final beforeCues = _readDocumentCues(controller);
        final beforeAutoText = beforeCues
            .firstWhere((c) => c.id == 'cap-auto-1')
            .text;
        final beforeManual = beforeCues.firstWhere(
          (c) => c.id == 'cap-manual-2',
        );

        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c6-qa-autofix-btn')));
        await tester.pumpAndSettle();

        final afterCues = _readDocumentCues(controller);
        final afterAuto = afterCues.firstWhere((c) => c.id == 'cap-auto-1');
        final afterManual = afterCues.firstWhere((c) => c.id == 'cap-manual-2');

        expect(afterAuto.text, isNot(beforeAutoText));
        expect(afterAuto.text, contains('\n'));
        expect(afterManual.text, beforeManual.text);
        expect(afterManual.range.start, beforeManual.range.start);
        expect(afterManual.range.duration, beforeManual.range.duration);
        expect(afterManual.manualFields, containsAll(['text', 'timing']));
        expect(controller.nleDocument.toJson()['styleEffectId'], isNull);

        final status = tester.widget<Text>(
          find.byKey(const Key('c6-qa-status')),
        );
        expect(status.data, contains('已保护手改字幕 1 条'));

        // 1-step Undo restores exact pre-fix text; 1-step Redo re-applies fix.
        expect(controller.session.undoDepth, undoDepthBefore + 1);
        expect(controller.session.canUndo, isTrue);
        await tester.tap(find.byKey(const Key('c6-qa-undo-btn')));
        await tester.pumpAndSettle();
        final undoneAuto = _readDocumentCues(
          controller,
        ).firstWhere((c) => c.id == 'cap-auto-1');
        expect(undoneAuto.text, beforeAutoText);

        expect(controller.session.canRedo, isTrue);
        await tester.tap(find.byKey(const Key('c6-qa-redo-btn')));
        await tester.pumpAndSettle();
        final redoneAuto = _readDocumentCues(
          controller,
        ).firstWhere((c) => c.id == 'cap-auto-1');
        expect(redoneAuto.text, afterAuto.text);
      },
    );

    testWidgets(
      'T3: locked caption track fails closed with FIELD_LOCKED; clean track creates no empty undo entry',
      (tester) async {
        final lockedController = _createController(lockCaptionTrack: true);
        final lockedUndoBefore = lockedController.session.undoDepth;
        final lockedBefore = lockedController.nleDocument.toJson();

        await tester.pumpWidget(_wrapPanel(lockedController));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c6-qa-autofix-btn')));
        await tester.pumpAndSettle();

        expect(
          tester.widget<Text>(find.byKey(const Key('c6-qa-status'))).data,
          contains('FIELD_LOCKED'),
        );
        expect(lockedController.nleDocument.toJson(), lockedBefore);
        expect(lockedController.session.undoDepth, lockedUndoBefore);

        // Clean track: honest no-op, zero empty undo entry.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        final cleanController = _createController(cleanOnly: true);
        final cleanUndoBefore = cleanController.session.undoDepth;
        await tester.pumpWidget(_wrapPanel(cleanController));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c6-qa-autofix-btn')));
        await tester.pumpAndSettle();

        expect(
          tester.widget<Text>(find.byKey(const Key('c6-qa-status'))).data,
          contains('无需自动修复'),
        );
        expect(cleanController.session.undoDepth, cleanUndoBefore);
      },
    );

    testWidgets(
      'T4: viewports 1280x800, 390x844, and 844x390 keep >=48x48dp touch targets, zero overflow, zero modals, and 3 honesty locks',
      (tester) async {
        final controller = _createController();
        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          await tester.pumpWidget(_wrapPanel(controller, size: size));
          await tester.pumpAndSettle();

          for (final key in const [
            Key('c6-qa-preset-netflix'),
            Key('c6-qa-preset-youtube'),
            Key('c6-qa-preset-shortVideoVertical'),
            Key('c6-qa-inspect-btn'),
            Key('c6-qa-autofix-btn'),
            Key('c6-qa-undo-btn'),
            Key('c6-qa-redo-btn'),
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0));
            expect(rect.height, greaterThanOrEqualTo(48.0));
          }

          final honesty = tester.widget<Text>(
            find.byKey(const Key('c6-qa-honesty-locks')),
          );
          expect(honesty.data, contains('previewExportConsistent: false'));
          expect(honesty.data, contains('styleEffectId: null'));
          expect(honesty.data, contains('arbitraryAssLosslessRoundtrip: false'));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'T5: empty project shows honest empty state; multiple caption tracks fail closed without mutation',
      (tester) async {
        final emptyController = _createController(omitCaptionTrack: true);
        final emptyUndoBefore = emptyController.session.undoDepth;
        await tester.pumpWidget(_wrapPanel(emptyController));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('c6-qa-empty-state')), findsOneWidget);
        expect(emptyController.session.undoDepth, emptyUndoBefore);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        final multiController = _createController(twoCaptionTracks: true);
        final multiUndoBefore = multiController.session.undoDepth;
        final beforeMulti = multiController.nleDocument.toJson();
        await tester.pumpWidget(_wrapPanel(multiController));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c6-qa-autofix-btn')));
        await tester.pumpAndSettle();

        expect(
          tester.widget<Text>(find.byKey(const Key('c6-qa-status'))).data,
          contains('MULTIPLE_CAPTION_TRACKS_UNSUPPORTED'),
        );
        expect(multiController.nleDocument.toJson(), beforeMulti);
        expect(multiController.session.undoDepth, multiUndoBefore);
      },
    );

    test(
      'T6: static Web-safe and redline guard on caption_qa_autofix_panel.dart',
      () {
        final src = File(
          'lib/caption_qa_autofix_panel.dart',
        ).readAsStringSync();
        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'syncLock',
        ]) {
          expect(
            src.contains(forbidden),
            isFalse,
            reason: 'forbidden: $forbidden',
          );
        }
        expect(
          RegExp(r'Color\s*\(\s*0x').hasMatch(src),
          isFalse,
          reason:
              'must use Color(EditingBayTokens.xxx), never hardcoded Color(0x...)',
        );
      },
    );
  });
}
