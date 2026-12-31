import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/bezier_curve_editor_card.dart';
import 'package:studio_editor_ui/closed_items_entry_shell.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_editor_ui/inspector_dip_to_color_controls.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

final RegExp _cjkPattern = RegExp(r'[\u4e00-\u9fff]');

List<String> _collectRenderedTexts(WidgetTester tester) {
  final out = <String>[];
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final s = w.data ?? w.textSpan?.toPlainText() ?? '';
    if (s.isNotEmpty) out.add(s);
  }
  return out;
}

Widget _buildAll4Panels({
  required ClosedItemsEntryController closedController,
  required EditorHwCodecController hwController,
  required KeyframeTrack bezierTrack,
  required ProfessionalWorkbenchController dipController,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
              height: 560,
              child: ClosedItemsEntryShell(
        controller: closedController,
        platform: ClosedItemsPlatform.linux,
      ),
            ),
      const SizedBox(height: 8),
      HwCodecDiagnosticsPanel(controller: hwController),
      const SizedBox(height: 8),
      BezierCurveEditorCard(track: bezierTrack),
      const SizedBox(height: 8),
      InspectorDipToColorTransitionControls(controller: dipController),
    ],
  );
}

void main() {
  const targetFiles = <String>[
    'lib/closed_items_entry_shell.dart',
    'lib/hw_codec_diagnostics_panel.dart',
    'lib/bezier_curve_editor_card.dart',
    'lib/inspector_dip_to_color_controls.dart',
  ];

  group('Slice X53: 4 UI Panels 5-Locale & Arabic RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final closed = ClosedItemsEntryController();
        addTearDown(closed.dispose);
        final hw = EditorHwCodecController();
        addTearDown(hw.dispose);
        final track = KeyframeTrack(
          property: 'opacity',
          keys: <BezierKeyframe>[
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final session = DesktopWorkbenchSession();
        session.selectClip(session.clips.first.id);
        final dip = ProfessionalWorkbenchController(session);

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 240,
                      child: NestedTimelineBreadcrumbSurface(
                      state: NestedTimelineViewState(
                        clipId: 'cmp-custom-01',
                        sequenceId: 'seq-child-01',
                        version: 'v1',
                        parentLabel: 'My Custom Root',
                        childLabel: 'Birthday Reel Cut',
                        fromRetainedSource: false,
                        sequence: const <String, dynamic>{
                          'id': 'seq-child-01',
                          'name': 'Birthday Reel Cut',
                          'tracks': <Object?>[],
                        },
                      ),
                      platform: ClosedItemsPlatform.linux,
                      onReturn: () {},
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildAll4Panels(
                      closedController: closed,
                      hwController: hw,
                      bezierTrack: track,
                      dipController: dip,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Hardware codec ports'));
        await tester.tap(find.text('Hardware codec ports'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('closed-compound-title')), findsOneWidget);
        expect(find.text('复合片段'), findsOneWidget);
        expect(find.text('时间线移动模式'), findsOneWidget);
        expect(find.text('四平台硬件编解码端口只读诊断报告'), findsOneWidget);
        expect(find.text('贝塞尔曲线 · opacity'), findsOneWidget);
        expect(find.text('应用纯色过渡'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 4 panels & interactive feedback without re-tapping, zero CJK in en/es/ar',
      (tester) async {
        final localeStore = WorkbenchLocaleStore();
        addTearDown(localeStore.dispose);
        final closed = ClosedItemsEntryController();
        addTearDown(closed.dispose);
        final hw = EditorHwCodecController();
        addTearDown(hw.dispose);
        final track = KeyframeTrack(
          property: 'opacity',
          keys: <BezierKeyframe>[
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final session = DesktopWorkbenchSession();
        session.selectClip(session.clips.first.id);
        final dip = ProfessionalWorkbenchController(session);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: ListenableBuilder(
              listenable: localeStore,
              builder: (context, _) {
                return MaterialApp(
                  theme: EditingBayTokens.themeData(),
                  home: Directionality(
                    textDirection: localeStore.chromeDirection,
                    child: Scaffold(
                      body: SingleChildScrollView(
                        child: _buildAll4Panels(
                          closedController: closed,
                          hwController: hw,
                          bezierTrack: track,
                          dipController: dip,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();

        // Trigger Dip-to-Color feedback in zh-CN, then hot-switch without re-tapping.
        await tester.ensureVisible(find.text('应用纯色过渡'));
        await tester.tap(find.text('应用纯色过渡'));
        await tester.pump();

        for (final locale in <StudioUiLocale>[
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pump();

          final rendered = _collectRenderedTexts(tester);
          expect(
            rendered.contains('复合片段'),
            isFalse,
            reason: 'ClosedItemsEntryShell must localize for $locale',
          );
          expect(
            rendered.contains('目标编码器候选'),
            isFalse,
            reason: 'HwCodecDiagnosticsPanel must localize for $locale',
          );
          expect(
            rendered.contains('显示速度曲线'),
            isFalse,
            reason: 'BezierCurveEditorCard must localize for $locale',
          );
          expect(
            rendered.contains('应用纯色过渡'),
            isFalse,
            reason: 'InspectorDipToColorTransitionControls must localize for $locale',
          );

          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final cjkLeaks = rendered
                .where((t) => _cjkPattern.hasMatch(t))
                .toList();
            expect(
              cjkLeaks,
              isEmpty,
              reason: 'Zero CJK leakage allowed in $locale, found: $cjkLeaks',
            );
          }
        }

        // Bidirectional hot-switch back to zh-CN.
        localeStore.selectLocale(StudioUiLocale.zhHans);
        await tester.pump();
        expect(find.text('复合片段'), findsOneWidget);
        expect(find.text('应用纯色过渡'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 4 permanent technical LTR guards isolate pure tokens',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);
        final closed = ClosedItemsEntryController();
        addTearDown(closed.dispose);
        final hw = EditorHwCodecController();
        addTearDown(hw.dispose);
        final track = KeyframeTrack(
          property: 'opacity',
          keys: <BezierKeyframe>[
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final session = DesktopWorkbenchSession();
        session.selectClip(session.clips.first.id);
        final dip = ProfessionalWorkbenchController(session);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: _buildAll4Panels(
                      closedController: closed,
                      hwController: hw,
                      bezierTrack: track,
                      dipController: dip,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('closed-compound-title'))),
          ),
          TextDirection.rtl,
        );

        const guardKeys = <Key>[
          Key('x53_closed_entry_technical_ltr'),
          Key('x53_hw_codec_technical_ltr'),
          Key('x53_bezier_curve_technical_ltr'),
          Key('x53_dip_to_color_technical_ltr'),
        ];

        for (final guardKey in guardKeys) {
          final finder = find.byKey(guardKey);
          expect(finder, findsOneWidget, reason: 'Missing LTR guard $guardKey');
          final dirWidget = tester.widget<Directionality>(finder);
          expect(dirWidget.textDirection, TextDirection.ltr);
          final texts = tester
              .widgetList<Text>(
                find.descendant(of: finder, matching: find.byType(Text)),
              )
              .map((t) => t.data ?? '')
              .join(' ');
          expect(texts.isNotEmpty, isTrue);
          expect(
            _cjkPattern.hasMatch(texts),
            isFalse,
            reason: 'LTR guard $guardKey must contain only pure technical tokens: $texts',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);
        final closed = ClosedItemsEntryController();
        addTearDown(closed.dispose);
        final hw = EditorHwCodecController();
        addTearDown(hw.dispose);
        final track = KeyframeTrack(
          property: 'opacity',
          keys: <BezierKeyframe>[
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final session = DesktopWorkbenchSession();
        session.selectClip(session.clips.first.id);
        final dip = ProfessionalWorkbenchController(session);

        for (final skin in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          final themeController = EditingBayThemeController(
            initial: EditingBayThemePreferences(
              skinMode: skin,
              accentPreset: EditingBayAccentPreset.iceBlue,
            ),
          );
          addTearDown(themeController.dispose);

          for (final viewport in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              WorkbenchLocaleScope(
                store: localeStore,
                child: MaterialApp(
                  theme: themeController.themeData,
                  themeAnimationDuration: Duration.zero,
                  home: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Scaffold(
                      body: SingleChildScrollView(
                        padding: const EdgeInsets.all(8),
                        child: _buildAll4Panels(
                          closedController: closed,
                          hwController: hw,
                          bezierTrack: track,
                          dipController: dip,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Zero overflow allowed under $skin @ $viewport',
            );
            expect(find.byType(Dialog), findsNothing);
          }
        }
      },
    );

    testWidgets(
      'T5: English mode preserves honesty tokens & custom breadcrumb/property names verbatim',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);
        final closed = ClosedItemsEntryController();
        addTearDown(closed.dispose);

        final hw = EditorHwCodecController();
        addTearDown(hw.dispose);
        final track = KeyframeTrack(
          property: 'opacity',
          keys: <BezierKeyframe>[
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final session = DesktopWorkbenchSession();
        session.selectClip(session.clips.first.id);
        final dip = ProfessionalWorkbenchController(session);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 240,
                        child: NestedTimelineBreadcrumbSurface(
                          state: NestedTimelineViewState(
                            clipId: 'cmp-custom-01',
                            sequenceId: 'seq-child-01',
                            version: 'v1',
                            parentLabel: 'My Custom Root',
                            childLabel: 'Birthday Reel Cut',
                            fromRetainedSource: false,
                            sequence: const <String, dynamic>{
                              'id': 'seq-child-01',
                              'name': 'Birthday Reel Cut',
                              'tracks': <Object?>[],
                            },
                          ),
                          platform: ClosedItemsPlatform.linux,
                          onReturn: () {},
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildAll4Panels(
                        closedController: closed,
                    hwController: hw,
                    bezierTrack: track,
                        dipController: dip,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Hardware codec ports'));
        await tester.tap(find.text('Hardware codec ports'));
        await tester.pumpAndSettle();

        final joined = _collectRenderedTexts(tester).join('\n');
        expect(joined.contains('My Custom Root'), isTrue);
        expect(joined.contains('Birthday Reel Cut'), isTrue);
        expect(joined.contains('opacity'), isTrue);
        expect(joined.contains('planned'), isTrue);
        expect(joined.contains('studio.fx/dipToColorTransition@1.0.0'), isTrue);
        expect(_cjkPattern.hasMatch(joined), isFalse);
      },
    );

    test(
      'T6: static Web-safe, commercial redline & zero non-comment CJK guard across all 4 X53 panels',
      () {
        final allSources = <String>[
          'lib/shell_hwcodec_bezier_dip_4panels_i18n.dart',
          ...targetFiles,
        ];
        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'runtimeType.toString',
          '剪映式',
        ];
        for (final rel in allSources) {
          final file = File(rel);
          expect(file.existsSync(), isTrue, reason: 'Missing $rel');
          final codeLines = file
              .readAsLinesSync()
              .where((line) {
                final t = line.trim();
                return !t.startsWith('//') &&
                    !t.startsWith('*') &&
                    !t.startsWith('/*');
              })
              .toList(growable: false);
          for (final token in forbidden) {
            expect(
              codeLines.any((line) => line.contains(token)),
              isFalse,
              reason: '$rel non-comment code must not contain "$token"',
            );
          }
        }
        for (final rel in targetFiles) {
          final lines = File(rel).readAsLinesSync();
          final cjkLines = <String>[];
          for (var i = 0; i < lines.length; i++) {
            final s = lines[i].trim();
            if (s.startsWith('//') || s.startsWith('*') || s.startsWith('/*')) {
              continue;
            }
            if (_cjkPattern.hasMatch(lines[i].split('//').first)) {
              cjkLines.add('${i + 1}: ${lines[i].trim()}');
            }
          }
          expect(
            cjkLines,
            isEmpty,
            reason: '$rel must have zero non-comment CJK lines, found:\n${cjkLines.join('\n')}',
          );
        }
      },
    );
  });
}
