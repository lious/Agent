import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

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

File _resolveEditorLib(String rel) {
  for (final p in [
    'packages/studio_editor_ui/lib/$rel',
    'lib/$rel',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('source file not found: $rel');
}

doc.ProjectDocument _loadDocument() {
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
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  final cues = <doc.CaptionCue>[
    doc.CaptionCue(
      'cap-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      'CustomCue_Alpha',
      manualFields: const {'text'},
    ),
    doc.CaptionCue(
      'cap-2',
      doc.TimeRange(doc.Q.of(2), doc.Q.of(2)),
      'CustomCue_Beta',
    ),
  ];
  raw['captions'] = [for (final c in cues) c.toProjectJson('t-cap-1')];
  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _createSessionWithCaptionAndKeyframe() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_loadDocument());
  session.toggleKeyframesExpanded();
  final clip = session.clips.first;
  session.selectClip(clip.id);
  session.professional.applyDocumentEditOperation(doc.SetOpacityKeyframe(clip.id, doc.Q.of(0), 0.5));
  session.editMessage = null;
  return session;
}

final RegExp _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

List<String> _collectVisibleTexts(WidgetTester tester) {
  final result = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (data.isNotEmpty) {
      result.add(data);
    }
  }
  return result;
}

Widget _wrapBothPanels({
  required DesktopWorkbenchSession session,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
}) {
  Widget buildBody(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: CaptionBatchDiagnosticsPanel(
                controller: session.professional,
              ),
            ),
          ),
          SizedBox(
            height: 240,
            child: ProTimelineEditor(session: session),
          ),
        ],
      ),
    );
  }

  Widget buildApp(ThemeData theme) {
    if (localeStore == null) {
      return MaterialApp(
        theme: theme,
        themeAnimationDuration: Duration.zero,
        home: Builder(builder: buildBody),
      );
    }
    return WorkbenchLocaleHost(
      store: localeStore,
      builder: (context) => MaterialApp(
        theme: theme,
        themeAnimationDuration: Duration.zero,
        home: Directionality(
          textDirection: localeStore.chromeDirection,
          child: Builder(builder: buildBody),
        ),
      ),
    );
  }

  if (themeController == null) {
    return buildApp(EditingBayTokens.themeData());
  }
  return WorkbenchThemeHost(
    controller: themeController,
    child: AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => buildApp(themeController.themeData),
    ),
  );
}

