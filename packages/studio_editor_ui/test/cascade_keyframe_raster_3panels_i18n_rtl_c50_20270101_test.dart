import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cascade_keyframe_raster_3panels_i18n.dart';
import 'package:studio_editor_ui/effect_dependency_cascade.dart';
import 'package:studio_editor_ui/inspector_raster_keyframe_controls.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/registered_keyframe_rows.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final RegExp _cjkRegExp = RegExp(r'[\u4e00-\u9fff]');

List<String> _collectRenderedTexts(WidgetTester tester) {
  final out = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final w = element.widget as Text;
    final data = w.data ?? w.textSpan?.toPlainText() ?? '';
    if (data.isNotEmpty) out.add(data);
  }
  return out;
}

Widget _wrapWithLocaleAndTheme({
  required WorkbenchLocaleStore? localeStore,
  required Widget child,
  EditingBayThemeController? themeController,
}) {
  final theme = (themeController ?? EditingBayThemeController()).themeData;
  Widget buildApp(TextDirection dir) => MaterialApp(
        theme: theme,
        themeAnimationDuration: Duration.zero,
        home: Directionality(
          textDirection: dir,
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: child,
              ),
            ),
          ),
        ),
      );

  if (localeStore == null) {
    return buildApp(TextDirection.ltr);
  }
  return WorkbenchLocaleScope(
    store: localeStore,
    child: AnimatedBuilder(
      animation: localeStore,
      builder: (context, _) => buildApp(
        localeStore.locale.isRtl ? TextDirection.rtl : TextDirection.ltr,
      ),
    ),
  );
}

