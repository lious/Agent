import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/caption_inspector_delivery_i18n.dart';
import 'package:studio_editor_ui/inspector_caption_style_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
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

doc.ProjectDocument _buildDocument() {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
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
    ).toProjectJson('t-cap-1'),
    doc.CaptionCue(
      'cap-2',
      doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
      '第二条字幕',
    ).toProjectJson('t-cap-1'),
  ]);
  return doc.ProjectDocument.fromJson(raw);
}

Widget _wrapDualPanels({
  required DesktopWorkbenchSession session,
  WorkbenchLocaleStore? localeStore,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
  EditingBayAccentPreset accentPreset = EditingBayAccentPreset.iceBlue,
  bool dockInitiallyExpanded = true,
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
                InspectorCaptionStyleControls(
                  controller: session.professional,
                ),
                CaptionDeliveryDiagnosticsDock(
                  data: null,
                  initiallyExpanded: dockInitiallyExpanded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  if (localeStore == null) {
    return buildBody();
  }
  return WorkbenchLocaleScope(
    store: localeStore,
    child: AnimatedBuilder(
      animation: localeStore,
      builder: (_, _) => buildBody(),
    ),
  );
}

void main() {
  group(
    'Slice C43: Caption Inspector & Delivery Dock M47 Skin + 5-Locale RTL',
    () {
      testWidgets(
        'T1: default zh-CN without WorkbenchLocaleScope preserves legacy copy, Keys, and zero burn-in',
        (tester) async {
          final session = DesktopWorkbenchSession()
            ..professional.bindNleDocument(_buildDocument());
          addTearDown(session.dispose);

          await tester.pumpWidget(_wrapDualPanels(session: session));
          await tester.pumpAndSettle();

          expect(find.text('文档字幕样式（文本 → 样式）'), findsOneWidget);
          expect(find.text('复制样式摘要'), findsOneWidget);
          expect(find.text('外挂字幕交付与审计（9 项）'), findsOneWidget);
          expect(find.text('状态：暂无证据'), findsOneWidget);
          expect(
            find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.dockKey),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(const Key('inspector-caption-style-preset-clean_white')),
          );
          await tester.pumpAndSettle();
          final project = session.professional.nleDocument.toJson();
          final style = doc.readProjectCaptionStyle(project, 'cap-1');
          expect(style, isNotNull);
          expect(style!['enabled'], isTrue);
          final evidenceJson =
              CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceJson(
                null,
              );
          expect(evidenceJson, contains('"burnInToMp4OrPreview": false'));
        },
      );

      testWidgets(
        'T2: M47 dynamic skin switches both panels live across darkPro / lightStudio / highContrastLight + accent',
        (tester) async {
          final session = DesktopWorkbenchSession()
            ..professional.bindNleDocument(_buildDocument());
          addTearDown(session.dispose);

          Color sectionBg() {
            final c = tester.widget<Container>(
              find.byKey(const Key('inspector-caption-style-section')),
            );
            return (c.decoration! as BoxDecoration).color!;
          }

          Color dockBg() {
            final c = tester.widget<Container>(
              find.byKey(CaptionDeliveryDiagnosticsDock.dockKey),
            );
            return (c.decoration! as BoxDecoration).color!;
          }

          await tester.pumpWidget(
            _wrapDualPanels(
              session: session,
              skinMode: EditingBaySkinMode.darkPro,
            ),
          );
          await tester.pumpAndSettle();
          final darkPal = EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.darkPro,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          expect(sectionBg(), equals(Color(darkPal.surface)));
          expect(dockBg(), equals(Color(darkPal.canvas)));

          await tester.pumpWidget(
            _wrapDualPanels(
              session: session,
              skinMode: EditingBaySkinMode.lightStudio,
            ),
          );
          await tester.pumpAndSettle();
          final lightPal = EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.lightStudio,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          expect(sectionBg(), equals(Color(lightPal.surface)));
          expect(dockBg(), equals(Color(lightPal.canvas)));
          expect(
            WorkbenchVisualAuditor.contrastRatio(
              lightPal.textPrimary,
              lightPal.surface,
            ),
            greaterThanOrEqualTo(4.5),
          );

          await tester.pumpWidget(
            _wrapDualPanels(
              session: session,
              skinMode: EditingBaySkinMode.highContrastLight,
              accentPreset: EditingBayAccentPreset.emerald,
            ),
          );
          await tester.pumpAndSettle();
          final hcPal = EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.highContrastLight,
            accentPreset: EditingBayAccentPreset.emerald,
          );
          expect(sectionBg(), equals(Color(hcPal.surface)));
          expect(dockBg(), equals(Color(hcPal.canvas)));
          expect(
            WorkbenchVisualAuditor.contrastRatio(
              hcPal.textPrimary,
              hcPal.surface,
            ),
            greaterThanOrEqualTo(7.0),
          );
        },
      );

      testWidgets(
        'T3: 5-locale hot switch updates both panels without losing selection or Undo/Redo stack',
        (tester) async {
          final session = DesktopWorkbenchSession()
            ..professional.bindNleDocument(_buildDocument());
          final localeStore = WorkbenchLocaleStore(
            initial: StudioUiLocale.zhHans,
          );
          addTearDown(() {
            session.dispose();
            localeStore.dispose();
          });

          await tester.pumpWidget(
            _wrapDualPanels(session: session, localeStore: localeStore),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const Key('inspector-caption-style-select-cap-2')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('inspector-caption-style-preset-bold_emphasis')),
          );
          await tester.pumpAndSettle();
          expect(session.canUndo, isTrue);

          for (final locale in StudioUiLocale.values) {
            localeStore.selectLocale(locale);
            await tester.pumpAndSettle();
            final s = CaptionInspectorDeliveryStrings.forLocale(locale);
            expect(find.text(s.inspectorTitle), findsOneWidget);
            expect(find.text(s.dockTitle), findsOneWidget);
            expect(session.canUndo, isTrue);
          }
        },
      );

      testWidgets(
        'T4: Arabic RTL x lightStudio/highContrastLight x 3 viewports zero overflow & technical LTR guards',
        (tester) async {
          final session = DesktopWorkbenchSession()
            ..professional.bindNleDocument(_buildDocument());
          final localeStore = WorkbenchLocaleStore(
            initial: StudioUiLocale.ar,
          );
          addTearDown(() {
            session.dispose();
            localeStore.dispose();
          });

          for (final (size, skin) in const [
            (Size(1440, 900), EditingBaySkinMode.lightStudio),
            (Size(1024, 768), EditingBaySkinMode.highContrastLight),
            (Size(390, 844), EditingBaySkinMode.lightStudio),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);

            await tester.pumpWidget(
              _wrapDualPanels(
                session: session,
                localeStore: localeStore,
                skinMode: skin,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            await tester.ensureVisible(
              find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
            );
            await tester.tap(
              find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final fontSizeDir = tester.widget<Directionality>(
              find.byKey(InspectorCaptionStyleControls.fontSizeLtrKey),
            );
            expect(fontSizeDir.textDirection, TextDirection.ltr);

            final jsonDir = tester.widget<Directionality>(
              find.byKey(CaptionDeliveryDiagnosticsDock.evidenceJsonLtrKey),
            );
            expect(jsonDir.textDirection, TextDirection.ltr);

            await tester.tap(
              find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
            );
            await tester.pumpAndSettle();
          }
        },
      );

      test(
        'T5: 5-locale catalog completeness & static redline / zero-residual static EditingBayTokens color guard',
        () {
          for (final locale in StudioUiLocale.values) {
            final s = CaptionInspectorDeliveryStrings.forLocale(locale);
            expect(s.inspectorTitle.trim(), isNotEmpty);
            expect(s.dockTitle.trim(), isNotEmpty);
            expect(s.dockZeroBurnInSubtitle.trim(), isNotEmpty);
            expect(s.copySummaryButton.trim(), isNotEmpty);
            expect(s.copyJsonButton.trim(), isNotEmpty);
          }

          final files = [
            'lib/caption_inspector_delivery_i18n.dart',
            'lib/inspector_caption_style_controls.dart',
            'lib/caption_delivery_diagnostics_dock.dart',
          ];
          final staticColorRe = RegExp(
            r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|textPrimary|textSecondary|accent|onAccent|statusOk|statusWarn|statusError|statusInfo)\b',
          );
          final forbiddenRe = RegExp(
            r"dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/material\.dart|showDialog|showModalBottomSheet|AlertDialog|DateTime\.now|Timer\.|剪映式",
          );

          for (final path in files) {
            final content = File(path).readAsStringSync();
            expect(
              staticColorRe.hasMatch(content),
              isFalse,
              reason: 'Residual static EditingBayTokens color in $path',
            );
            final codeOnly = content.replaceAll(RegExp(r'///.*'), '');
            expect(
              forbiddenRe.hasMatch(codeOnly),
              isFalse,
              reason: 'Forbidden redline token in $path',
            );
            expect(
              codeOnly.contains('Color(0x'),
              isFalse,
              reason: 'Hardcoded Color(0x...) in $path',
            );
          }
        },
      );
    },
  );
}
