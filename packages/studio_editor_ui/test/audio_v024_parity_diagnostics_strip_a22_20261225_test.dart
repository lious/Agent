import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

dsp.V024AutomationParityScenarioResult _scenario({
  required String id,
  required bool passed,
}) {
  return dsp.V024AutomationParityScenarioResult(
    scenarioId: id,
    ceilingDb: -1.0,
    measuredTruePeakDbtp: passed ? -1.02 : -0.45,
    preview512VsExportMaxDiff: passed ? 1.0e-7 : 2.5e-3,
    preview1024VsExportMaxDiff: passed ? 1.2e-7 : 3.1e-3,
    defaultExportBypassMaxDiff: 0.0,
    lengthDeltaSamples: 0,
    hasNonFinite: false,
    manualGainPreserved: passed,
    rawMixSha256: 'raw_$id',
    defaultExportSha256: 'raw_$id',
    exportSha256: 'exp_$id',
    preview512Sha256: 'p512_$id',
    preview1024Sha256: 'p1024_$id',
    passed: passed,
  );
}

dsp.V024AutomationManualGainParityReport _allPassedReport() {
  return dsp.V024AutomationManualGainParityReport(
    sampleRate: 48000,
    durationSeconds: 1.5,
    scenarios: <dsp.V024AutomationParityScenarioResult>[
      _scenario(id: 'linear_ramp_clean', passed: true),
      _scenario(id: 'hold_step_clean', passed: true),
    ],
    i009ManualGainPreserved: true,
    allPassed: true,
  );
}

dsp.V024AutomationManualGainParityReport _mixedReport() {
  return dsp.V024AutomationManualGainParityReport(
    sampleRate: 48000,
    durationSeconds: 1.5,
    scenarios: <dsp.V024AutomationParityScenarioResult>[
      _scenario(id: 'linear_ramp_clean', passed: true),
      _scenario(id: 'hot_bus_overshoot', passed: false),
      _scenario(id: 'hold_step_clean', passed: true),
    ],
    i009ManualGainPreserved: false,
    allPassed: false,
  );
}

