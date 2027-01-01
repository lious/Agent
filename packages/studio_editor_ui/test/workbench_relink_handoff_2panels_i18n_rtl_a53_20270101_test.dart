import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final RegExp _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

const _hashA53 =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

DesktopWorkbenchSession _buildOfflineSession() {
  final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a53');
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'media-offline-a53',
        sourceHash: _hashA53,
        uri: '/offline/raw/Clip_A53_RAW.mov',
        durationUs: 5000000,
        sampleRate: 48000,
        channels: 2,
      ),
      name: 'Clip_A53_RAW.mov',
      type: MediaBinType.video,
      offline: true,
    ),
  );
  return session;
}

Widget _wrapWithHost({
  required Widget child,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
}) {
  final body = Scaffold(body: SingleChildScrollView(child: child));
  Widget wrapped = body;
  if (localeStore != null) {
    wrapped = WorkbenchLocaleHost(
      store: localeStore,
      builder: (_) => body,
    );
  }
  if (themeController != null) {
    wrapped = WorkbenchThemeHost(controller: themeController, child: wrapped);
  }
  return MaterialApp(home: wrapped);
}

List<String> _collectRenderedTexts(WidgetTester tester) {
  final result = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final data = widget.data;
    if (data != null && data.isNotEmpty) {
      result.add(data);
    }
  }
  return result;
}

int _countNonCommentCjkLines(String path) {
  final lines = File(path).readAsLinesSync();
  var count = 0;
  for (final raw in lines) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('//') ||
        trimmed.startsWith('///') ||
        trimmed.startsWith('*') ||
        trimmed.startsWith('/*')) {
      continue;
    }
    if (_cjkRegex.hasMatch(trimmed)) {
      count++;
    }
  }
  return count;
}

String _resolvePackageRoot() {
  if (Directory('packages/studio_editor_ui/lib').existsSync()) {
    return 'packages/studio_editor_ui';
  }
  return '.';
}

