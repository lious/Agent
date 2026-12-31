// Slice C49 TDD (2027-01-01): 5-locale i18n + Arabic RTL for 4 panels:
// - Nerf3dgsL1InspectionPanel
// - Phase7ModelRuntimeSettingsCard
// - InspectorRemainingTransitionsControls
// - InspectorIrisWipeTransitionControls
//
// Honest scope: Cloud Linux static analysis and serial Flutter Widget tests
// only; does not claim physical device verification, OS locale/theme native
// listeners, cross-restart persistence, paid APIs, model weight downloads,
// store publishing, or six-platform completion.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_iris_wipe_controls.dart';
import 'package:studio_editor_ui/inspector_remaining_transitions_controls.dart';
import 'package:studio_editor_ui/nerf_3dgs_l1_inspection_panel.dart';
import 'package:studio_editor_ui/phase7_model_runtime_settings.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'professional/project_fixture.dart';

final RegExp _cjk = RegExp(r'[\u4e00-\u9fff]');

doc.ProjectDocument _threeClips() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _buildSession() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_threeClips());
  session.selectClip('clip-0');
  return session;
}

Widget _buildAllFourPanels(DesktopWorkbenchSession session) {
  final desktopProfile =
      StudioPlatformUxProfile.forKind(StudioPlatformUxKind.linuxDesktop);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Nerf3dgsL1InspectionPanel(),
      const SizedBox(height: 12),
      Phase7ModelRuntimeSettingsCard(profile: desktopProfile),
      const SizedBox(height: 12),
      InspectorRemainingTransitionsControls(controller: session.professional),
      const SizedBox(height: 12),
      InspectorIrisWipeTransitionControls(controller: session.professional),
    ],
  );
}

Widget _host({
  required Widget child,
  WorkbenchLocaleStore? localeStore,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
}) {
  final themeData = EditingBayTokens.themeDataFor(skinMode: skinMode);
  if (localeStore == null) {
    return MaterialApp(
      theme: themeData,
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    );
  }
  return WorkbenchLocaleScope(
    store: localeStore,
    child: Builder(
      builder: (context) {
        final dir =
            WorkbenchLocaleScope.maybeOf(context)?.chromeDirection ??
            TextDirection.ltr;
        return MaterialApp(
          theme: themeData,
          home: Directionality(
            textDirection: dir,
            child: Scaffold(
              body: SingleChildScrollView(child: child),
            ),
          ),
        );
      },
    ),
  );
}

List<String> _collectRenderedTexts(WidgetTester tester) {
  final out = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data;
    if (data != null && data.isNotEmpty) {
      out.add(data);
    }
  }
  for (final element in find.byType(TextField).evaluate()) {
    final widget = element.widget as TextField;
    final label = widget.decoration?.labelText;
    if (label != null && label.isNotEmpty) {
      out.add(label);
    }
  }
  return out;
}

