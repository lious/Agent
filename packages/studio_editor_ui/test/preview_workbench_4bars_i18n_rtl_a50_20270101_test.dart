import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/panel_edit_session_bar.dart';
import 'package:studio_editor_ui/preview_transform_handle_overlay.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/sequence_background_rgba_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'professional/project_fixture.dart';

final RegExp _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

doc.ProjectDocument _buildTransformDoc({bool lockVideoTrack = false}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  videoTrack['locked'] = lockVideoTrack;
  final videoTemplate =
      jsonDecode(jsonEncode((videoTrack['items'] as List).first))
          as Map<String, dynamic>;
  videoTemplate['id'] = 'clip-v1';
  videoTrack['items'] = [videoTemplate];
  return doc.ProjectDocument.fromJson(raw);
}

doc.ProjectDocument _buildBgDoc({String sequenceId = 'seq-bg-a50'}) {
  final base = doc.ProjectDocument.empty(
    projectId: 'proj-a50-bg',
    namespace: Namespace('studio', 'local', 'test'),
    title: 'A50 Sequence Bg Test',
  );
  final raw = base.toJson();
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['id'] = sequenceId;
  raw['rootSequenceId'] = sequenceId;
  return doc.ProjectDocument.fromJson(raw);
}

List<String> _collectAllVisibleTexts(WidgetTester tester) {
  final texts = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final s = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (s.isNotEmpty) texts.add(s);
  }
  return texts;
}

Widget _buildAll4Bars({
  required DesktopWorkbenchSession session,
  required doc.ProjectDocument bgDoc,
  required ValueChanged<doc.EditOperation> onEmitBgOp,
  String panelLabel = '滤镜',
  String? pendingTabLabel,
  bool panelHasChanges = true,
  int panelOpCount = 2,
  WorkbenchLocaleStore? localeStore,
  ThemeData? theme,
}) {
  final body = ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: PreferProxyPreviewSwitch(session: session),
            ),
            SmartPreRenderStatusBar(session: session),
            BackgroundIdleSchedulerStatusBar(session: session),
            const SizedBox(height: 8),
            SizedBox(
              height: 300,
              child: PreviewTransformHandleOverlay(
                controller: session.professional,
                enabled: true,
                child: const SizedBox.expand(key: Key('a50-mock-monitor')),
              ),
            ),
            const SizedBox(height: 8),
            SequenceBackgroundRgbaStrip(
              document: bgDoc,
              onEmitOperation: onEmitBgOp,
            ),
            const SizedBox(height: 8),
            PanelEditSessionBar(
              label: panelLabel,
              opCount: panelOpCount,
              hasChanges: panelHasChanges,
              compact: false,
              pendingTabLabel: pendingTabLabel,
              localUndoDepth: 2,
              localRedoDepth: 1,
              onLocalUndo: () {},
              onLocalRedo: () {},
              onCancel: () {},
              onApply: () {},
            ),
          ],
        ),
      );
    },
  );

  if (localeStore == null) {
    return MaterialApp(
      theme: theme ?? EditingBayTokens.themeData(),
      home: Scaffold(body: body),
    );
  }

  return AnimatedBuilder(
    animation: localeStore,
    builder: (context, _) => WorkbenchLocaleScope(
      store: localeStore,
      child: MaterialApp(
        theme: theme ?? EditingBayTokens.themeData(),
        home: Directionality(
          textDirection: localeStore.chromeDirection,
          child: Scaffold(body: body),
        ),
      ),
    ),
  );
}

