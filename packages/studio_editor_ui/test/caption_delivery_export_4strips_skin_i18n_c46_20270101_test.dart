import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_export_readiness_gate_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_bundle_export_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_manifest_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_package_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

File _resolveRepoFile(String relativePath) {
  for (final prefix in const ['', '../../']) {
    final f = File('$prefix$relativePath');
    if (f.existsSync()) return f;
  }
  throw StateError('File not found: $relativePath');
}

doc.ProjectDocument _buildSampleDocument() {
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
      'Hello Studio',
      manualFields: const {'text'},
    ).toProjectJson('t-cap-1'),
    doc.CaptionCue(
      'cap-2',
      doc.TimeRange(doc.Q.of(1), doc.Q.of(1)),
      'مرحبا بالعالم',
    ).toProjectJson('t-cap-1'),
  ]);
  return doc.ProjectDocument.fromJson(raw);
}

({
  doc.ProjectDocument document,
  doc.AssFontLayoutPolicy fontPolicy,
  doc.CaptionStyleSubsetAuditReport styleAudit,
  doc.CaptionFpsQuantizationAuditReport fpsAudit,
  doc.CaptionExportReadinessGateReport readinessGate,
  doc.CaptionSidecarBundleResult bundle,
  doc.CaptionSidecarDeliveryManifest manifest,
})
_buildFixtures() {
  final document = _buildSampleDocument();
  final fontPolicy = doc.AssFontLayoutPolicy(
    requestedFontFamily: 'Noto Sans',
    availableFontFamilies: const <String>{
      'Noto Sans',
      'Noto Sans CJK SC',
      'Noto Sans Arabic',
    },
    fallbackFontFamilies: const <String>[
      'Noto Sans',
      'Noto Sans CJK SC',
      'Noto Sans Arabic',
    ],
    scriptCoverage: const <String, Set<String>>{
      'Noto Sans': <String>{'Latn', 'Han', 'Arab'},
      'Noto Sans CJK SC': <String>{'Han'},
      'Noto Sans Arabic': <String>{'Arab'},
    },
  );
  final styleAudit = doc.auditCaptionStyleSubsetCompatibility(
    profile: const doc.CaptionStyleProfileInput(
      fontFamily: 'Noto Sans',
      fontSize: 42,
      hasOutlineOrShadow: true,
      sampleText: 'Hello Studio مرحبا',
    ),
    formats: const <doc.CaptionFormat>[
      doc.CaptionFormat.srt,
      doc.CaptionFormat.vtt,
      doc.CaptionFormat.ass,
    ],
    assFontPolicy: fontPolicy,
  );
  final fpsAudit = doc.auditCaptionFpsQuantization(
    frameRate: doc.CaptionRationalFrameRate.fps2997,
    cues: const <doc.CaptionTimingCueInput>[
      doc.CaptionTimingCueInput(
        cueId: 'cap-1',
        startUs: 0,
        endUs: 1000000,
      ),
    ],
    formats: const <doc.CaptionFormat>[
      doc.CaptionFormat.srt,
      doc.CaptionFormat.vtt,
      doc.CaptionFormat.ass,
    ],
    maxAllowedDriftUs: 5000,
  );
  final readinessGate = doc.evaluateCaptionExportReadinessGate(
    label: 'episode_01',
    styleAudit: styleAudit,
    fpsAudit: fpsAudit,
  );
  final bundle = doc.exportCaptionSidecarBundle(
    document,
    const <doc.CaptionFormat>{
      doc.CaptionFormat.srt,
      doc.CaptionFormat.vtt,
      doc.CaptionFormat.ass,
    },
    fontPolicy: fontPolicy,
  );
  final manifest = doc.buildCaptionSidecarDeliveryManifest(
    deliveryLabel: 'episode_01',
    readinessGate: readinessGate,
  );
  return (
    document: document,
    fontPolicy: fontPolicy,
    styleAudit: styleAudit,
    fpsAudit: fpsAudit,
    readinessGate: readinessGate,
    bundle: bundle,
    manifest: manifest,
  );
}