void main() {
  group('Slice C49: 4 panels 5-locale i18n & Arabic RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy and preserves public Keys',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = _buildSession();
        addTearDown(session.dispose);
        await tester.pumpWidget(_host(child: _buildAllFourPanels(session)));
        await tester.pumpAndSettle();

        expect(find.text('NeRF / 3DGS 元数据检视（L1）'), findsOneWidget);
        expect(find.text('本地模型与跨端算力路由'), findsOneWidget);
        expect(find.text('交叉叠化转场（Dissolve）'), findsOneWidget);
        expect(
          find.text('圆形虹膜擦除（Iris Wipe）studio.fx/irisWipeTransition@1.0.0'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('p7-model-runtime-settings')), findsOneWidget);
        expect(find.byKey(const Key('inspector-iris-mode-open')), findsOneWidget);
        expect(find.byKey(const Key('inspector-iris-mode-close')), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 4 panels across zhHans/en/ja/es/ar with zero CJK in en/es/ar',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = _buildSession();
        addTearDown(session.dispose);
        final localeStore = WorkbenchLocaleStore(
          initial: StudioUiLocale.zhHans,
        );
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _host(
            localeStore: localeStore,
            child: _buildAllFourPanels(session),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('NeRF / 3DGS 元数据检视（L1）'), findsOneWidget);
        expect(find.text('本地模型与跨端算力路由'), findsOneWidget);
        expect(find.text('交叉叠化转场（Dissolve）'), findsOneWidget);
        expect(find.text('应用虹膜擦除'), findsOneWidget);

        // Trigger live status feedback in zh-CN BEFORE hot-switching (no re-click!).
        final refreshBtn = find.byKey(const Key('p9-handoff-refresh'));
        await tester.ensureVisible(refreshBtn);
        await tester.tap(refreshBtn);
        final inspectBtn = find.byKey(const Key('nerf3dgs-l1-inspect'));
        await tester.ensureVisible(inspectBtn);
        await tester.tap(inspectBtn);
        await tester.pumpAndSettle();
        expect(find.textContaining('跨端断点接力：status='), findsOneWidget);
        expect(find.textContaining('未提供内容'), findsOneWidget);

        // English (without re-clicking buttons: existing feedback must hot-translate!)
        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        expect(find.text('NeRF / 3DGS Metadata Inspection (L1)'), findsOneWidget);
        expect(
          find.text('Local Model & Cross-Device Compute Routing'),
          findsOneWidget,
        );
        expect(find.text('Cross Dissolve Transition'), findsOneWidget);
        expect(find.text('Apply Iris Wipe'), findsOneWidget);
        final enTexts = _collectRenderedTexts(tester);
        expect(
          enTexts.where((s) => _cjk.hasMatch(s)).toList(),
          isEmpty,
          reason: 'English mode must have zero CJK characters',
        );

        // Japanese
        localeStore.selectLocale(StudioUiLocale.ja);
        await tester.pumpAndSettle();
        expect(find.text('NeRF / 3DGS メタデータ検査（L1）'), findsOneWidget);
        expect(find.text('ローカルモデルとクロスデバイス計算ルーティング'), findsOneWidget);
        expect(find.text('クロスディゾルブ（Dissolve）'), findsOneWidget);
        expect(find.text('アイリスワイプを適用'), findsOneWidget);

        // Spanish
        localeStore.selectLocale(StudioUiLocale.es);
        await tester.pumpAndSettle();
        expect(
          find.text('Inspección de metadatos NeRF / 3DGS (L1)'),
          findsOneWidget,
        );
        expect(
          find.text('Modelo local y enrutamiento de cómputo multidispositivo'),
          findsOneWidget,
        );
        expect(find.text('Transición de disolución (Dissolve)'), findsOneWidget);
        expect(find.text('Aplicar barrido iris'), findsOneWidget);
        final esTexts = _collectRenderedTexts(tester);
        expect(
          esTexts.where((s) => _cjk.hasMatch(s)).toList(),
          isEmpty,
          reason: 'Spanish mode must have zero CJK characters',
        );

        // Arabic
        localeStore.selectLocale(StudioUiLocale.ar);
        await tester.pumpAndSettle();
        expect(
          find.text('فحص بيانات NeRF / 3DGS الوصفية (L1)'),
          findsOneWidget,
        );
        expect(
          find.text('النماذج المحلية وتوجيه الحوسبة عبر الأجهزة'),
          findsOneWidget,
        );
        expect(find.text('انتقال التلاشي المتقاطع (Dissolve)'), findsOneWidget);
        expect(find.text('تطبيق مسح القزحية'), findsOneWidget);
        final arTexts = _collectRenderedTexts(tester);
        expect(
          arTexts.where((s) => _cjk.hasMatch(s)).toList(),
          isEmpty,
          reason: 'Arabic mode must have zero CJK characters',
        );
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 4 permanent technical LTR guards isolate pure tokens',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = _buildSession();
        addTearDown(session.dispose);
        final localeStore = WorkbenchLocaleStore(
          initial: StudioUiLocale.ar,
        );
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _host(
            localeStore: localeStore,
            child: _buildAllFourPanels(session),
          ),
        );
        await tester.pumpAndSettle();

        final panelContext = tester.element(
          find.byType(Nerf3dgsL1InspectionPanel),
        );
        expect(Directionality.of(panelContext), TextDirection.rtl);

        const expectedGuards = <String, String>{
          'c49-nerf-3dgs-technical-ltr': 'PLY / NeRF · L1',
          'c49-model-runtime-technical-ltr': '7.03 / 8.03 / 9.04',
          'c49-transitions-technical-ltr': 'Dissolve · Luma · G10',
          'c49-iris-wipe-technical-ltr': 'Iris Wipe (open/close)',
        };

        for (final entry in expectedGuards.entries) {
          final finder = find.byKey(Key(entry.key));
          expect(finder, findsOneWidget, reason: 'missing guard ${entry.key}');
          final dir = tester.widget<Directionality>(finder);
          expect(dir.textDirection, TextDirection.ltr);
          final textWidget = tester.widget<Text>(
            find.descendant(of: finder, matching: find.byType(Text)),
          );
          expect(textWidget.data, entry.value);
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (WidgetTester tester) async {
        final modes = <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final mode in modes) {
          for (final vp in viewports) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;

            final session = _buildSession();
            final localeStore = WorkbenchLocaleStore(
              initial: StudioUiLocale.ar,
            );

            await tester.pumpWidget(
              _host(
                localeStore: localeStore,
                skinMode: mode,
                child: _buildAllFourPanels(session),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'zero overflow in $mode @ $vp',
            );
            expect(find.byType(Dialog), findsNothing);

            localeStore.dispose();
            session.dispose();
          }
        }
        tester.view.reset();
      },
    );

    testWidgets(
      'T5: English mode preserves L1/runtime honesty boundaries and CLIP_NOT_FOUND/TRANSITION_RANGE prefixes without CJK',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = _buildSession();
        addTearDown(session.dispose);
        final localeStore = WorkbenchLocaleStore(
          initial: StudioUiLocale.en,
        );
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _host(
            localeStore: localeStore,
            child: _buildAllFourPanels(session),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('nerfOr3dgsOpened = false'),
          findsOneWidget,
        );
        expect(
          find.textContaining('7.03/8.03/9.04'),
          findsOneWidget,
        );

        // Trigger TRANSITION_RANGE error in English mode on Iris Wipe.
        final beforeField = find.byKey(const Key('inspector-iris-before'));
        final afterField = find.byKey(const Key('inspector-iris-after'));
        await tester.ensureVisible(beforeField);
        await tester.enterText(beforeField, '0');
        await tester.enterText(afterField, '0');
        final applyBtn = find.byKey(const Key('inspector-iris-apply'));
        await tester.ensureVisible(applyBtn);
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('TRANSITION_RANGE'), findsOneWidget);
        final enTexts = _collectRenderedTexts(tester);
        expect(
          enTexts.where((s) => _cjk.hasMatch(s)).toList(),
          isEmpty,
          reason: 'English error state must have zero CJK leakage',
        );
      },
    );

    test(
      'T6: static Web-safe, commercial redline, zero runtimeType.toString & zero non-comment CJK in 4 target panels',
      () {
        const targets = <String>[
          'lib/nerf_3dgs_l1_inspection_panel.dart',
          'lib/phase7_model_runtime_settings.dart',
          'lib/inspector_remaining_transitions_controls.dart',
          'lib/inspector_iris_wipe_controls.dart',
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

        for (final path in targets) {
          final src = File(path).readAsStringSync();
          final codeOnly = src
              .split('\n')
              .where((l) => !l.trimLeft().startsWith('//'))
              .join('\n');
          for (final bad in forbidden) {
            expect(
              codeOnly.contains(bad),
              isFalse,
              reason: '$path contains $bad',
            );
          }
          final cjkLines = <String>[];
          final lines = src.split('\n');
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trimLeft();
            if (trimmed.startsWith('//') ||
                trimmed.startsWith('///') ||
                trimmed.startsWith('*')) {
              continue;
            }
            if (_cjk.hasMatch(trimmed)) {
              cjkLines.add('L${i + 1}: $trimmed');
            }
          }
          expect(
            cjkLines,
            isEmpty,
            reason: '$path still has non-comment CJK: $cjkLines',
          );
        }

        // Also verify the new i18n file exists and is Web-safe with zero runtimeType.toString.
        final i18nFile =
            File('lib/inspector_3d_runtime_transitions_4panels_i18n.dart');
        expect(i18nFile.existsSync(), isTrue);
        final i18nSrc = i18nFile
            .readAsStringSync()
            .split('\n')
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');
        for (final bad in forbidden) {
          expect(
            i18nSrc.contains(bad),
            isFalse,
            reason: 'i18n file contains $bad',
          );
        }
      },
    );
  });
}
