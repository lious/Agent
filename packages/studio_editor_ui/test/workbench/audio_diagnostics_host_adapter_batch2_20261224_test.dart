import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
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

List<I023PulseSoakRunInput> _sampleRuns(
  String prefix, {
  required int underflowsPerRun,
}) {
  return List<I023PulseSoakRunInput>.generate(2, (int idx) {
    return I023PulseSoakRunInput(
      runId: '$prefix-run-${idx + 1}',
      samples: <I023PulsePhaseSample>[
        I023PulsePhaseSample(
          phase: I023PulseLifecyclePhase.startup,
          timestampMs: 100 + idx * 10,
          underflowCount: underflowsPerRun,
          presentedFrames: 4800,
        ),
        I023PulsePhaseSample(
          phase: I023PulseLifecyclePhase.steadyState,
          timestampMs: 500 + idx * 10,
          underflowCount: 0,
          presentedFrames: 24000,
        ),
      ],
    );
  });
}

void main() {
  group('AudioDiagnosticsHostAdapter Batch 2 (2026-12-24)', () {
    test(
      'T1: buildV024QualificationRecords & includeV024QualificationBundle derive all 4 real slices with locked honesty invariants',
      () {
        final records =
            AudioDiagnosticsHostAdapter.buildV024QualificationRecords();
        expect(records, hasLength(4));
        expect(
          records.map((r) => r.sliceId).toList(),
          equals(<String>['slice1', 'slice2', 'slice3', 'slice4']),
        );
        for (final rec in records) {
          expect(rec.passed, isTrue);
          expect(rec.evidenceSha256, isNotEmpty);
          expect(rec.defaultExportUsesLimiter, isFalse);
          expect(rec.v024OfficialGateFlipped, isFalse);
          expect(rec.verifiedOnLinuxCpuOnly, isTrue);
        }
        expect(() => records.add(records.first), throwsUnsupportedError);

        final webBundle = AudioDiagnosticsHostAdapter.buildWebHostBundle(
          includeV024QualificationBundle: true,
        );
        expect(webBundle.v024ParityReport, isNotNull);
        expect(webBundle.v024QualificationRecords, hasLength(4));
        final evaluated = dsp.V024QualificationEvidenceBundleEvaluator.evaluate(
          webBundle.v024QualificationRecords!,
        );
        expect(evaluated.canFlipOfficialExportGate, isFalse);
        expect(evaluated.defaultExportUsesLimiter, isFalse);
        expect(evaluated.v024OfficialGateFlipped, isFalse);
        expect(evaluated.verifiedOnLinuxCpuOnly, isTrue);
        expect(evaluated.platformReviewAccepted, isFalse);
        expect(evaluated.remainingBlockingGates, isNotEmpty);

        // Web host must keep all 6 I-023 fields strictly null.
        expect(webBundle.underrunSamples, isNull);
        expect(webBundle.soakRuns, isNull);
        expect(webBundle.trendBaseline, isNull);
        expect(webBundle.trendCandidate, isNull);
        expect(webBundle.closureSoakReport, isNull);
        expect(webBundle.closureTrendReport, isNull);
      },
    );

    test(
      'T2: caller-supplied v024QualificationRecords takes precedence and invalid duration fails closed',
      () {
        const custom = <dsp.V024SliceEvidenceRecord>[
          dsp.V024SliceEvidenceRecord(
            sliceId: 'slice3',
            schema: 'studio.audio.v024Slice3.v1',
            passed: true,
            verifiedOnLinuxCpuOnly: true,
            defaultExportUsesLimiter: false,
            v024OfficialGateFlipped: false,
            evidenceSha256: 'custom-sha256-record',
          ),
        ];
        final bundle = AudioDiagnosticsHostAdapter.buildWebHostBundle(
          includeV024QualificationBundle: true,
          v024QualificationRecords: custom,
        );
        expect(bundle.v024QualificationRecords, hasLength(1));
        expect(
          bundle.v024QualificationRecords!.first.evidenceSha256,
          'custom-sha256-record',
        );

        for (final bad in <double>[0.0, -0.5, double.nan, double.infinity, 12.0]) {
          expect(
            () => AudioDiagnosticsHostAdapter.buildV024QualificationRecords(
              v024DurationSeconds: bad,
            ),
            throwsArgumentError,
          );
        }
      },
    );

    test(
      'T3: Linux desktop host derives I-023 soak/trend/closure reports only from real non-empty soakRuns and stays null when omitted',
      () {
        final emptyDerived =
            AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
          deriveI023ReportsFromSoakRuns: true,
        );
        expect(emptyDerived.closureSoakReport, isNull);
        expect(emptyDerived.trendBaseline, isNull);
        expect(emptyDerived.trendCandidate, isNull);
        expect(emptyDerived.closureTrendReport, isNull);

        final emptyListDerived =
            AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
          soakRuns: const <I023PulseSoakRunInput>[],
          baselineSoakRuns: const <I023PulseSoakRunInput>[],
          deriveI023ReportsFromSoakRuns: true,
        );
        expect(emptyListDerived.closureSoakReport, isNull);
        expect(emptyListDerived.trendBaseline, isNull);
        expect(emptyListDerived.trendCandidate, isNull);
        expect(emptyListDerived.closureTrendReport, isNull);

        final baselineRuns = _sampleRuns('baseline', underflowsPerRun: 2);
        final candidateRuns = _sampleRuns('candidate', underflowsPerRun: 0);
        final derived = AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
          underrunSamples: candidateRuns.first.samples,
          soakRuns: candidateRuns,
          baselineSoakRuns: baselineRuns,
          deriveI023ReportsFromSoakRuns: true,
          includeV024QualificationBundle: true,
        );

        expect(derived.closureSoakReport, isNotNull);
        expect(derived.trendBaseline, isNotNull);
        expect(derived.trendCandidate, isNotNull);
        expect(derived.closureTrendReport, isNotNull);
        expect(derived.v024QualificationRecords, hasLength(4));

        final soak = derived.closureSoakReport!;
        expect(soak.clockSource, 'pulse-service-noninterpolated');
        expect(soak.physicalPresentationVerified, isFalse);
        expect(soak.i023Closed, isFalse);
        expect(soak.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(soak.singleRunPassIsSufficient, isFalse);

        final trend = derived.closureTrendReport!;
        expect(trend.clockSource, 'pulse-service-noninterpolated');
        expect(trend.i023Closed, isFalse);
        expect(trend.physicalPresentationVerified, isFalse);
        expect(trend.verifiedOnLinuxNullSinkOnly, isTrue);
        expect(trend.provesPhysicalHardwareFix, isFalse);
      },
    );

    testWidgets(
      'T4: full 6-strip AudioDiagnosticsDock renders cleanly at 390x844 and 1280x800 with zero overflow and zero Dialog',
      (WidgetTester tester) async {
        final baselineRuns = _sampleRuns('ui-base', underflowsPerRun: 1);
        final candidateRuns = _sampleRuns('ui-cand', underflowsPerRun: 0);
        final fullBundle =
            AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
          underrunSamples: candidateRuns.first.samples,
          soakRuns: candidateRuns,
          baselineSoakRuns: baselineRuns,
          deriveI023ReportsFromSoakRuns: true,
          includeV024QualificationBundle: true,
        );

        for (final size in const <Size>[Size(390, 844), Size(1280, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapDock(fullBundle));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(AudioDiagnosticsDock.dockKey), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );
  });
}