void main() {
  group('Slice C50: Cascade, Registered Keyframe Rows & Raster Keyframe Controls 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);

        await tester.pumpWidget(
          _wrapWithLocaleAndTheme(
            localeStore: null,
            child: Column(
              children: [
                InspectorRasterKeyframeControls(
                  controller: controller,
                  effectType: 'crop',
                ),
                InspectorRasterKeyframeControls(
                  controller: controller,
                  effectType: 'colorBasic',
                ),
              ],
            ),
          ),
        );

        expect(find.byKey(InspectorRasterKeyframeControls.cropPanelKey), findsOneWidget);
        expect(find.byKey(InspectorRasterKeyframeControls.colorBasicPanelKey), findsOneWidget);
        expect(find.byKey(InspectorRasterKeyframeControls.addButtonKey('crop')), findsOneWidget);
        expect(find.byKey(InspectorRasterKeyframeControls.removeButtonKey('crop')), findsOneWidget);
        expect(find.text('裁剪光栅关键帧（crop）'), findsOneWidget);
        expect(find.text('基础调色光栅关键帧（colorBasic）'), findsOneWidget);
        expect(find.text('写入关键帧'), findsNWidgets(2));
        expect(find.text('移除关键帧'), findsNWidgets(2));
        expect(find.text('线性'), findsNWidgets(2));
        expect(find.text('定格'), findsNWidgets(2));

        expect(EffectCascadeNodeStatus.upToDate.labelZh, '最新');
        expect(EffectCascadeNodeStatus.stale.labelZh, '上游已变化，待重跑');
        const sampleRow = RegisteredKeyframeRow(
          trackId: 't1',
          fieldId: 'doc:opacity.value',
          source: RegisteredKeyframeSource.document,
          motionPropertyId: null,
          label: '',
          channel: AdmittedKeyframeChannel.opacity,
          effectEnabled: true,
          points: <RegisteredKeyframePoint>[],
        );
        expect(
          registeredKeyframeRowLabel(sampleRow),
          '文档 · 不透明度 (opacity.value) · 0',
        );
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates InspectorRasterKeyframeControls & interactive feedback without re-tapping, zero CJK in en/es/ar',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapWithLocaleAndTheme(
            localeStore: localeStore,
            child: Column(
              children: [
                InspectorRasterKeyframeControls(
                  controller: controller,
                  effectType: 'crop',
                ),
                InspectorRasterKeyframeControls(
                  controller: controller,
                  effectType: 'colorBasic',
                ),
              ],
            ),
          ),
        );

        // Trigger interactive feedback in zhHans before hot-switching
        await tester.tap(find.byKey(InspectorRasterKeyframeControls.addButtonKey('crop')));
        await tester.pumpAndSettle();

        for (final locale in <StudioUiLocale>[
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();
          final texts = _collectRenderedTexts(tester);
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final leaks = texts.where((t) => _cjkRegExp.hasMatch(t)).toList();
            expect(
              leaks,
              isEmpty,
              reason: 'Found CJK leak in ${locale.name}: $leaks',
            );
          }
          expect(find.text('写入关键帧'), findsNothing);
        }

        // Switch back to zhHans without re-tapping
        localeStore.selectLocale(StudioUiLocale.zhHans);
        await tester.pumpAndSettle();
        expect(find.text('裁剪光栅关键帧（crop）'), findsOneWidget);
        expect(find.text('写入关键帧'), findsNWidgets(2));
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while permanent pure-technical LTR guard isolates pure tokens',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapWithLocaleAndTheme(
            localeStore: localeStore,
            child: Column(
              children: [
                const EffectCascadeTechnicalStatusBadge(
                  status: CascadeStatusKey.stale,
                  technicalToken: 'DAG · cascade',
                  statusMessage: '检测到效果依赖环（CYCLE_42），已拒绝级联重跑',
                ),
                const RegisteredKeyframeTechnicalBadge(
                  isDocumentSource: true,
                  fieldId: 'doc:opacity.value',
                  pointCount: 2,
                ),
                InspectorRasterKeyframeControls(
                  controller: controller,
                  effectType: 'crop',
                ),
              ],
            ),
          ),
        );

        final outerDir = Directionality.of(
          tester.element(find.byKey(InspectorRasterKeyframeControls.cropPanelKey)),
        );
        expect(outerDir, TextDirection.rtl);

        for (final key in const <Key>[
          Key('c50_effect_cascade_technical_ltr'),
          Key('c50_registered_keyframe_technical_ltr'),
          Key('c50_raster_keyframe_technical_ltr'),
        ]) {
          final guardFinder = find.byKey(key);
          expect(guardFinder, findsOneWidget);
          final guardDir = tester.widget<Directionality>(guardFinder);
          expect(guardDir.textDirection, TextDirection.ltr);
        }

        // Verify all 5 locales for pure Dart helpers + custom code preservation
        for (final loc in StudioUiLocale.values) {
          final i18n = CascadeKeyframeRaster3PanelsStrings.forLocale(loc);
          final cyc = i18n.localizeCascadeText('检测到效果依赖环（CYCLE_42），已拒绝级联重跑');
          expect(cyc, contains('CYCLE_42'));
          final custom = i18n.localizeCascadeText('CUSTOM_USER_NOTE_99');
          expect(custom, 'CUSTOM_USER_NOTE_99');
          final unknownCodeWithZh = i18n.localizeEditFailure(
            'CUSTOM_ERR_77',
            '内部拒绝',
          );
          expect(unknownCodeWithZh, contains('CUSTOM_ERR_77'));
          final unknownCodeWithDetail = i18n.localizeEditFailure(
            'CUSTOM_ERR_77',
            'clip-99 out of bounds',
          );
          expect(unknownCodeWithDetail, 'CUSTOM_ERR_77: clip-99 out of bounds');
          if (loc == StudioUiLocale.en || loc == StudioUiLocale.es || loc == StudioUiLocale.ar) {
            expect(_cjkRegExp.hasMatch(unknownCodeWithZh), isFalse);
            expect(_cjkRegExp.hasMatch(unknownCodeWithDetail), isFalse);
          }
          for (final st in EffectCascadeNodeStatus.values) {
            final lbl = st.labelForLocale(loc);
            expect(lbl, isNotEmpty);
            if (loc == StudioUiLocale.en || loc == StudioUiLocale.es || loc == StudioUiLocale.ar) {
              expect(_cjkRegExp.hasMatch(lbl), isFalse);
            }
          }
          const row = RegisteredKeyframeRow(
            trackId: 't1',
            fieldId: 'doc:opacity.value',
            source: RegisteredKeyframeSource.document,
            motionPropertyId: null,
            label: '',
            channel: AdmittedKeyframeChannel.opacity,
            effectEnabled: false,
            points: <RegisteredKeyframePoint>[],
          );
          final rlbl = registeredKeyframeRowLabel(row, locale: loc);
          expect(rlbl, contains('opacity.value'));
          if (loc == StudioUiLocale.en || loc == StudioUiLocale.es || loc == StudioUiLocale.ar) {
            expect(_cjkRegExp.hasMatch(rlbl), isFalse);
            expect(_cjkRegExp.hasMatch(cyc), isFalse);
          }
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        for (final mode in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          final themeController = EditingBayThemeController(initial: EditingBayThemePreferences(skinMode: mode));
          addTearDown(themeController.dispose);
          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));

            await tester.pumpWidget(
              _wrapWithLocaleAndTheme(
                localeStore: localeStore,
                themeController: themeController,
                child: Column(
                  children: [
                    InspectorRasterKeyframeControls(
                      controller: controller,
                      effectType: 'crop',
                    ),
                    InspectorRasterKeyframeControls(
                      controller: controller,
                      effectType: 'colorBasic',
                    ),
                  ],
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    test(
      'T5: static zero non-comment hardcoded Chinese in all 3 C50 target files',
      () {
        const targets = <String>[
          'lib/effect_dependency_cascade.dart',
          'lib/registered_keyframe_rows.dart',
          'lib/inspector_raster_keyframe_controls.dart',
        ];
        for (final path in targets) {
          final lines = File(path).readAsLinesSync();
          final offending = <String>[];
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trimLeft();
            if (trimmed.startsWith('//') ||
                trimmed.startsWith('*') ||
                trimmed.startsWith('/*')) {
              continue;
            }
            if (_cjkRegExp.hasMatch(lines[i])) {
              offending.add('${i + 1}: ${lines[i]}');
            }
          }
          expect(
            offending,
            isEmpty,
            reason: 'Non-comment CJK found in $path:\n${offending.join('\n')}',
          );
        }
      },
    );

    test(
      'T6: static Web-safe, commercial redline & zero runtimeType.toString guard',
      () {
        const files = <String>[
          'lib/cascade_keyframe_raster_3panels_i18n.dart',
          'lib/effect_dependency_cascade.dart',
          'lib/registered_keyframe_rows.dart',
          'lib/inspector_raster_keyframe_controls.dart',
        ];
        const banned = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'DateTime.now',
          'Timer.',
          'runtimeType.toString',
          '剪映式',
        ];
        for (final path in files) {
          final file = File(path);
          expect(file.existsSync(), isTrue, reason: 'Missing $path');
          final src = file
              .readAsLinesSync()
              .where((line) {
                final t = line.trimLeft();
                return !t.startsWith('//') && !t.startsWith('*') && !t.startsWith('/*');
              })
              .join('\n');
          for (final token in banned) {
            expect(src.contains(token), isFalse, reason: '$path contains banned "$token"');
          }
        }
      },
    );
  });
}
