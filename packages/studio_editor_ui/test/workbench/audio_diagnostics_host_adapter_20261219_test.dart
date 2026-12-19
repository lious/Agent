import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_diagnostics_host_adapter.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

Widget _wrapDock(AudioDiagnosticsBundleData data) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: AudioDiagnosticsDock(
          data: data,
          initiallyExpanded: true,
        ),
      ),
    ),
  );
}

void main() {
  group('AudioDiagnosticsHostAdapter (2026-12-19)', () {
    test('T1: Web host bundle runs real V-024 DSP and forces I-023 null', () {
      final bundle = AudioDiagnosticsHostAdapter.buildWebHostBundle();

      expect(bundle.hasAnyCapture, isTrue);
      final report = bundle.v024ParityReport;
      expect(report, isNotNull);
      expect(report!.allPassed, isTrue);
      expect(report.i009ManualGainPreserved, isTrue);
      expect(report.defaultExportUsesLimiter, isFalse);
      expect(report.v024OfficialGateFlipped, isFalse);
      expect(report.verifiedOnLinuxCpuOnly, isTrue);

      // Web has no PulseAudio; I-023 fields must remain strictly uncollected.
      expect(bundle.underrunSamples, isNull);
      expect(bundle.soakRuns, isNull);
      expect(bundle.trendBaseline, isNull);
      expect(bundle.trendCandidate, isNull);
      expect(bundle.closureSoakReport, isNull);
      expect(bundle.closureTrendReport, isNull);
      expect(bundle.v024QualificationRecords, isNull);
    });

    test(
      'T2: Linux desktop bundle stays honest when I-023 is omitted and passes through real captures',
      () {
        final defaultDesktop =
            AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle();

        expect(defaultDesktop.hasAnyCapture, isTrue);
        final defaultReport = defaultDesktop.v024ParityReport;
        expect(defaultReport, isNotNull);
        expect(defaultReport!.allPassed, isTrue);
        expect(defaultReport.i009ManualGainPreserved, isTrue);
        expect(defaultReport.defaultExportUsesLimiter, isFalse);
        expect(defaultReport.v024OfficialGateFlipped, isFalse);
        expect(defaultReport.verifiedOnLinuxCpuOnly, isTrue);
        expect(defaultDesktop.underrunSamples, isNull);
        expect(defaultDesktop.soakRuns, isNull);
        expect(defaultDesktop.trendBaseline, isNull);
        expect(defaultDesktop.trendCandidate, isNull);
        expect(defaultDesktop.closureSoakReport, isNull);
        expect(defaultDesktop.closureTrendReport, isNull);

        const sample = I023PulsePhaseSample(
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 120,
          underflowCount: 0,
          presentedFrames: 4800,
        );
        const soakRun = I023PulseSoakRunInput(
          runId: 'host-capture-01',
          samples: <I023PulsePhaseSample>[sample],
        );
        final withHostCapture =
            AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
          underrunSamples: const <I023PulsePhaseSample>[sample],
          soakRuns: const <I023PulseSoakRunInput>[soakRun],
        );
        expect(withHostCapture.underrunSamples, hasLength(1));
        expect(withHostCapture.underrunSamples!.first.timestampMs, 120);
        expect(withHostCapture.soakRuns, hasLength(1));
        expect(withHostCapture.soakRuns!.first.runId, 'host-capture-01');
        expect(
          withHostCapture.soakRuns!.first.samples.first.clockSource,
          'pulse-service-noninterpolated',
        );
      },
    );

    test('T3: Invalid duration fails closed with ArgumentError', () {
      for (final bad in <double>[0.0, -0.5, double.nan, double.infinity, 12.0]) {
        expect(
          () => AudioDiagnosticsHostAdapter.buildWebHostBundle(
            v024DurationSeconds: bad,
          ),
          throwsArgumentError,
        );
        expect(
          () => AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
            v024DurationSeconds: bad,
          ),
          throwsArgumentError,
        );
      }
    });

    testWidgets(
      'T4: AudioDiagnosticsDock renders host bundle cleanly at 390x844 with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bundle = AudioDiagnosticsHostAdapter.buildWebHostBundle();
        await tester.pumpWidget(_wrapDock(bundle));
        await tester.pumpAndSettle();

        expect(find.byKey(AudioDiagnosticsDock.dockKey), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
