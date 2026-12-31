import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_qa_autofix_panel.dart';
import 'package:studio_editor_ui/caption_timeline_delivery_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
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
                CaptionQaAutoFixPanel(controller: session.professional),
                const SizedBox(height: 12),
                CaptionTimelineDeliveryPanel(controller: session.professional),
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
    'T1: default zh-CN without scope preserves 100% legacy Chinese copy, keys & zero burn-in',
    (tester) async {
      final session = DesktopWorkbenchSession()
        ..professional.bindNleDocument(_buildCaptionDocument());
      addTearDown(session.dispose);

      await tester.pumpWidget(_wrapDualPanels(session: session));
      await tester.pumpAndSettle();

      expect(find.text('字幕规范体检与安全自动修复'), findsOneWidget);
      expect(find.text('字幕时间轴编辑与多格式交付门禁（C4）'), findsOneWidget);
      expect(find.byKey(CaptionQaAutoFixPanel.statusBadgeKey), findsOneWidget);
      expect(
        find.byKey(CaptionTimelineDeliveryPanel.statusBadgeKey),
        findsOneWidget,
      );
      expect(find.text('运行字幕体检'), findsOneWidget);
      expect(find.text('一键安全修复'), findsOneWidget);
      expect(find.text('新建字幕'), findsOneWidget);
      expect(find.text('分割字幕'), findsOneWidget);
      expect(
        CaptionQaAutoFixPanel.permanentHonestyLocks,
        contains('sidecarOnlyNoBurnIn=true'),
      );
      expect(
        CaptionTimelineDeliveryPanel.permanentHonestyLocks,
        contains('sidecarOnlyNoBurnIn=true'),
      );
    },
  );

  testWidgets(
    'T2: M47 4 skins x 4 accents update rendered colors & satisfy AA/AAA contrast',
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
          mode: EditingBaySkinMode.highContrastDark,
          accent: EditingBayAccentPreset.amber,
          minRatio: 7.0,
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

        final qaContainer = tester.widget<Container>(
          find.byKey(const Key('c6-qa-panel')),
        );
        final qaDec = qaContainer.decoration! as BoxDecoration;
        expect(qaDec.color, equals(Color(expectedPalette.surface)));

        final timelineContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(CaptionTimelineDeliveryPanel),
                matching: find.byType(Container),
              )
              .first,
        );
        final timelineDec = timelineContainer.decoration! as BoxDecoration;
        expect(timelineDec.color, equals(Color(expectedPalette.surfaceRaised)));

        final selectedCueBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('c4-cue-cap-1')),
        );
        final selectedBg = selectedCueBtn.style?.backgroundColor?.resolve({});
        expect(selectedBg, equals(Color(expectedPalette.accent)));

        expect(
          _contrastRatio(
            Color(expectedPalette.textPrimary),
            Color(expectedPalette.surface),
          ),
          greaterThanOrEqualTo(cfg.minRatio),
        );
      }
    },
  );

  testWidgets(
    'T3: 5-locale hot switch re-translates both _statusMessage banners with zero CJK in en chrome',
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

      // Trigger _statusMessage in both panels while in zh-CN.
      await tester.ensureVisible(find.byKey(const Key('c6-qa-inspect-btn')));
      await tester.tap(find.byKey(const Key('c6-qa-inspect-btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('c6-qa-status')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('c4-split-cue')));
      await tester.tap(find.byKey(const Key('c4-split-cue')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('c4-status')), findsOneWidget);

      // Hot-switch to English: both status banners & all chrome must have zero CJK.
      store.selectLocale(StudioUiLocale.en);
      await tester.pumpAndSettle();

      final cjkRegex = RegExp(r'[\u4e00-\u9fff]');
      for (final key in const [
        Key('c6-qa-status'),
        Key('c4-status'),
        CaptionQaAutoFixPanel.statusBadgeKey,
        CaptionTimelineDeliveryPanel.statusBadgeKey,
        Key('c6-qa-summary'),
        Key('c6-qa-honesty-locks'),
        Key('c4-font-summary'),
        Key('c4-delivery-summary'),
        Key('c4-gate-summary'),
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

      // Undo stack stays alive after locale switch.
      expect(session.canUndo, isTrue);

      // Remaining locales hot-switch cleanly.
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

      for (final size in const [
        Size(1440, 900),
        Size(1024, 768),
        Size(390, 844),
      ]) {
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
              accentPreset: EditingBayAccentPreset.coral,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final qaLtr = tester.widget<Directionality>(
            find.byKey(const Key('c45-qa-technical-ltr')),
          );
          expect(qaLtr.textDirection, equals(TextDirection.ltr));

          final deliveryLtr = tester.widget<Directionality>(
            find.byKey(const Key('c45-delivery-technical-ltr')),
          );
          expect(deliveryLtr.textDirection, equals(TextDirection.ltr));

          final addBtnSize = tester.getSize(
            find.byKey(const Key('c4-add-cue')),
          );
          expect(addBtnSize.height, greaterThanOrEqualTo(48.0));
          expect(addBtnSize.width, greaterThanOrEqualTo(48.0));
        }
      }
    },
  );

  test('T5: static redlines & 5-locale completeness guard', () {
    final qaSrc = _resolveRepoFile(
      'packages/studio_editor_ui/lib/caption_qa_autofix_panel.dart',
    ).readAsStringSync();
    final deliverySrc = _resolveRepoFile(
      'packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart',
    ).readAsStringSync();
    final i18nFile = _resolveRepoFile(
      'packages/studio_editor_ui/lib/caption_qa_timeline_i18n.dart',
    );
    expect(i18nFile.existsSync(), isTrue);
    final i18nSrc = i18nFile.readAsStringSync();

    final staticColorRegex = RegExp(
      r'EditingBayTokens\.(surface|surfaceRaised|hairline|textPrimary|textSecondary|accent|onAccent|statusOk|statusWarn|statusError|statusInfo)\b',
    );
    for (final entry in {
      'caption_qa_autofix_panel.dart': qaSrc,
      'caption_timeline_delivery_panel.dart': deliverySrc,
      'caption_qa_timeline_i18n.dart': i18nSrc,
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
