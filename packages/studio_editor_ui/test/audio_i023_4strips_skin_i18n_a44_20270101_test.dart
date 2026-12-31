// ignore_for_file: implementation_imports

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_editor_ui/audio_i023_multi_run_soak_strip.dart';
import 'package:studio_editor_ui/audio_i023_soak_trend_strip.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

double _relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

List<I023PulseSoakRunInput> _buildSoakRuns({
  int runCount = 3,
  bool includeUnderrun = false,
}) {
  return <I023PulseSoakRunInput>[
    for (var i = 0; i < runCount; i++)
      I023PulseSoakRunInput(
        runId: 'run-${i + 1}',
        samples: <I023PulsePhaseSample>[
          const I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 0,
            underflowCount: 0,
            presentedFrames: 960,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 1000,
            underflowCount: (includeUnderrun && i == 0) ? 1 : 0,
            presentedFrames: 48960,
          ),
        ],
      ),
  ];
}

Widget _buildAll4Strips({
  required List<I023PulseSoakRunInput> runs,
  required I023PulseMultiRunSoakReport baselineReport,
  required I023PulseMultiRunSoakReport candidateReport,
  required List<I023PulsePhaseSample> samples,
}) {
  return SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AudioI023ClosureEvidenceGateStrip(
          soakReport: candidateReport,
          releaseCandidateLabel: 'rc-a44-test',
        ),
        const SizedBox(height: 8),
        AudioI023MultiRunSoakStrip(runs: runs),
        const SizedBox(height: 8),
        AudioI023SoakTrendStrip(
          baseline: baselineReport,
          candidate: candidateReport,
          baselineLabel: 'base-a44',
          candidateLabel: 'cand-a44',
        ),
        const SizedBox(height: 8),
        AudioI023UnderrunPhaseStrip(samples: samples),
      ],
    ),
  );
}

