import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

DesktopWorkbenchSession _buildSessionWithOfflineMedia() {
  final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-c48');
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'asset-a',
        sourceHash: _hashA,
        uri: '/sandbox/old/originals/clip_a.mp4',
        durationUs: 2000000,
        sampleRate: 48000,
        channels: 2,
      ),
      name: 'clip_a.mp4',
      type: MediaBinType.video,
      offline: true,
    ),
  );
  return session;
}

Widget _buildAllC48Panels({
  required DesktopWorkbenchSession session,
  required ProfessionalWorkbenchController controller,
}) {
  return SingleChildScrollView(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OfflineMediaRelinkPanel(session: session),
        const SizedBox(height: 12),
        StreamingArchivePanel(session: session),
        const SizedBox(height: 12),
        InspectorFileLutControls(controller: controller),
        const SizedBox(height: 12),
        InspectorPushTransitionControls(controller: controller),
        const SizedBox(height: 12),
        InspectorSlideTransitionControls(controller: controller),
        const SizedBox(height: 12),
        InspectorWipeTransitionControls(controller: controller),
      ],
    ),
  );
}

Widget _wrapWithScopes({
  required Widget child,
  required WorkbenchLocaleStore localeStore,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
  Size viewport = const Size(1280, 800),
}) {
  final palette = EditingBayPalette.resolve(skinMode: skinMode, accentPreset: EditingBayAccentPreset.iceBlue);
  return WorkbenchLocaleScope(
    store: localeStore,
    child: Builder(
      builder: (context) {
        final dir =
            WorkbenchLocaleScope.maybeOf(context)?.chromeDirection ??
            TextDirection.ltr;
        return MaterialApp(
          theme: EditingBayTokens.themeDataFor(skinMode: skinMode),
          home: Directionality(
            textDirection: dir,
            child: MediaQuery(
              data: MediaQueryData(size: viewport),
              child: Scaffold(
                backgroundColor: Color(palette.canvas),
                body: child,
              ),
            ),
          ),
        );
      },
    ),
  );
}

String _collectTextUnder(WidgetTester tester, Finder root) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(of: root, matching: find.byType(Text)),
      )
      .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
      .where((s) => s.isNotEmpty)
      .toList();
  return texts.join(' ');
}

final _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