void main() {
  group('Slice C51: Caption Batch & Pro Timeline 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = _createSessionWithCaptionAndKeyframe();
        addTearDown(session.dispose);

        await tester.pumpWidget(_wrapBothPanels(session: session));
        await tester.pumpAndSettle();

        expect(find.text('全部 (2)'), findsOneWidget);
        expect(find.text('模拟 ASR 重跑'), findsOneWidget);
        expect(find.text('分割'), findsOneWidget);
        expect(find.text('提升删除'), findsOneWidget);
        expect(find.text('提取删除'), findsOneWidget);
        expect(find.text('撤销'), findsWidgets);
        expect(find.text('重做'), findsWidgets);
        expect(
          find.byKey(const Key('c51_caption_batch_technical_ltr')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('c51_pro_timeline_technical_ltr')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates live interactive banners, C50 keyframe row labels & context menu with stable action IDs (zero UI CJK in en/es/ar)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = _createSessionWithCaptionAndKeyframe();
        addTearDown(session.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapBothPanels(session: session, localeStore: localeStore),
        );
        await tester.pumpAndSettle();

        // Trigger a real interactive status error in zh-CN (empty find replace)
        await tester.ensureVisible(
          find.byKey(CaptionBatchDiagnosticsPanel.replaceAllButtonKey),
        );
        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.replaceAllButtonKey),
        );
        await tester.pumpAndSettle();
        expect(find.text('请输入要查找的字幕关键词'), findsOneWidget);

        // Hot-switch across all 5 locales and back to zhHans without re-tapping
        for (final target in const [
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
          StudioUiLocale.zhHans,
        ]) {
          localeStore.selectLocale(target);
          await tester.pumpAndSettle();

          if (target == StudioUiLocale.en ||
              target == StudioUiLocale.es ||
              target == StudioUiLocale.ar) {
            final texts = _collectVisibleTexts(tester);
            final cjkLeaks = texts
                .where((t) => _cjkRegex.hasMatch(t))
                .toList(growable: false);
            expect(
              cjkLeaks,
              isEmpty,
              reason: 'Unexpected CJK UI leaks in $target: $cjkLeaks',
            );
          }

          if (target == StudioUiLocale.en) {
            // Live hot-switched error banner without re-pressing button
            expect(find.text('Enter a caption keyword to find'), findsOneWidget);
            // ProTimeline toolbar in English
            expect(find.text('Split'), findsOneWidget);
            expect(find.text('Lift Delete'), findsOneWidget);
            expect(find.text('Extract Delete'), findsOneWidget);
            expect(find.textContaining('Opacity (opacity.value)'), findsWidgets);
            // Custom user caption text preserved verbatim
            expect(find.textContaining('CustomCue_Alpha'), findsWidgets);
          }
        }

        // Verify right-click context menu in English executes real action via stable ID
        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        final firstClip = session.clips.first;
        final initialMuted = firstClip.muted;
        final clipFinder = find.textContaining(firstClip.label).first;
        await tester.tap(clipFinder, buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();
        expect(find.text('Mute'), findsOneWidget);
        await tester.tap(find.text('Mute'));
        await tester.pumpAndSettle();
        expect(session.clips.first.muted, !initialMuted);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while both permanent pure-technical LTR guards stay LTR',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = _createSessionWithCaptionAndKeyframe();
        addTearDown(session.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapBothPanels(session: session, localeStore: localeStore),
        );
        await tester.pumpAndSettle();

        final outerDir = Directionality.of(
          tester.element(find.byType(CaptionBatchDiagnosticsPanel)),
        );
        expect(outerDir, TextDirection.rtl);

        for (final keyName in const [
          'c51_caption_batch_technical_ltr',
          'c51_pro_timeline_technical_ltr',
        ]) {
          final finder = find.byKey(Key(keyName));
          expect(finder, findsOneWidget, reason: 'Missing LTR guard $keyName');
          final guardDir = Directionality.of(tester.element(finder));
          expect(
            guardDir,
            TextDirection.ltr,
            reason: 'Guard $keyName must stay TextDirection.ltr in Arabic RTL',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (tester) async {
        final viewports = const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        final skins = const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];

        for (final skin in skins) {
          for (final size in viewports) {
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));

            final session = _createSessionWithCaptionAndKeyframe();
            final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            final themeController = EditingBayThemeController(initial: EditingBayThemePreferences(skinMode: skin));

            await tester.pumpWidget(
              _wrapBothPanels(
                session: session,
                localeStore: localeStore,
                themeController: themeController,
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(Dialog), findsNothing);
            expect(find.byType(AlertDialog), findsNothing);

            localeStore.dispose();
            themeController.dispose();
            session.dispose();
          }
        }
      },
    );

    test(
      'T5: static zero non-comment CJK & stable context-menu action ID guard',
      () {
        for (final rel in const [
          'caption_batch_diagnostics_panel.dart',
          'pro_timeline_editor.dart',
        ]) {
          final lines = _resolveEditorLib(rel).readAsLinesSync();
          final cjkLines = <int>[];
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trimLeft();
            if (trimmed.startsWith('//') || trimmed.startsWith('*')) continue;
            if (_cjkRegex.hasMatch(lines[i])) {
              cjkLines.add(i + 1);
            }
          }
          expect(
            cjkLines,
            isEmpty,
            reason: '$rel still has non-comment CJK lines: $cjkLines',
          );
        }

        final proSource =
            _resolveEditorLib('pro_timeline_editor.dart').readAsStringSync();
        expect(proSource.contains("case '分割':"), isFalse);
        expect(proSource.contains("case '增益 +3 dB':"), isFalse);
      },
    );

    test(
      'T6: static Web-safe, commercial redline & zero runtimeType.toString guard',
      () {
        for (final rel in const [
          'caption_batch_pro_timeline_i18n.dart',
          'caption_batch_diagnostics_panel.dart',
          'pro_timeline_editor.dart',
        ]) {
          final src = _resolveEditorLib(rel).readAsStringSync();
          expect(src.contains('dart:io'), isFalse, reason: '$rel uses dart:io');
          expect(
            src.contains('dart:ffi'),
            isFalse,
            reason: '$rel uses dart:ffi',
          );
          expect(
            src.contains('dart:isolate'),
            isFalse,
            reason: '$rel uses dart:isolate',
          );
          expect(
            src.contains('runtimeType.toString'),
            isFalse,
            reason: '$rel uses runtimeType.toString',
          );
          expect(
            src.contains('剪映式'),
            isFalse,
            reason: '$rel leaks internal term 剪映式',
          );
        }
      },
    );
  });
}