void main() {
  group('Slice A50: 4 Preview & Workbench Control Bars 5-Locale & Arabic RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_buildTransformDoc());
        session.selectClip('clip-v1');
        final bgDoc = _buildBgDoc();

        await tester.pumpWidget(
          _buildAll4Bars(
            session: session,
            bgDoc: bgDoc,
            onEmitBgOp: (_) {},
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('prefer-proxy-preview-toggle')), findsOneWidget);
        expect(find.byKey(const Key('smart-prerender-status-bar')), findsOneWidget);
        expect(find.byKey(const Key('p10-bg-scheduler-status-bar')), findsOneWidget);
        expect(find.byKey(PreviewTransformHandleOverlay.hudKey), findsOneWidget);
        expect(find.byKey(const Key('seq-bg-apply-btn')), findsOneWidget);
        expect(find.byKey(const Key('panel-session-desktop-banner')), findsOneWidget);

        expect(find.textContaining('母版'), findsWidgets);
        expect(find.text('当前无预渲染区段'), findsWidgets);
        expect(find.text('复位'), findsOneWidget);
        expect(find.text('磁吸'), findsOneWidget);
        expect(find.text('应用背景色'), findsOneWidget);
        expect(find.text('✕ 取消'), findsOneWidget);
        expect(find.text('✓ 应用'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 4 bars including interactive state without re-tapping & zero CJK in en/es/ar',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_buildTransformDoc());
        session.selectClip('clip-v1');
        final bgDoc = _buildBgDoc();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _buildAll4Bars(
            session: session,
            bgDoc: bgDoc,
            onEmitBgOp: (_) {},
            panelLabel: '滤镜',
            localeStore: localeStore,
          ),
        );
        await tester.pumpAndSettle();

        // Trigger interactive feedback / non-empty state in zh-CN first:
        session.seedDemoPreRenderSegments();
        session.seedDemoBackgroundSchedulerJobs();
        await tester.enterText(find.byKey(const Key('seq-bg-input-r')), '-0.5');
        await tester.pumpAndSettle();

        expect(find.textContaining('TIMELINE_BACKGROUND_UNSUPPORTED'), findsOneWidget);
        expect(find.textContaining('智能预渲染'), findsWidgets);

        // Hot-switch to English WITHOUT re-tapping or re-entering text!
        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();

        expect(find.text('Reset'), findsOneWidget);
        expect(find.text('Snap'), findsOneWidget);
        expect(find.text('Apply Background'), findsOneWidget);
        expect(find.text('✕ Cancel'), findsOneWidget);
        expect(find.text('✓ Apply'), findsOneWidget);
        expect(find.textContaining('TIMELINE_BACKGROUND_UNSUPPORTED'), findsOneWidget);
        for (final t in _collectAllVisibleTexts(tester)) {
          expect(
            _cjkRegex.hasMatch(t),
            isFalse,
            reason: 'Unexpected CJK in English mode: "$t"',
          );
        }

        // Hot-switch to Japanese
        localeStore.selectLocale(StudioUiLocale.ja);
        await tester.pumpAndSettle();
        expect(find.text('リセット'), findsOneWidget);
        expect(find.text('スナップ'), findsOneWidget);

        // Hot-switch to Spanish — zero CJK
        localeStore.selectLocale(StudioUiLocale.es);
        await tester.pumpAndSettle();
        expect(find.text('Restablecer'), findsOneWidget);
        for (final t in _collectAllVisibleTexts(tester)) {
          expect(
            _cjkRegex.hasMatch(t),
            isFalse,
            reason: 'Unexpected CJK in Spanish mode: "$t"',
          );
        }

        // Hot-switch to Arabic — zero CJK
        localeStore.selectLocale(StudioUiLocale.ar);
        await tester.pumpAndSettle();
        for (final t in _collectAllVisibleTexts(tester)) {
          expect(
            _cjkRegex.hasMatch(t),
            isFalse,
            reason: 'Unexpected CJK in Arabic mode: "$t"',
          );
        }

        // Bidirectional hot-switch back to Simplified Chinese
        localeStore.selectLocale(StudioUiLocale.zhHans);
        await tester.pumpAndSettle();
        expect(find.text('复位'), findsOneWidget);
        expect(find.text('应用背景色'), findsOneWidget);
        expect(find.text('✕ 取消'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 4 permanent technical LTR guards isolate pure tokens',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_buildTransformDoc());
        session.selectClip('clip-v1');
        final bgDoc = _buildBgDoc();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _buildAll4Bars(
            session: session,
            bgDoc: bgDoc,
            onEmitBgOp: (_) {},
            localeStore: localeStore,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('smart-prerender-status-bar'))),
          ),
          TextDirection.rtl,
        );

        final expectedGuards = <Key, String>{
          const Key('a50_proxy_prerender_technical_ltr'): 'proxy · prerender',
          const Key('a50_preview_transform_technical_ltr'): 'x/y · scale · deg',
          const Key('a50_sequence_bg_rgba_technical_ltr'): 'RGBA #RRGGBBAA',
          const Key('a50_panel_session_technical_ltr'): 'apply / cancel / undo',
        };

        for (final entry in expectedGuards.entries) {
          final finder = find.byKey(entry.key);
          expect(finder, findsOneWidget, reason: 'Missing LTR guard ${entry.key}');
          final dir = tester.widget<Directionality>(finder);
          expect(dir.textDirection, TextDirection.ltr);
          final descendantText = find.descendant(
            of: finder,
            matching: find.byType(Text),
          );
          expect(descendantText, findsOneWidget);
          final textWidget = tester.widget<Text>(descendantText);
          expect(textWidget.data, entry.value);
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_buildTransformDoc());
        session.selectClip('clip-v1');
        final bgDoc = _buildBgDoc();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        for (final skin in [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final vp in const [
            Size(390, 844),
            Size(820, 1180),
            Size(1440, 900),
          ]) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;

            await tester.pumpWidget(
              _buildAll4Bars(
                session: session,
                bgDoc: bgDoc,
                onEmitBgOp: (_) {},
                localeStore: localeStore,
                theme: EditingBayTokens.themeDataFor(skinMode: skin),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(AlertDialog), findsNothing);
            expect(find.byType(Dialog), findsNothing);
            expect(find.byType(SimpleDialog), findsNothing);
          }
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'T5: custom user labels, sequence IDs & unknown notes are preserved verbatim across locale switches',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_buildTransformDoc());
        session.selectClip('clip-v1');
        session.proxyPrerenderNote = 'My Custom Proxy Note #42';
        session.backgroundSchedulerNote = 'My Custom Scheduler Note #7';
        final bgDoc = _buildBgDoc(sequenceId: 'seq-custom-99');
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _buildAll4Bars(
            session: session,
            bgDoc: bgDoc,
            onEmitBgOp: (_) {},
            panelLabel: '我的自定义面板',
            pendingTabLabel: '自定义标签页',
            localeStore: localeStore,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('My Custom Proxy Note #42'), findsOneWidget);
        expect(find.text('My Custom Scheduler Note #7'), findsOneWidget);
        expect(find.textContaining('seq-custom-99'), findsOneWidget);
        expect(find.textContaining('自定义标签页'), findsOneWidget);
      },
    );

    test(
      'T6: static Web-safe, commercial redline, zero runtimeType.toString & zero non-comment CJK in all 4 target bars',
      () {
        const targetFiles = <String>[
          'lib/proxy_prerender_workbench_bar.dart',
          'lib/preview_transform_handle_overlay.dart',
          'lib/sequence_background_rgba_strip.dart',
          'lib/panel_edit_session_bar.dart',
        ];
        const i18nFile = 'lib/preview_workbench_4bars_i18n.dart';

        expect(File(i18nFile).existsSync(), isTrue, reason: 'Missing $i18nFile');

        const bannedTokens = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'showDialog(',
          'AlertDialog(',
          'SimpleDialog(',
          'showModalBottomSheet(',
          'DateTime.now(',
          'Timer.',
          'runtimeType.toString',
          '剪映式',
        ];

        for (final path in [...targetFiles, i18nFile]) {
          final src = File(path).readAsStringSync();
          for (final token in bannedTokens) {
            expect(
              src.contains(token),
              isFalse,
              reason: '$path contains banned token "$token"',
            );
          }
        }

        for (final path in targetFiles) {
          final fullSrc = File(path).readAsStringSync();
          final checkSrc = path == 'lib/panel_edit_session_bar.dart'
              ? fullSrc.split('final class _A50PanelSessionI18n').first
              : fullSrc;
          final lines = checkSrc.split('\n');
          final cjkLines = <int>[];
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trim();
            if (trimmed.startsWith('//') ||
                trimmed.startsWith('/*') ||
                trimmed.startsWith('*')) {
              continue;
            }
            if (_cjkRegex.hasMatch(trimmed)) {
              cjkLines.add(i + 1);
            }
          }
          expect(
            cjkLines,
            isEmpty,
            reason: '$path still has non-comment CJK on lines: $cjkLines',
          );
        }
      },
    );

    testWidgets(
      'T7: R3 prerender skipped reasons & locked-track transform refusal hot-switch bidirectionally with zero CJK in en/es/ar',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(
          _buildTransformDoc(lockVideoTrack: true),
        );
        session.selectClip('clip-v1');
        final bgDoc = _buildBgDoc();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _buildAll4Bars(
            session: session,
            bgDoc: bgDoc,
            onEmitBgOp: (_) {},
            localeStore: localeStore,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Seed demo ranges & trigger default unavailable-executor skip in zh-CN
        session.seedDemoPreRenderSegments();
        await session.runDirtyPreRenders();
        await tester.pumpAndSettle();
        expect(
          find.textContaining('当前平台不可用真实预渲染执行器'),
          findsOneWidget,
        );

        // 2. Tap Rotate 90° on locked video track to trigger FIELD_LOCKED refusal in zh-CN
        await tester.tap(
          find.byKey(PreviewTransformHandleOverlay.rotate90ButtonKey),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(PreviewTransformHandleOverlay.errorKey), findsOneWidget);
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(find.textContaining('目标轨道或字段已锁定'), findsOneWidget);

        // 3. Hot-switch to English WITHOUT re-tapping — both dynamic notices live-translate with zero CJK!
        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('real prerender executor unavailable on current platform'),
          findsOneWidget,
        );
        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(
          find.textContaining('Target track or field is locked'),
          findsOneWidget,
        );
        for (final t in _collectAllVisibleTexts(tester)) {
          expect(
            _cjkRegex.hasMatch(t),
            isFalse,
            reason: 'Unexpected CJK in English mode after skip+locked refusal: "$t"',
          );
        }

        // 4. Hot-switch to Spanish & Arabic — zero CJK & FIELD_LOCKED preserved
        for (final loc in [StudioUiLocale.es, StudioUiLocale.ar]) {
          localeStore.selectLocale(loc);
          await tester.pumpAndSettle();
          expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
          for (final t in _collectAllVisibleTexts(tester)) {
            expect(
              _cjkRegex.hasMatch(t),
              isFalse,
              reason: 'Unexpected CJK in $loc mode after skip+locked refusal: "$t"',
            );
          }
        }

        // 5. Bidirectional switch back to Simplified Chinese restores zh-CN copy
        localeStore.selectLocale(StudioUiLocale.zhHans);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('当前平台不可用真实预渲染执行器'),
          findsOneWidget,
        );
        expect(find.textContaining('目标轨道或字段已锁定'), findsOneWidget);

        // 6. Verify remaining 2 system skip reasons translate while custom reason stays verbatim
        session.proxyPrerenderNote = '智能预渲染未执行：缺少预渲染源片路径（脏区保持 stale）';
        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('missing prerender source media path'),
          findsOneWidget,
        );

        session.proxyPrerenderNote = '智能预渲染未执行：未配置预渲染输出目录（脏区保持 stale）';
        await tester.pumpWidget(
          _buildAll4Bars(
            session: session,
            bgDoc: bgDoc,
            onEmitBgOp: (_) {},
            localeStore: localeStore,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('prerender output directory is not configured'),
          findsOneWidget,
        );

        session.proxyPrerenderNote = '智能预渲染未执行：CustomExecutorNote#9（脏区保持 stale）';
        await tester.pumpWidget(
          _buildAll4Bars(
            session: session,
            bgDoc: bgDoc,
            onEmitBgOp: (_) {},
            localeStore: localeStore,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('CustomExecutorNote#9'), findsOneWidget);
      },
    );
  });
}
