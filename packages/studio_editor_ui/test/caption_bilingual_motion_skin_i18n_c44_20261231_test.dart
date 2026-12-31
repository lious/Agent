import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_bilingual_export_panel.dart';
import 'package:studio_editor_ui/caption_motion_import_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

File _resolveRepoFile(String relativePath) {
  for (final prefix in const ['', '../../']) {
    final f = File('$prefix$relativePath');
    if (f.existsSync()) return f;
  }
  throw StateError('File not found: $relativePath');
}

doc.ProjectDocument _buildCaptionDocument({bool includeArabicCue = false}) {
  final raw =
      jsonDecode(
            _resolveRepoFile('fixtures/project/local-video.json')
                .readAsStringSync(),
          )
          as Map<String, dynamic>;
  final blobs = raw['blobs'] as List;
  final videoBlobHash = (blobs.first as Map)['hash'] as String;

  (raw['fontRefs'] as List).add({
    'id': 'font-noto',
    'family': 'Noto Sans CJK SC',
    'style': 'Regular',
    'hash': videoBlobHash,
    'licenseRef': null,
    'embedAllowed': true,
    'fallbackFamilies': <String>[],
  });

  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions 1',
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
  (raw['captions'] as List).addAll([
    doc.CaptionCue(
      'cap-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
      '第一条手改字幕',
      manualFields: const {'text'},
    ).toProjectJson('t-cap-1'),
    doc.CaptionCue(
      'cap-2',
      doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
      includeArabicCue ? 'مرحبا بالعالم' : '第二条字幕',
    ).toProjectJson('t-cap-1'),
  ]);
  return doc.ProjectDocument.fromJson(raw);
}