void main() {
  final runs = _buildSoakRuns(runCount: 3, includeUnderrun: true);
  final baselineReport = I023PulseMultiRunSoakEvaluator.evaluate(
    _buildSoakRuns(runCount: 3, includeUnderrun: false),
  );
  final candidateReport = I023PulseMultiRunSoakEvaluator.evaluate(runs);
  final samples = runs.first.samples;

  group('Slice A44: 4 I-023 Audio Diagnostic Strips Dynamic Skin + 5-Locale RTL', () {
    testWidgets(
      'T1: default no-scope and zh-CN preserve legacy Chinese copy, Keys and permanentHonestyLocks',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeDataFor(
              skinMode: EditingBaySkinMode.darkPro,
              accentPreset: EditingBayAccentPreset.iceBlue,
            ),
            home: Scaffold(
              body: _buildAll4Strips(
                runs: runs,
                baselineReport: baselineReport,
                candidateReport: candidateReport,
                samples: samples,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('I-023 关闭证据门禁与外部签核阻断审计（只读）'),
          findsOneWidget,
        );
        expect(
          find.text('I-023 多轮 PulseAudio 启动/恢复 Underrun Soak 门禁诊断'),
          findsOneWidget,
        );
        expect(
          find.text('I-023 多轮 Pulse Soak 趋势对比审计（只读）'),
          findsOneWidget,
        );
        expect(
          find.text('音频 I-023 Underrun 分阶段只读诊断'),
          findsOneWidget,
        );

        expect(
          AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks,
          contains('i023Closed == false'),
        );
        expect(
          AudioI023MultiRunSoakStrip.permanentHonestyLocks,
          contains('i023Closed=false'),
        );
        expect(
          AudioI023SoakTrendStrip.permanentHonestyLocks,
          contains('provesPhysicalHardwareFix=false'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.permanentHonestyLocks,
          contains('singleRunPassIsSufficient=false'),
        );
      },
    );

    testWidgets(
      'T2: 4 M47 skin modes x 4 accent presets dynamically update rendered colors and AA/AAA contrast',
      (tester) async {
        for (final skin in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            final expectedPalette = EditingBayPalette.resolve(
              skinMode: skin,
              accentPreset: accent,
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: EditingBayTokens.themeDataFor(
                  skinMode: skin,
                  accentPreset: accent,
                ),
                home: Scaffold(
                  body: _buildAll4Strips(
                    runs: runs,
                    baselineReport: baselineReport,
                    candidateReport: candidateReport,
                    samples: samples,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final materials = tester.widgetList<Material>(
              find.descendant(
                of: find.byType(AudioI023ClosureEvidenceGateStrip),
                matching: find.byType(Material),
              ),
            );
            expect(
              materials.any((m) => m.color == Color(expectedPalette.surface)),
              isTrue,
              reason:
                  'ClosureGateStrip must render surface for $skin / $accent',
            );

            final soakMaterials = tester.widgetList<Material>(
              find.descendant(
                of: find.byType(AudioI023MultiRunSoakStrip),
                matching: find.byType(Material),
              ),
            );
            expect(
              soakMaterials.any(
                (m) => m.color == Color(expectedPalette.surface),
              ),
              isTrue,
              reason: 'MultiRunSoakStrip must render surface for $skin / $accent',
            );

            final trendMaterials = tester.widgetList<Material>(
              find.descendant(
                of: find.byType(AudioI023SoakTrendStrip),
                matching: find.byType(Material),
              ),
            );
            expect(
              trendMaterials.any(
                (m) => m.color == Color(expectedPalette.surface),
              ),
              isTrue,
              reason: 'SoakTrendStrip must render surface for $skin / $accent',
            );

            final phaseMaterials = tester.widgetList<Material>(
              find.descendant(
                of: find.byType(AudioI023UnderrunPhaseStrip),
                matching: find.byType(Material),
              ),
            );
            expect(
              phaseMaterials.any(
                (m) =>
                    m.color == Color(expectedPalette.canvas) ||
                    m.color == Color(expectedPalette.surface),
              ),
              isTrue,
              reason: 'UnderrunPhaseStrip must render canvas/surface for $skin / $accent',
            );

            // Verify accent preset is actually applied to primary buttons.
            final primaryBtns = tester.widgetList<ButtonStyleButton>(
              find.bySubtype<ButtonStyleButton>(),
            );
            expect(
              primaryBtns.any((b) {
                final bg = b.style?.backgroundColor?.resolve(<WidgetState>{});
                return bg == Color(expectedPalette.accent);
              }),
              isTrue,
              reason: 'Primary buttons must reflect $accent on $skin',
            );

            if (skin == EditingBaySkinMode.lightStudio) {
              final ratio = _contrastRatio(
                Color(expectedPalette.textPrimary),
                Color(expectedPalette.surface),
              );
              expect(ratio, greaterThanOrEqualTo(4.5));
            }
            if (skin == EditingBaySkinMode.highContrastLight) {
              final ratio = _contrastRatio(
                Color(expectedPalette.textPrimary),
                Color(expectedPalette.surface),
              );
              expect(ratio, greaterThanOrEqualTo(7.0));
            }
          }
        }
      },
    );

    testWidgets(
      'T3: 5-locale hot switch updates all 4 strips and English display layer leaves zero residual Chinese',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: ListenableBuilder(
              listenable: localeStore,
              builder: (context, _) {
                return MaterialApp(
                  theme: EditingBayTokens.themeDataFor(
                    skinMode: EditingBaySkinMode.darkPro,
                    accentPreset: EditingBayAccentPreset.iceBlue,
                  ),
                  home: Directionality(
                    textDirection: localeStore.chromeDirection,
                    child: Scaffold(
                      body: _buildAll4Strips(
                        runs: runs,
                        baselineReport: baselineReport,
                        candidateReport: candidateReport,
                        samples: samples,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cjk = RegExp(r'[\u4e00-\u9fff]');

        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        final enTexts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
            .toList();
        expect(
          enTexts.where((s) => cjk.hasMatch(s)).toList(),
          isEmpty,
          reason: 'English display layer across all 4 I-023 strips must contain zero residual Chinese',
        );

        for (final locale in <StudioUiLocale>[
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();
          expect(
            find.text('I-023 关闭证据门禁与外部签核阻断审计（只读）'),
            findsNothing,
            reason: 'Locale $locale should replace Chinese title',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL flips outer directionality while forcing technical metrics LTR guards',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeDataFor(
                skinMode: EditingBaySkinMode.lightStudio,
                accentPreset: EditingBayAccentPreset.emerald,
              ),
              home: Directionality(
                textDirection: localeStore.chromeDirection,
                child: Scaffold(
                  body: _buildAll4Strips(
                    runs: runs,
                    baselineReport: baselineReport,
                    candidateReport: candidateReport,
                    samples: samples,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Directionality.of(
            tester.element(find.byType(AudioI023ClosureEvidenceGateStrip)),
          ),
          TextDirection.rtl,
        );

        for (final guardKey in const <Key>[
          Key('a44-gate-technical-ltr'),
          Key('a44-soak-technical-ltr'),
          Key('a44-trend-technical-ltr'),
          Key('a44-phase-technical-ltr'),
        ]) {
          final finder = find.byKey(guardKey);
          expect(finder, findsWidgets, reason: 'Missing LTR guard $guardKey');
          final dir = tester.widget<Directionality>(finder.first);
          expect(dir.textDirection, TextDirection.ltr);
        }
      },
    );

    testWidgets(
      'T5: Arabic RTL x lightStudio & highContrastLight across 3 viewports zero overflow and >=48x48dp touch targets',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        for (final skin in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              WorkbenchLocaleScope(
                store: localeStore,
                child: MaterialApp(
                  theme: EditingBayTokens.themeDataFor(
                    skinMode: skin,
                    accentPreset: EditingBayAccentPreset.amber,
                  ),
                  home: Directionality(
                    textDirection: localeStore.chromeDirection,
                    child: Scaffold(
                      body: _buildAll4Strips(
                        runs: runs,
                        baselineReport: baselineReport,
                        candidateReport: candidateReport,
                        samples: samples,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            for (final btnKey in const <Key>[
              AudioI023ClosureEvidenceGateStrip.recheckButtonKey,
              AudioI023ClosureEvidenceGateStrip.copySummaryButtonKey,
              AudioI023MultiRunSoakStrip.rerunButtonKey,
              AudioI023MultiRunSoakStrip.copySummaryButtonKey,
              AudioI023SoakTrendStrip.recheckButtonKey,
              AudioI023SoakTrendStrip.copySummaryButtonKey,
              AudioI023UnderrunPhaseStrip.reevaluateButtonKey,
              AudioI023UnderrunPhaseStrip.copySummaryButtonKey,
            ]) {
              final box = tester.getSize(find.byKey(btnKey));
              expect(box.width, greaterThanOrEqualTo(48.0));
              expect(box.height, greaterThanOrEqualTo(48.0));
            }
          }
        }
      },
    );

    test(
      'T6: Web-safe redlines and zero residual static EditingBayTokens colors across all 4 A44 strips',
      () {
        final staticColorRe = RegExp(
          r'EditingBayTokens\.(?!cardRadius\b|minTouch\b|sectionSpacing\b|compactPadding\b|panelPadding\b|themeDataFor\b|darkTheme\b|lightTheme\b)[a-zA-Z0-9_]+',
        );
        final banned = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_editor_ui/studio_editor_ui.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog(',
          'AlertDialog(',
          'SimpleDialog(',
          'showModalBottomSheet(',
          'DateTime.now',
          'Timer.',
          '剪映式',
        ];

        for (final path in const <String>[
          'lib/audio_i023_strips_i18n.dart',
          'lib/audio_i023_closure_evidence_gate_strip.dart',
          'lib/audio_i023_multi_run_soak_strip.dart',
          'lib/audio_i023_soak_trend_strip.dart',
          'lib/audio_i023_underrun_phase_strip.dart',
        ]) {
          final file = File(path);
          expect(file.existsSync(), isTrue, reason: 'Missing $path');
          final src = file.readAsStringSync();
          for (final token in banned) {
            expect(src.contains(token), isFalse, reason: '$path contains banned $token');
          }
          expect(
            staticColorRe.allMatches(src).map((m) => m.group(0)).toList(),
            isEmpty,
            reason: '$path still has static EditingBayTokens color references',
          );
        }
      },
    );
  });
}
