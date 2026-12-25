import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_bilingual_export_panel.dart';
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

doc.ProjectDocument _loadBaseDocument({bool emptyCaptions = false}) {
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

  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  if (emptyCaptions) {
    raw['captions'] = <Object>[];
  } else {
    raw['captions'] = [
      doc.CaptionCue(
        'cap-bi-1',
        doc.TimeRange(doc.Q.of(1), doc.Q.of(3)),
        '🎬 你好世界\n第二行测试',
        language: 'zh',
        manualFields: const <String>{'text', 'timing'},
      ).toProjectJson('t-cap-1'),
      doc.CaptionCue(
        'cap-bi-2',
        doc.TimeRange(doc.Q.of(5), doc.Q.of(3)),
        'مرحبا بالعالم',
        language: 'zh',
      ).toProjectJson('t-cap-1'),
    ];
  }

  return doc.ProjectDocument.fromJson(raw);
}

ProfessionalWorkbenchController _createController({
  bool emptyCaptions = false,
}) {
  final document = _loadBaseDocument(emptyCaptions: emptyCaptions);
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(document);
  return session.professional;
}

Widget _wrapPanel(
  ProfessionalWorkbenchController controller, {
  Size size = const Size(1280, 800),
  CaptionBilingualFontPreset initialFontPreset =
      CaptionBilingualFontPreset.crossScriptFallback,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: SingleChildScrollView(
          child: CaptionBilingualExportPanel(
            controller: controller,
            initialFontPreset: initialFontPreset,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Slice C7: CaptionBilingualExportPanel', () {
    testWidgets(
      'T1: edits secondary translations inline, audits SRT/VTT/ASS sidecars with dual scripts, and never mutates timeline cues or burns in',
      (tester) async {
        final controller = _createController();
        final beforeDoc = controller.nleDocument.toJson();

        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('c7-secondary-input-cap-bi-1')),
          'Hello World 🌍',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('c7-audit-srt')), findsOneWidget);
        expect(find.byKey(const Key('c7-audit-vtt')), findsOneWidget);
        expect(find.byKey(const Key('c7-audit-ass')), findsOneWidget);

        final assText =
            tester.widget<Text>(find.byKey(const Key('c7-audit-ass'))).data ??
            '';
        expect(assText, contains('ASS'));
        expect(assText, contains('Han'));
        expect(assText, contains('Latn'));

        // Original timeline captions, manualFields, and zero burn-in stay intact.
        expect(controller.nleDocument.toJson(), beforeDoc);
        expect(controller.nleDocument.toJson()['styleEffectId'], isNull);
      },
    );

    testWidgets(
      'T2: toggles BilingualStack, secondary language/RTL direction, and preserves unsaved draft across playhead notifications',
      (tester) async {
        final controller = _createController();
        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('c7-secondary-input-cap-bi-1')),
          'مرحبا بالعالم',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c7-stack-primaryBelow')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('c7-lang-ar')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('c7-dir-rtl')));
        await tester.pumpAndSettle();

        // Playhead seek must not wipe the in-progress translation draft.
        controller.session.scrubTo(3500000);
        await tester.pumpAndSettle();

        final field = tester.widget<TextField>(
          find.byKey(const Key('c7-secondary-input-cap-bi-1')),
        );
        expect(field.controller?.text, 'مرحبا بالعالم');

        final summary =
            tester.widget<Text>(find.byKey(const Key('c7-summary'))).data ?? '';
        expect(summary, contains('primaryBelow'));
        expect(summary, contains('ar'));
        expect(summary, contains('rtl'));
      },
    );

    testWidgets(
      'T3: ASS font fallback presets accurately surface strictNone, crossScriptFallback, and missingRequested',
      (tester) async {
        final controller = _createController();
        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('c7-font-strictNone')));
        await tester.pumpAndSettle();
        final strictAss =
            tester.widget<Text>(find.byKey(const Key('c7-audit-ass'))).data ??
            '';
        expect(strictAss, contains('拦截'));

        await tester.tap(find.byKey(const Key('c7-font-crossScriptFallback')));
        await tester.pumpAndSettle();
        final fallbackAss =
            tester.widget<Text>(find.byKey(const Key('c7-audit-ass'))).data ??
            '';
        expect(fallbackAss, contains('Noto Sans'));

        await tester.tap(find.byKey(const Key('c7-font-missingRequested')));
        await tester.pumpAndSettle();
        final missingAss =
            tester.widget<Text>(find.byKey(const Key('c7-audit-ass'))).data ??
            '';
        expect(missingAss, contains('拦截'));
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
            Key('c7-stack-secondaryBelow'),
            Key('c7-stack-primaryBelow'),
            Key('c7-lang-en'),
            Key('c7-lang-zh'),
            Key('c7-lang-ar'),
            Key('c7-dir-auto'),
            Key('c7-dir-ltr'),
            Key('c7-dir-rtl'),
            Key('c7-font-strictNone'),
            Key('c7-font-crossScriptFallback'),
            Key('c7-font-missingRequested'),
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0));
            expect(rect.height, greaterThanOrEqualTo(48.0));
          }

          final honesty =
              tester
                  .widget<Text>(find.byKey(const Key('c7-honesty-locks')))
                  .data ??
              '';
          expect(honesty, contains('previewExportConsistent: false'));
          expect(honesty, contains('styleEffectId: null'));
          expect(honesty, contains('arbitraryAssLosslessRoundtrip: false'));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'T5: empty project shows honest empty state; invalid NUL secondary text fails closed inline without mutating document',
      (tester) async {
        final emptyController = _createController(emptyCaptions: true);
        await tester.pumpWidget(_wrapPanel(emptyController));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('c7-empty-state')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        final controller = _createController();
        final beforeDoc = controller.nleDocument.toJson();
        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('c7-secondary-input-cap-bi-1')),
          'bad\u0000text',
        );
        await tester.pumpAndSettle();

        final errorText =
            tester.widget<Text>(find.byKey(const Key('c7-error-banner'))).data ??
            '';
        expect(errorText, contains('BILINGUAL_CUE_INVALID'));
        expect(controller.nleDocument.toJson(), beforeDoc);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'T6: static Web-safe and redline guard on caption_bilingual_export_panel.dart',
      () {
        final src = File(
          'lib/caption_bilingual_export_panel.dart',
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
