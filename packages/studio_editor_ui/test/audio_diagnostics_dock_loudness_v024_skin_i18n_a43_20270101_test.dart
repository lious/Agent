import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

double _relativeLuminance(Color c) {
  double lin(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
}

double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

Widget _wrapWithLocale(
  WorkbenchLocaleStore store,
  Widget child, {
  ThemeData? theme,
}) {
  return AnimatedBuilder(
    animation: store,
    builder: (context, _) => WorkbenchLocaleScope(
      store: store,
      child: MaterialApp(
        theme: theme ?? EditingBayTokens.themeData(),
        home: Directionality(
          textDirection: store.chromeDirection,
          child: Scaffold(
            body: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  );
}

Widget _buildAllThree(EditorLoudnessMeterController loudnessController) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AudioDiagnosticsDock(initiallyExpanded: true),
      const SizedBox(height: 8),
      AudioLoudnessLimiterPanel(controller: loudnessController),
      const SizedBox(height: 8),
      const AudioV024QualificationBundleStrip(
        records: <V024SliceEvidenceRecord>[],
      ),
    ],
  );
}

void main() {
  group('Slice A43: AudioDiagnosticsDock, Loudness & V024 Bundle Skin + 5-Locale RTL', () {
    testWidgets(
      'T1: default no-scope and zh-CN preserve legacy Chinese copy, Keys and permanentHonestyLocks',
      (tester) async {
        final lc = EditorLoudnessMeterController();
        addTearDown(lc.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: SingleChildScrollView(child: _buildAllThree(lc)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('音频 I-023 / V-024 诊断与证据门禁（6 项）'), findsOneWidget);
        expect(find.text('状态：未采集样本'), findsOneWidget);
        expect(find.text('复制 JSON 摘要'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.pumpAndSettle();
        expect(find.text('状态：未测量'), findsOneWidget);
        lc.measure();
        await tester.pumpAndSettle();
        expect(find.text('状态：已测量（未归一化）'), findsOneWidget);
        expect(find.text('复制响度摘要'), findsOneWidget);
        expect(find.text('V-024 / I-060 资质证据包只读门禁审计'), findsOneWidget);
        expect(find.text('重新评估证据包'), findsOneWidget);
        expect(find.text('复制资格摘要'), findsOneWidget);
        expect(
          AudioDiagnosticsDock.permanentHonestyLocks,
          contains('i023Closed=false'),
        );
        expect(
          AudioLoudnessLimiterPanel.permanentHonestyLocks,
          contains('defaultExportUsesLimiter=false'),
        );
        expect(
          AudioV024QualificationBundleStrip.permanentHonestyLocks,
          contains('defaultExportUsesLimiter == false'),
        );
      },
    );

    testWidgets(
      'T2: 4 M47 skin modes x 4 accent presets dynamically update rendered colors and AA/AAA contrast',
      (tester) async {
        final lc = EditorLoudnessMeterController();
        addTearDown(lc.dispose);

        for (final mode in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            final palette = EditingBayPalette.resolve(
              skinMode: mode,
              accentPreset: accent,
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: EditingBayTokens.themeDataFor(
                  skinMode: mode,
                  accentPreset: accent,
                ),
                home: Scaffold(
                  body: SingleChildScrollView(child: _buildAllThree(lc)),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final dockBox = tester.widget<Container>(
              find.byKey(AudioDiagnosticsDock.dockKey),
            );
            final dockDec = dockBox.decoration! as BoxDecoration;
            expect(dockDec.color, Color(palette.canvas));

            final bundleBox = tester.widget<Container>(
              find.byKey(AudioV024QualificationBundleStrip.stripKey),
            );
            final bundleDec = bundleBox.decoration! as BoxDecoration;
            expect(bundleDec.color, Color(palette.canvas));

            if (mode == EditingBaySkinMode.lightStudio) {
              expect(
                _contrastRatio(
                  Color(palette.textPrimary),
                  Color(palette.canvas),
                ),
                greaterThanOrEqualTo(4.5),
              );
            } else if (mode == EditingBaySkinMode.highContrastLight) {
              expect(
                _contrastRatio(
                  Color(palette.textPrimary),
                  Color(palette.canvas),
                ),
                greaterThanOrEqualTo(7.0),
              );
            }
          }
        }
      },
    );

    testWidgets(
      'T3: 5-locale hot switch updates all 3 panels and English display layer leaves zero residual Chinese',
      (tester) async {
        final lc = EditorLoudnessMeterController();
        addTearDown(lc.dispose);
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(store.dispose);

        await tester.pumpWidget(_wrapWithLocale(store, _buildAllThree(lc)));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
        lc.measure();
        await tester.pumpAndSettle();
        store.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        expect(
          find.text('Audio I-023 / V-024 Diagnostics & Evidence Gate (6 Items)'),
          findsOneWidget,
        );
        expect(find.text('Copy Loudness Summary'), findsOneWidget);
        expect(
          find.text('V-024 / I-060 Qualification Evidence Bundle Audit (Read-Only)'),
          findsOneWidget,
        );

        final hanRegex = RegExp(r'[\u4E00-\u9FFF]');
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data ?? '')
            .where((t) => t.isNotEmpty)
            .toList();
        expect(texts, isNotEmpty);
        for (final t in texts) {
          expect(
            hanRegex.hasMatch(t),
            isFalse,
            reason: 'Unexpected residual Chinese in English UI: "$t"',
          );
        }

        store.selectLocale(StudioUiLocale.ja);
        await tester.pumpAndSettle();
        expect(find.text('ラウドネスサマリーをコピー'), findsOneWidget);

        store.selectLocale(StudioUiLocale.es);
        await tester.pumpAndSettle();
        expect(find.text('Copiar resumen de sonoridad'), findsOneWidget);

        store.selectLocale(StudioUiLocale.ar);
        await tester.pumpAndSettle();
        expect(find.text('نسخ ملخص الجهارة'), findsOneWidget);
      },
    );

    testWidgets(
      'T4: Arabic RTL flips outer directionality while forcing technical metrics LTR guards',
      (tester) async {
        final lc = EditorLoudnessMeterController();
        addTearDown(lc.dispose);
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(store.dispose);

        await tester.pumpWidget(_wrapWithLocale(store, _buildAllThree(lc)));
        await tester.pumpAndSettle();

        expect(
          Directionality.of(
            tester.element(find.byType(AudioDiagnosticsDock)),
          ),
          TextDirection.rtl,
        );
        expect(
          Directionality.of(
            tester.element(find.byType(AudioLoudnessLimiterPanel)),
          ),
          TextDirection.rtl,
        );
        expect(
          Directionality.of(
            tester.element(find.byType(AudioV024QualificationBundleStrip)),
          ),
          TextDirection.rtl,
        );

        await tester.ensureVisible(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
        await tester.pumpAndSettle();
        final loudLtr = tester.widget<Directionality>(
          find.byKey(const Key('a43-loudness-technical-ltr')),
        );
        expect(loudLtr.textDirection, TextDirection.ltr);

        final bundleLtr = tester.widget<Directionality>(
          find.byKey(const Key('a43-v024-bundle-technical-ltr')),
        );
        expect(bundleLtr.textDirection, TextDirection.ltr);
      },
    );

    testWidgets(
      'T5: Arabic RTL x lightStudio & highContrastLight across 3 viewports zero overflow and >=48x48dp touch targets',
      (tester) async {
        final viewports = <Size>[
          const Size(1440, 900),
          const Size(1024, 768),
          const Size(390, 844),
        ];
        final modes = <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];

        for (final mode in modes) {
          for (final vp in viewports) {
            final lc = EditorLoudnessMeterController();
            addTearDown(lc.dispose);
            final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            addTearDown(store.dispose);

            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            await tester.pumpWidget(
              _wrapWithLocale(
                store,
                _buildAllThree(lc),
                theme: EditingBayTokens.themeDataFor(
                  skinMode: mode,
                  accentPreset: EditingBayAccentPreset.coral,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            await tester.ensureVisible(find.byKey(const Key('audio-loudness-limiter-panel')));
            await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
            lc.measure();
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final copySize = tester.getSize(
              find.byKey(AudioLoudnessLimiterPanel.copySummaryKey),
            );
            expect(copySize.width, greaterThanOrEqualTo(48.0));
            expect(copySize.height, greaterThanOrEqualTo(48.0));

            final reevalSize = tester.getSize(
              find.byKey(AudioV024QualificationBundleStrip.reevaluateButtonKey),
            );
            expect(reevalSize.width, greaterThanOrEqualTo(48.0));
            expect(reevalSize.height, greaterThanOrEqualTo(48.0));
          }
        }
      },
    );

    test(
      'T6: Web-safe redlines and zero residual static EditingBayTokens colors across all 3 A43 panels',
      () {
        final files = <String>[
          'lib/audio_diagnostics_dock_i18n.dart',
          'lib/audio_diagnostics_dock.dart',
          'lib/audio_loudness_limiter_panel.dart',
          'lib/audio_v024_qualification_bundle_strip.dart',
        ];
        final forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'DateTime.now',
          'Timer.',
          '剪映式',
        ];
        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo)\b',
        );

        for (final path in files) {
          final file = File(path);
          expect(file.existsSync(), isTrue, reason: 'Missing file: $path');
          final src = file.readAsStringSync();
          for (final token in forbidden) {
            expect(
              src.contains(token),
              isFalse,
              reason: '$path must not contain forbidden token "$token"',
            );
          }
          expect(
            staticColorPattern.hasMatch(src),
            isFalse,
            reason: '$path still has static EditingBayTokens color reference',
          );
        }
      },
    );
  });
}