Widget _wrapStrip({
  dsp.V024AutomationManualGainParityReport? initialReport,
  dsp.V024AutomationManualGainParityReport Function()? runDiagnostics,
}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: AudioV024ParityDiagnosticsStrip(
          initialReport: initialReport,
          runDiagnostics: runDiagnostics,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice A22: AudioV024ParityDiagnosticsStrip responsive polish & TDD', () {
    testWidgets(
      'T1: legacy Keys, honesty banner, read-only invariant, onAccent contrast & status badge',
      (WidgetTester tester) async {
        // Empty state first.
        await tester.pumpWidget(_wrapStrip());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('audio-v024-parity-diagnostics-strip')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('v024-parity-honesty-banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('v024-parity-run-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('a22-v024-parity-status-badge')),
          findsNothing,
        );

        // Primary button uses EditingBayTokens.accent / onAccent.
        final FilledButton runBtn = tester.widget<FilledButton>(
          find.byKey(const Key('v024-parity-run-button')),
        );
        expect(
          runBtn.style?.backgroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          runBtn.style?.foregroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.onAccent),
        );

        // Strict read-only invariant.
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);

        // Loaded report state preserves scenario list & shows status badge.
        await tester.pumpWidget(_wrapStrip(initialReport: _allPassedReport()));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('v024-parity-scenario-list')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('a22-v024-parity-status-badge')),
          findsOneWidget,
        );
        expect(find.text('本地纯 Dart 场景全部通过'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: three-state scenario filter chips (all/failed/passed) & inline empty state',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrapStrip(initialReport: _mixedReport()));
        await tester.pumpAndSettle();

        final Finder allChip = find.byKey(
          const Key('a22-v024-parity-filter-all'),
        );
        final Finder failedChip = find.byKey(
          const Key('a22-v024-parity-filter-failed'),
        );
        final Finder passedChip = find.byKey(
          const Key('a22-v024-parity-filter-passed'),
        );

        expect(allChip, findsOneWidget);
        expect(failedChip, findsOneWidget);
        expect(passedChip, findsOneWidget);
        expect(find.text('全部场景 (3)'), findsOneWidget);
        expect(find.text('仅未通过 (1)'), findsOneWidget);
        expect(find.text('仅通过 (2)'), findsOneWidget);

        // Filter failed => only hot_bus_overshoot shown.
        await tester.tap(failedChip);
        await tester.pumpAndSettle();
        expect(find.text('hot_bus_overshoot'), findsOneWidget);
        expect(find.text('linear_ramp_clean'), findsNothing);
        expect(find.text('hold_step_clean'), findsNothing);
        expect(
          find.byKey(const Key('a22-v024-parity-filter-empty')),
          findsNothing,
        );

        // Filter passed => only 2 clean scenarios shown.
        await tester.tap(passedChip);
        await tester.pumpAndSettle();
        expect(find.text('hot_bus_overshoot'), findsNothing);
        expect(find.text('linear_ramp_clean'), findsOneWidget);
        expect(find.text('hold_step_clean'), findsOneWidget);

        // All-passed report + failed filter => inline empty state.
        await tester.pumpWidget(_wrapStrip(initialReport: _allPassedReport()));
        await tester.pumpAndSettle();
        expect(find.text('仅未通过 (0)'), findsOneWidget);
        await tester.tap(failedChip);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a22-v024-parity-filter-empty')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic parity summary, copy receipt, 3-way auto-reset & null/error hiding',
      (WidgetTester tester) async {
        final report = _mixedReport();
        final String s1 =
            AudioV024ParityDiagnosticsStrip.buildDeterministicParitySummary(
          report,
        );
        final String s2 =
            AudioV024ParityDiagnosticsStrip.buildDeterministicParitySummary(
          report,
        );

        expect(s1, equals(s2));
        expect(AudioV024ParityDiagnosticsStrip.permanentHonestyLocks.length, 5);
        for (final lock in AudioV024ParityDiagnosticsStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }
        expect(
          RegExp(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}').hasMatch(s1),
          isFalse,
        );

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final map = call.arguments as Map<dynamic, dynamic>;
            copiedText = map['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        // Empty state hides copy button, receipt & filter bar.
        await tester.pumpWidget(_wrapStrip());
        await tester.pumpAndSettle();
        final Finder copyBtn = find.byKey(
          const Key('a22-v024-parity-copy-summary'),
        );
        final Finder copiedBadge = find.byKey(
          const Key('a22-v024-parity-copied-badge'),
        );
        expect(copyBtn, findsNothing);
        expect(copiedBadge, findsNothing);
        expect(
          find.byKey(const Key('a22-v024-parity-filter-all')),
          findsNothing,
        );

        // Loaded report => copy writes deterministic summary & shows receipt.
        bool shouldThrow = false;
        await tester.pumpWidget(
          _wrapStrip(
            initialReport: report,
            runDiagnostics: () {
              if (shouldThrow) {
                throw StateError('injected failure');
              }
              return report;
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(copyBtn, findsOneWidget);
        expect(copiedBadge, findsNothing);

        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedText, equals(s1));
        expect(copiedBadge, findsOneWidget);

        // Reset path 1: switching filter clears receipt.
        await tester.tap(find.byKey(const Key('a22-v024-parity-filter-failed')));
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Copy again, then Reset path 2: tapping run button clears receipt.
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedBadge, findsOneWidget);

        await tester.tap(find.byKey(const Key('v024-parity-run-button')));
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Copy again, then Reset path 3: didUpdateWidget clears receipt.
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedBadge, findsOneWidget);

        await tester.pumpWidget(
          _wrapStrip(
            initialReport: _allPassedReport(),
            runDiagnostics: () {
              if (shouldThrow) {
                throw StateError('injected failure');
              }
              return _allPassedReport();
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Error state hides copy button & receipt.
        shouldThrow = true;
        await tester.tap(find.byKey(const Key('v024-parity-run-button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('本地纯 Dart 诊断运行失败'), findsOneWidget);
        expect(copyBtn, findsNothing);
        expect(copiedBadge, findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final List<Size> viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrapStrip(initialReport: _mixedReport()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final List<Key> interactiveKeys = <Key>[
            const Key('v024-parity-run-button'),
            const Key('a22-v024-parity-copy-summary'),
            const Key('a22-v024-parity-filter-all'),
            const Key('a22-v024-parity-filter-failed'),
            const Key('a22-v024-parity-filter-passed'),
          ];
          for (final key in interactiveKeys) {
            final Size targetSize = tester.getSize(find.byKey(key));
            expect(
              targetSize.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48dp on $size',
            );
            expect(
              targetSize.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48dp on $size',
            );
          }
        }
      },
    );

    test('T5: static Web-safe & UI redline guard on audio_v024_parity_diagnostics_strip.dart', () {
      final File file = File('lib/audio_v024_parity_diagnostics_strip.dart');
      expect(file.existsSync(), isTrue);
      final String code = file
          .readAsLinesSync()
          .where((String line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      final List<RegExp> forbidden = <RegExp>[
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'package:studio_editor_ui/studio_editor_ui\.dart'),
        RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        RegExp(r'Color\(0x'),
        RegExp(r'showDialog'),
        RegExp(r'AlertDialog'),
        RegExp(r'showModalBottomSheet'),
        RegExp(r'DateTime\.now'),
        RegExp(r'\bTimer\b'),
      ];

      for (final pattern in forbidden) {
        expect(
          pattern.hasMatch(code),
          isFalse,
          reason: 'Forbidden pattern matched: ${pattern.pattern}',
        );
      }

      for (final lock in AudioV024ParityDiagnosticsStrip.permanentHonestyLocks) {
        expect(code, contains(lock));
      }
    });
  });
}
