import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';

dsp.V024AutomationManualGainParityReport _failingMockReport() {
  return const dsp.V024AutomationManualGainParityReport(
    sampleRate: 48000,
    durationSeconds: 0.25,
    i009ManualGainPreserved: true,
    allPassed: false,
    scenarios: <dsp.V024AutomationParityScenarioResult>[
      dsp.V024AutomationParityScenarioResult(
        scenarioId: 'mock_failed_scenario',
        ceilingDb: -1.0,
        measuredTruePeakDbtp: -0.40,
        preview512VsExportMaxDiff: 0.0025,
        preview1024VsExportMaxDiff: 0.0012,
        defaultExportBypassMaxDiff: 0.0,
        lengthDeltaSamples: 0,
        hasNonFinite: false,
        manualGainPreserved: true,
        rawMixSha256: 'raw',
        defaultExportSha256: 'raw',
        exportSha256: 'exp',
        preview512Sha256: 'p512',
        preview1024Sha256: 'p1024',
        passed: false,
      ),
    ],
  );
}

void main() {
  testWidgets(
    'T1: runs real V024AutomationManualGainParityHarness on tap and renders scenario metrics aligned to real fields',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioV024ParityDiagnosticsStrip(
                sampleRate: 48000,
                durationSeconds: 0.25,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final runButton = find.byKey(const Key('v024-parity-run-button'));
      expect(runButton, findsOneWidget);
      await tester.tap(runButton);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('v024-parity-scenario-list')), findsOneWidget);
      expect(find.textContaining('preview512 最大差'), findsWidgets);
      expect(find.textContaining('preview1024 最大差'), findsWidgets);
      expect(find.textContaining('默认导出旁路差'), findsWidgets);
      expect(find.textContaining('I-009 手动增益保留'), findsWidgets);
      expect(find.text('本地纯 Dart 场景全部通过'), findsOneWidget);
    },
  );

  testWidgets(
    'T2: displays non-dismissible honesty banner, exposes zero limiter or syncLock toggles, and highlights failure without misleading copy',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioV024ParityDiagnosticsStrip(
                initialReport: _failingMockReport(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Fixed honesty banner is always visible and non-dismissible.
      expect(find.byKey(const Key('v024-parity-honesty-banner')), findsOneWidget);
      expect(find.textContaining('defaultExportUsesLimiter: false'), findsOneWidget);
      expect(find.textContaining('v024OfficialGateFlipped: false'), findsOneWidget);
      expect(find.textContaining('verifiedOnLinuxCpuOnly: true'), findsOneWidget);
      expect(find.textContaining('I-023 仍开放'), findsOneWidget);

      // Zero switches/checkboxes (no Limiter gate toggle, no syncLock toggle).
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.byType(Checkbox), findsNothing);

      // Failure state is surfaced clearly and never claims official approval.
      expect(find.text('存在未通过场景'), findsOneWidget);
      expect(find.text('mock_failed_scenario'), findsOneWidget);
      expect(find.textContaining('已开启 Limiter'), findsNothing);
      expect(find.textContaining('官方门禁已通过'), findsNothing);
    },
  );

  testWidgets(
    'T3: meets >=48x48dp touch target and stays strictly inline with zero dialogs',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioV024ParityDiagnosticsStrip(
                sampleRate: 48000,
                durationSeconds: 0.25,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final runSize = tester.getSize(find.byKey(const Key('v024-parity-run-button')));
      expect(runSize.width, greaterThanOrEqualTo(48.0));
      expect(runSize.height, greaterThanOrEqualTo(48.0));

      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