Widget _wrapDualPanels({
  required DesktopWorkbenchSession session,
  WorkbenchLocaleStore? localeStore,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
  EditingBayAccentPreset accentPreset = EditingBayAccentPreset.iceBlue,
}) {
  Widget buildBody() {
    final locale = localeStore?.locale ?? StudioUiLocale.zhHans;
    final dir = locale == StudioUiLocale.ar
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Directionality(
      textDirection: dir,
      child: MaterialApp(
        theme: EditingBayTokens.themeDataFor(
          skinMode: skinMode,
          accentPreset: accentPreset,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CaptionBilingualExportPanel(controller: session.professional),
                const SizedBox(height: 12),
                CaptionMotionImportPanel(controller: session.professional),
              ],
            ),
          ),
        ),
      ),
    );
  }

  if (localeStore == null) return buildBody();
  return WorkbenchLocaleScope(
    store: localeStore,
    child: AnimatedBuilder(
      animation: localeStore,
      builder: (_, _) => buildBody(),
    ),
  );
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  testWidgets(
    'T1: default zh-CN without scope preserves compatibility & sole line-493 copy exception',
    (tester) async {
      final session = DesktopWorkbenchSession()
        ..professional.bindNleDocument(_buildCaptionDocument());
      addTearDown(session.dispose);

      await tester.pumpWidget(_wrapDualPanels(session: session));
      await tester.pumpAndSettle();

      // Sole explicit zh-CN copy exception: line 493 removes "剪映式".
      expect(
        find.text('1. 字幕动效预设（入场 / 出场 / 循环 / 卡拉OK）'),
        findsOneWidget,
      );
      expect(find.textContaining('剪映式'), findsNothing);

      // Existing default zh-CN labels & keys remain intact.
      expect(find.text('双语字幕对照与旁路导出审计（SRT / VTT / ASS）'), findsOneWidget);
      expect(find.text('字幕动效与外挂导入 / ASR 安全合并'), findsOneWidget);
      expect(find.byKey(CaptionBilingualExportPanel.statusBadgeKey), findsOneWidget);
      expect(find.byKey(CaptionMotionImportPanel.statusBadgeKey), findsOneWidget);
      expect(find.text('主上副下'), findsOneWidget);
      expect(find.text('渐显入场'), findsOneWidget);
      expect(find.text('手动导入合并'), findsOneWidget);
      expect(find.text('ASR 安全合并'), findsOneWidget);

      // Zero burn-in & honesty locks remain intact.
      expect(
        CaptionBilingualExportPanel.permanentHonestyLocks,
        contains('sidecarOnlyNoBurnIn=true'),
      );
      expect(
        CaptionMotionImportPanel.permanentHonestyLocks,
        contains('asrNeverOverwritesManualEdits=true'),
      );
    },
  );

  testWidgets(
    'T2: M47 dynamic skin switching (darkPro / lightStudio / highContrastLight + coral accent)',
    (tester) async {
      final session = DesktopWorkbenchSession()
        ..professional.bindNleDocument(_buildCaptionDocument());
      addTearDown(session.dispose);

      for (final cfg in const [
        (
          mode: EditingBaySkinMode.darkPro,
          accent: EditingBayAccentPreset.iceBlue,
          minRatio: 4.5,
        ),
        (
          mode: EditingBaySkinMode.lightStudio,
          accent: EditingBayAccentPreset.coral,
          minRatio: 4.5,
        ),
        (
          mode: EditingBaySkinMode.highContrastLight,
          accent: EditingBayAccentPreset.emerald,
          minRatio: 7.0,
        ),
      ]) {
        final expectedPalette = EditingBayPalette.resolve(
          skinMode: cfg.mode,
          accentPreset: cfg.accent,
        );
        await tester.pumpWidget(
          _wrapDualPanels(
            session: session,
            skinMode: cfg.mode,
            accentPreset: cfg.accent,
          ),
        );
        await tester.pumpAndSettle();

        final motionContainer = tester.widget<Container>(
          find.byKey(const Key('caption-motion-import-panel')),
        );
        final motionDec = motionContainer.decoration! as BoxDecoration;
        expect(motionDec.color, equals(Color(expectedPalette.surface)));

        final bilingualContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(CaptionBilingualExportPanel),
                matching: find.byType(Container),
              )
              .first,
        );
        final bilingualDec = bilingualContainer.decoration! as BoxDecoration;
        expect(bilingualDec.color, equals(Color(expectedPalette.surface)));

        final titleText = tester.widget<Text>(
          find.text('双语字幕对照与旁路导出审计（SRT / VTT / ASS）'),
        );
        expect(titleText.style?.color, equals(Color(expectedPalette.textPrimary)));
        expect(
          _contrastRatio(Color(expectedPalette.textPrimary), Color(expectedPalette.surface)),
          greaterThanOrEqualTo(cfg.minRatio),
        );

        // Selected chip follows accent preset.
        final selectedChip = tester.widget<OutlinedButton>(
          find.byKey(const Key('c7-stack-secondaryBelow')),
        );
        final bg = selectedChip.style?.backgroundColor?.resolve({});
        expect(bg, equals(Color(expectedPalette.accent)));
      }
    },
  );

  testWidgets(
    'T3: 5-locale hot switch re-translates _motionStatus/_importStatus & keeps user caption text intact',
    (tester) async {
      final session = DesktopWorkbenchSession()
        ..professional.bindNleDocument(
          _buildCaptionDocument(includeArabicCue: true),
        );
      addTearDown(session.dispose);
      final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
      addTearDown(store.dispose);

      await tester.pumpWidget(
        _wrapDualPanels(session: session, localeStore: store),
      );
      await tester.pumpAndSettle();

      // Trigger _motionStatus and _importStatus (empty draft error) in zh-CN.
      await tester.ensureVisible(find.byKey(const Key('c3_motion_preset_fade_in')));
      await tester.tap(find.byKey(const Key('c3_motion_preset_fade_in')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('c3-motion-status')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('c3_import_apply_manual')));
      await tester.tap(find.byKey(const Key('c3_import_apply_manual')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('c3-import-status')), findsOneWidget);

      // Put a draft in the import field to ensure locale switch preserves it.
      const draftSrt = '1\n00:00:02,000 --> 00:00:03,000\n用户自填中文字幕\n';
      await tester.enterText(
        find.byKey(const Key('c3_import_text_field')),
        draftSrt,
      );
      await tester.pumpAndSettle();

      // Switch to English and check chrome + status banners have zero Chinese residue,
      // while user caption text ("第一条手改字幕", "用户自填中文字幕", "مرحبا بالعالم") stays intact.
      store.selectLocale(StudioUiLocale.en);
      await tester.pumpAndSettle();

      final cjkRegex = RegExp(r'[\u4e00-\u9fff]');
      final motionStatusText =
          tester.widget<Text>(find.byKey(const Key('c3-motion-status'))).data!;
      final importStatusText =
          tester.widget<Text>(find.byKey(const Key('c3-import-status'))).data!;
      expect(cjkRegex.hasMatch(motionStatusText), isFalse);
      expect(cjkRegex.hasMatch(importStatusText), isFalse);

      // Bilingual & motion chrome widgets (titles, status badges, summary, layout, audit) have zero CJK.
      for (final key in const [
        CaptionBilingualExportPanel.statusBadgeKey,
        CaptionMotionImportPanel.statusBadgeKey,
        Key('c7-summary'),
        Key('c7-layout-summary'),
        Key('c7-audit-srt'),
        Key('c7-audit-vtt'),
        Key('c7-audit-ass'),
        Key('c7-honesty-locks'),
        Key('c3-motion-summary'),
      ]) {
        final texts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byKey(key),
                matching: find.byType(Text),
                matchRoot: true,
              ),
            )
            .map((t) => t.data ?? '')
            .join(' ');
        expect(
          cjkRegex.hasMatch(texts),
          isFalse,
          reason: 'Expected zero CJK in chrome widget $key, got: $texts',
        );
      }

      // User caption text & draft text remain completely untouched!
      expect(find.textContaining('第一条手改字幕'), findsOneWidget);
      expect(find.textContaining('مرحبا بالعالم'), findsOneWidget);
      final draftField = tester.widget<TextField>(
        find.byKey(const Key('c3_import_text_field')),
      );
      expect(draftField.controller?.text, equals(draftSrt));

      // Verify remaining locales (ja, es, ar) hot-switch cleanly without errors.
      for (final locale in const [
        StudioUiLocale.ja,
        StudioUiLocale.es,
        StudioUiLocale.ar,
      ]) {
        store.selectLocale(locale);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio/highContrastLight x 3 viewports zero overflow & technical LTR guards',
    (tester) async {
      final session = DesktopWorkbenchSession()
        ..professional.bindNleDocument(
          _buildCaptionDocument(includeArabicCue: true),
        );
      addTearDown(session.dispose);
      final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      addTearDown(store.dispose);

      const viewports = [
        Size(1440, 900),
        Size(1024, 768),
        Size(390, 844),
      ];
      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          await tester.pumpWidget(
            _wrapDualPanels(
              session: session,
              localeStore: store,
              skinMode: skin,
              accentPreset: EditingBayAccentPreset.amber,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          // Technical LTR guard wrappers must enforce TextDirection.ltr in Arabic RTL.
          final bilingualAuditDir = tester.widget<Directionality>(
            find.byKey(const Key('c44-bilingual-audit-ltr')),
          );
          expect(bilingualAuditDir.textDirection, equals(TextDirection.ltr));

          final motionHonestyDir = tester.widget<Directionality>(
            find.byKey(const Key('c44-motion-honesty-ltr')),
          );
          expect(motionHonestyDir.textDirection, equals(TextDirection.ltr));

          // Touch targets >= 48x48dp.
          final copyBtnSize = tester.getSize(
            find.byKey(CaptionBilingualExportPanel.copySummaryButtonKey),
          );
          expect(copyBtnSize.height, greaterThanOrEqualTo(48.0));
          expect(copyBtnSize.width, greaterThanOrEqualTo(48.0));
        }
      }
    },
  );

  test('T5: static redlines & 5-locale completeness guard', () {
    final bilingualSrc = _resolveRepoFile(
      'packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart',
    ).readAsStringSync();
    final motionSrc = _resolveRepoFile(
      'packages/studio_editor_ui/lib/caption_motion_import_panel.dart',
    ).readAsStringSync();
    final i18nFile = _resolveRepoFile(
      'packages/studio_editor_ui/lib/caption_bilingual_motion_i18n.dart',
    );
    expect(i18nFile.existsSync(), isTrue);
    final i18nSrc = i18nFile.readAsStringSync();

    final staticColorRegex = RegExp(
      r'EditingBayTokens\.(surface|surfaceRaised|hairline|textPrimary|textSecondary|accent|onAccent|statusOk|statusWarn|statusError|statusInfo)\b',
    );
    for (final entry in {
      'caption_bilingual_export_panel.dart': bilingualSrc,
      'caption_motion_import_panel.dart': motionSrc,
      'caption_bilingual_motion_i18n.dart': i18nSrc,
    }.entries) {
      expect(
        staticColorRegex.hasMatch(entry.value),
        isFalse,
        reason: 'Found static EditingBayTokens color in ${entry.key}',
      );
      expect(entry.value.contains('Color(0x'), isFalse);
      expect(entry.value.contains("import 'dart:io'"), isFalse);
      expect(entry.value.contains('showDialog('), isFalse);
      expect(entry.value.contains('DateTime.now'), isFalse);
      expect(entry.value.contains('剪映式'), isFalse);
    }

    for (final locale in const [
      'StudioUiLocale.zhHans',
      'StudioUiLocale.en',
      'StudioUiLocale.ja',
      'StudioUiLocale.es',
      'StudioUiLocale.ar',
    ]) {
      expect(i18nSrc.contains(locale), isTrue, reason: 'Missing $locale');
    }
  });
}