Widget _wrapFourStrips({
  required ({
    doc.ProjectDocument document,
    doc.AssFontLayoutPolicy fontPolicy,
    doc.CaptionStyleSubsetAuditReport styleAudit,
    doc.CaptionFpsQuantizationAuditReport fpsAudit,
    doc.CaptionExportReadinessGateReport readinessGate,
    doc.CaptionSidecarBundleResult bundle,
    doc.CaptionSidecarDeliveryManifest manifest,
  })
  fx,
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
                CaptionSidecarDeliveryPackageStrip(
                  baseFileName: 'episode_01',
                  manifest: fx.manifest,
                  bundle: fx.bundle,
                ),
                const SizedBox(height: 12),
                CaptionSidecarDeliveryManifestStrip(
                  deliveryLabel: 'episode_01',
                  readinessGate: fx.readinessGate,
                ),
                const SizedBox(height: 12),
                CaptionSidecarBundleExportStrip(
                  document: fx.document,
                  fontPolicy: fx.fontPolicy,
                ),
                const SizedBox(height: 12),
                CaptionExportReadinessGateStrip(
                  label: 'episode_01',
                  styleAudit: fx.styleAudit,
                  fpsAudit: fx.fpsAudit,
                ),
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
  final fx = _buildFixtures();

  testWidgets(
    'T1: default zh-CN without scope preserves 100% legacy Chinese copy, keys & honesty locks',
    (tester) async {
      await tester.pumpWidget(_wrapFourStrips(fx: fx));
      await tester.pumpAndSettle();

      expect(find.text('字幕外挂交付包与完整性校验'), findsOneWidget);
      expect(find.text('多格式字幕边车打包导出与字体审计'), findsOneWidget);
      expect(
        find.byKey(CaptionSidecarDeliveryPackageStrip.stripKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionSidecarDeliveryManifestStrip.statusBadgeKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionSidecarBundleExportStrip.statusBadgeKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionExportReadinessGateStrip.statusBadgeKey),
        findsOneWidget,
      );
      expect(
        CaptionSidecarDeliveryPackageStrip.permanentHonestyLocks,
        contains('burnedIntoMp4OrPreview=false'),
      );
    },
  );

  testWidgets(
    'T2: M47 4 skins x 4 accents dynamically update rendered colors & AA/AAA contrast',
    (tester) async {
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
        final expected = EditingBayPalette.resolve(
          skinMode: cfg.mode,
          accentPreset: cfg.accent,
        );
        await tester.pumpWidget(
          _wrapFourStrips(
            fx: fx,
            skinMode: cfg.mode,
            accentPreset: cfg.accent,
          ),
        );
        await tester.pumpAndSettle();

        final pkgContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byKey(CaptionSidecarDeliveryPackageStrip.stripKey),
                matching: find.byType(Container),
              )
              .first,
        );
        final pkgDec = pkgContainer.decoration! as BoxDecoration;
        expect(pkgDec.color, equals(Color(expected.canvas)));

        final bundleMat = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(CaptionSidecarBundleExportStrip),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(bundleMat.color, equals(Color(expected.canvas)));

        final selectedFilterContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byKey(CaptionSidecarDeliveryPackageStrip.filterAllKey),
                matching: find.byType(Container),
              )
              .first,
        );
        final filterDec = selectedFilterContainer.decoration! as BoxDecoration;
        expect(filterDec.color, equals(Color(expected.accent)));

        expect(
          _contrastRatio(Color(expected.textPrimary), Color(expected.canvas)),
          greaterThanOrEqualTo(cfg.minRatio),
        );
      }
    },
  );

  testWidgets(
    'T3: 5-locale hot switch updates all 4 strips with zero CJK in English display layer',
    (tester) async {
      final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
      addTearDown(store.dispose);

      await tester.pumpWidget(_wrapFourStrips(fx: fx, localeStore: store));
      await tester.pumpAndSettle();

      store.selectLocale(StudioUiLocale.en);
      await tester.pumpAndSettle();

      final cjkRegex = RegExp(r'[\u4e00-\u9fff]');
      for (final stripType in const [
        CaptionSidecarDeliveryPackageStrip,
        CaptionSidecarDeliveryManifestStrip,
        CaptionSidecarBundleExportStrip,
        CaptionExportReadinessGateStrip,
      ]) {
        final texts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(stripType),
                matching: find.byType(Text),
              ),
            )
            .map((t) => t.data ?? '')
            .join(' ');
        expect(
          cjkRegex.hasMatch(texts),
          isFalse,
          reason: 'Expected zero CJK in $stripType under en, got: $texts',
        );
      }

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
    'T4: Arabic RTL x lightStudio/highContrastLight x 3 viewports zero overflow & 4 LTR guards',
    (tester) async {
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
            _wrapFourStrips(
              fx: fx,
              localeStore: store,
              skinMode: skin,
              accentPreset: EditingBayAccentPreset.coral,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final ltrKey in const [
            Key('c46-package-technical-ltr'),
            Key('c46-manifest-technical-ltr'),
            Key('c46-bundle-technical-ltr'),
            Key('c46-gate-technical-ltr'),
          ]) {
            final dir = tester.widget<Directionality>(find.byKey(ltrKey));
            expect(dir.textDirection, equals(TextDirection.ltr));
          }

          final copyBtnSize = tester.getSize(
            find.byKey(CaptionSidecarDeliveryPackageStrip.copySummaryButtonKey),
          );
          expect(copyBtnSize.height, greaterThanOrEqualTo(48.0));
          expect(copyBtnSize.width, greaterThanOrEqualTo(48.0));
        }
      }
    },
  );

  test('T5: static redlines & 5-locale completeness guard', () {
    final files = {
      'caption_sidecar_delivery_package_strip.dart': _resolveRepoFile(
        'packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart',
      ).readAsStringSync(),
      'caption_sidecar_delivery_manifest_strip.dart': _resolveRepoFile(
        'packages/studio_editor_ui/lib/caption_sidecar_delivery_manifest_strip.dart',
      ).readAsStringSync(),
      'caption_sidecar_bundle_export_strip.dart': _resolveRepoFile(
        'packages/studio_editor_ui/lib/caption_sidecar_bundle_export_strip.dart',
      ).readAsStringSync(),
      'caption_export_readiness_gate_strip.dart': _resolveRepoFile(
        'packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart',
      ).readAsStringSync(),
    };
    final i18nFile = _resolveRepoFile(
      'packages/studio_editor_ui/lib/caption_delivery_export_strips_i18n.dart',
    );
    expect(i18nFile.existsSync(), isTrue);
    final i18nSrc = i18nFile.readAsStringSync();
    files['caption_delivery_export_strips_i18n.dart'] = i18nSrc;

    final staticColorRegex = RegExp(
      r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|textPrimary|textSecondary|accent|onAccent|statusOk|statusWarn|statusError|statusInfo)\b',
    );
    for (final entry in files.entries) {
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