void main() {
  testWidgets(
    'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & keys',
    (tester) async {
      final session = _buildSessionWithOfflineMedia();
      addTearDown(session.dispose);
      final controller = ProfessionalWorkbenchController(session);
      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: _buildAllC48Panels(session: session, controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();

      expect(find.byKey(OfflineMediaRelinkPanel.panelKey), findsOneWidget);
      expect(find.textContaining('离线素材'), findsWidgets);
      expect(find.byKey(StreamingArchivePanel.panelKey), findsOneWidget);
      expect(find.text('工程归档 / 解包'), findsOneWidget);
      expect(find.text('序列文件 LUT（.cube）'), findsOneWidget);
      expect(find.textContaining('推镜转场'), findsWidgets);
      expect(find.textContaining('滑入覆盖转场'), findsWidgets);
      expect(find.textContaining('硬边擦除转场'), findsWidgets);
    },
  );

  testWidgets(
    'T2: 5-locale hot switch updates all 3 panels with zero CJK in English display layer',
    (tester) async {
      final session = _buildSessionWithOfflineMedia();
      addTearDown(session.dispose);
      final controller = ProfessionalWorkbenchController(session);
      final localeStore = WorkbenchLocaleStore();

      await tester.pumpWidget(
        _wrapWithScopes(
          localeStore: localeStore,
          child: _buildAllC48Panels(session: session, controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();

      for (final locale in StudioUiLocale.values) {
        localeStore.selectLocale(locale);
        await tester.pumpAndSettle();

        if (locale == StudioUiLocale.en) {
          for (final entry in <MapEntry<String, Finder>>[
            MapEntry(
              'OfflineMediaRelinkPanel',
              find.byType(OfflineMediaRelinkPanel),
            ),
            MapEntry(
              'StreamingArchivePanel',
              find.byType(StreamingArchivePanel),
            ),
            MapEntry(
              'InspectorFileLutControls',
              find.byType(InspectorFileLutControls),
            ),
            MapEntry(
              'InspectorPushTransitionControls',
              find.byType(InspectorPushTransitionControls),
            ),
            MapEntry(
              'InspectorSlideTransitionControls',
              find.byType(InspectorSlideTransitionControls),
            ),
            MapEntry(
              'InspectorWipeTransitionControls',
              find.byType(InspectorWipeTransitionControls),
            ),
          ]) {
            final text = _collectTextUnder(tester, entry.value);
            expect(
              _cjkRegex.hasMatch(text),
              isFalse,
              reason: 'Expected zero CJK in ${entry.key} under en, got: $text',
            );
          }
        }
      }
    },
  );

  testWidgets(
    'T3: Arabic RTL flips outer directionality while forcing 3 technical LTR guards',
    (tester) async {
      final session = _buildSessionWithOfflineMedia();
      addTearDown(session.dispose);
      final controller = ProfessionalWorkbenchController(session);
      final localeStore = WorkbenchLocaleStore()
        ..selectLocale(StudioUiLocale.ar);

      await tester.pumpWidget(
        _wrapWithScopes(
          localeStore: localeStore,
          child: _buildAllC48Panels(session: session, controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();

      expect(
        Directionality.of(
          tester.element(find.byType(OfflineMediaRelinkPanel)),
        ),
        equals(TextDirection.rtl),
      );

      for (final guardKey in const <Key>[
        Key('c48-relink-technical-ltr'),
        Key('c48-archive-technical-ltr'),
        Key('c48-lut-push-technical-ltr'),
      ]) {
        final finder = find.byKey(guardKey);
        expect(finder, findsWidgets, reason: 'Missing LTR guard $guardKey');
        final dirWidget = tester.widget<Directionality>(finder.first);
        expect(dirWidget.textDirection, equals(TextDirection.ltr));
      }
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio/highContrastLight across 3 viewports zero overflow & zero dialogs',
    (tester) async {
      final session = _buildSessionWithOfflineMedia();
      addTearDown(session.dispose);
      final controller = ProfessionalWorkbenchController(session);
      final localeStore = WorkbenchLocaleStore()
        ..selectLocale(StudioUiLocale.ar);

      for (final _ in const <EditingBaySkinMode>[
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastLight,
      ]) {
        for (final viewport in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(viewport);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapWithScopes(
                  localeStore: localeStore,
              viewport: viewport,
              child: _buildAllC48Panels(
                session: session,
                controller: controller,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);
        }
      }
    },
  );

  test('T5: static Web-safe, redline & zero static EditingBayTokens color guard', () {
    final staticColorRegex = RegExp(
      r'EditingBayTokens\.(canvas|surface|surfaceRaised|surfaceAlt|hairline|borderStrong|textPrimary|textSecondary|textTertiary|accent|onAccent|accentHover|accentMuted|focusRing|statusOk|statusWarn|statusError|statusInfo|trackCaption|trackVideo|trackAudio|playhead)\b',
    );
    const files = <String>[
      'lib/offline_media_relink_panel.dart',
      'lib/streaming_archive_panel.dart',
      'lib/inspector_file_lut_push_controls.dart',
    ];
    for (final path in files) {
      final src = File(path).readAsStringSync();
      expect(
        staticColorRegex.hasMatch(src),
        isFalse,
        reason: 'Found static EditingBayTokens color in $path',
      );
      expect(src.contains('Color(0x'), isFalse);
      expect(src.contains('剪映式'), isFalse);
      expect(src.contains("import 'dart:io'"), isFalse);
      expect(src.contains("import 'dart:ffi'"), isFalse);
      expect(src.contains('showDialog'), isFalse);
      expect(src.contains('DateTime.now'), isFalse);
    }
  });
}