void main() {
  group('Slice A53: Offline Relink & Cross-Device Handoff 2 Panels 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final session = _buildOfflineSession();
        addTearDown(session.dispose);

        await tester.pumpWidget(
          _wrapWithHost(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OfflineMediaRelinkPanel(session: session),
                CrossDeviceProjectHandoffPanel(session: session),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(OfflineMediaRelinkPanel.panelKey), findsOneWidget);
        expect(find.byKey(OfflineMediaRelinkPanel.titleKey), findsOneWidget);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.panelKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.readinessBannerKey),
          findsOneWidget,
        );
        expect(CrossDeviceHandoffStep.compute.label, '1. 同会话算力');
        expect(CrossDeviceHandoffStep.relink.label, '2. 路径与重连');
        expect(CrossDeviceHandoffStep.archive.label, '3. 归档与校验');
        expect(
          CrossDeviceProjectHandoffPanel.honestyLocks.first,
          contains('directRtcAvailable == false'),
        );
        for (final lock in CrossDeviceProjectHandoffPanel.honestyLocks) {
          expect(find.text(lock), findsOneWidget);
        }
        expect(find.text('Clip_A53_RAW.mov'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-locale bidirectional hot switch updates both panels with zero CJK in en/es/ar and preserves raw media names',
      (tester) async {
        final session = _buildOfflineSession();
        // Enqueue all 4 A53 background jobs so BackgroundTaskCenterPanel renders them live.
        final now = DateTime.utc(2027, 1, 1);
        for (final kind in A53RelinkHandoffJobKind.values) {
          session.backgroundScheduler.enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'a53-test-${kind.name}',
              priority: MediaJobPriority.playheadDirtyPrerender,
              kind: kind == A53RelinkHandoffJobKind.adoptUnpackedArchive
                  ? BackgroundTaskKind.projectArchive
                  : BackgroundTaskKind.sourceProbe,
              estimatedBytes: 256 * 1024,
              userInitiated: true,
              createdAt: now,
              metadata: {
                'operation': kind.name,
                'titleZh': WorkbenchRelinkHandoffI18n.jobTitle(kind),
              },
            ),
          );
        }
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        final themeController = EditingBayThemeController();
        addTearDown(session.dispose);
        addTearDown(localeStore.dispose);
        addTearDown(themeController.dispose);

        await tester.pumpWidget(
          _wrapWithHost(
            localeStore: localeStore,
            themeController: themeController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OfflineMediaRelinkPanel(session: session),
                CrossDeviceProjectHandoffPanel(session: session),
                SizedBox(
                  height: 480,
                  child: BackgroundTaskCenterPanel(
                    controller: session.professional,
                    onClose: () {},
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final locale in const [
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
          StudioUiLocale.zhHans,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();

          final texts = _collectRenderedTexts(tester);
          expect(texts, contains('Clip_A53_RAW.mov'));
          expect(
            texts.any((t) => t.contains('directRtcAvailable == false')),
            isTrue,
          );
          for (final kind in A53RelinkHandoffJobKind.values) {
            final expectedJobTitle = WorkbenchRelinkHandoffI18n.jobTitle(
              kind,
              locale: locale,
            );
            expect(
              texts.any((t) => t.contains(expectedJobTitle)),
              isTrue,
              reason: 'Missing localized job title "$expectedJobTitle" in $locale',
            );
          }
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final cjkHits = texts.where((t) => _cjkRegex.hasMatch(t)).toList();
            expect(
              cjkHits,
              isEmpty,
              reason: 'Unexpected CJK in $locale: $cjkHits',
            );
          }
        }
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while both permanent pure-technical LTR guards stay LTR',
      (tester) async {
        final session = _buildOfflineSession();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        final themeController = EditingBayThemeController();
        addTearDown(session.dispose);
        addTearDown(localeStore.dispose);
        addTearDown(themeController.dispose);

        await tester.pumpWidget(
          _wrapWithHost(
            localeStore: localeStore,
            themeController: themeController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OfflineMediaRelinkPanel(session: session),
                CrossDeviceProjectHandoffPanel(session: session),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final relinkCtx = tester.element(
          find.byKey(OfflineMediaRelinkPanel.panelKey),
        );
        final handoffCtx = tester.element(
          find.byKey(CrossDeviceProjectHandoffPanel.panelKey),
        );
        expect(Directionality.of(relinkCtx), TextDirection.rtl);
        expect(Directionality.of(handoffCtx), TextDirection.rtl);

        const relinkLtrKey = Key('a53_offline_relink_technical_ltr');
        const handoffLtrKey = Key('a53_handoff_panel_technical_ltr');
        expect(find.byKey(relinkLtrKey), findsOneWidget);
        expect(find.byKey(handoffLtrKey), findsOneWidget);

        final relinkLtr = tester.widget<Directionality>(
          find.byKey(relinkLtrKey),
        );
        final handoffLtr = tester.widget<Directionality>(
          find.byKey(handoffLtrKey),
        );
        expect(relinkLtr.textDirection, TextDirection.ltr);
        expect(handoffLtr.textDirection, TextDirection.ltr);

        final relinkLtrText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(relinkLtrKey),
            matching: find.byType(Text),
          ),
        );
        final handoffLtrText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(handoffLtrKey),
            matching: find.byType(Text),
          ),
        );
        expect(relinkLtrText.data, contains('OFFLINE 1/1'));
        expect(_cjkRegex.hasMatch(relinkLtrText.data ?? ''), isFalse);
        expect(handoffLtrText.data, contains('directRtcAvailable == false'));
        expect(handoffLtrText.data, contains('sixPlatformVerified == false'));
        expect(handoffLtrText.data, contains('previewExportConsistent == false'));
        expect(_cjkRegex.hasMatch(handoffLtrText.data ?? ''), isFalse);
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
      (tester) async {
        final session = _buildOfflineSession();
        addTearDown(session.dispose);

        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const [
            Size(390, 844),
            Size(820, 900),
            Size(1280, 900),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            final themeController = EditingBayThemeController()..setSkinMode(skin);
            addTearDown(localeStore.dispose);
            addTearDown(themeController.dispose);

            await tester.pumpWidget(
              _wrapWithHost(
                localeStore: localeStore,
                themeController: themeController,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OfflineMediaRelinkPanel(session: session),
                    CrossDeviceProjectHandoffPanel(session: session),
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
      'T5: static zero non-comment CJK guard in both A53 target source files',
      () {
        final root = _resolvePackageRoot();
        expect(
          _countNonCommentCjkLines('$root/lib/offline_media_relink_panel.dart'),
          0,
        );
        expect(
          _countNonCommentCjkLines(
            '$root/lib/cross_device_project_handoff_panel.dart',
          ),
          0,
        );
      },
    );

    test(
      'T6: static Web-safe, commercial redline & zero runtimeType.toString guard',
      () {
        final root = _resolvePackageRoot();
        final files = [
          '$root/lib/workbench_relink_handoff_2panels_i18n.dart',
          '$root/lib/offline_media_relink_panel.dart',
          '$root/lib/cross_device_project_handoff_panel.dart',
        ];
        final forbidden = <RegExp>[
          RegExp(r"import\s+'dart:(io|ffi|isolate|html)'"),
          RegExp(r"import\s+'package:flutter/material\.dart'"),
          RegExp(r"import\s+'package:studio_editor_ui/studio_editor_ui\.dart'"),
          RegExp(r"import\s+'package:studio_sdk/studio_sdk\.dart'"),
          RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)'),
          RegExp(r'\b(showDialog|AlertDialog|SimpleDialog|showModalBottomSheet)\b'),
          RegExp(r'\bDateTime\.now\b'),
          RegExp(r'\bTimer\.'),
          RegExp(r'runtimeType\.toString\(\)'),
          RegExp('剪映式'),
        ];
        for (final path in files) {
          expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
          final content = File(path).readAsStringSync();
          for (final pattern in forbidden) {
            expect(
              pattern.hasMatch(content),
              isFalse,
              reason: 'Forbidden pattern $pattern matched in $path',
            );
          }
        }
      },
    );
  });
}
