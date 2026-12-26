import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_editor_ui/audio_i023_multi_run_soak_strip.dart';
import 'package:studio_editor_ui/audio_i023_soak_trend_strip.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

AudioDiagnosticsBundleData _i023OnlyBundle() {
  final collector = I023PulseLiveTelemetryCollector();
  collector.ingestPulseStatusJson(
    const <String, Object?>{
      'clockSource': 'pulse-service-noninterpolated',
      'pumpPolicy': 'pulse-event-poll-max2000us',
      'presentedSample': 960,
      'underruns': 0,
    },
    phase: I023PulseLifecyclePhase.startup,
    timestampMs: 0,
  );
  collector.ingestPulseStatusJson(
    const <String, Object?>{
      'clockSource': 'pulse-service-noninterpolated',
      'pumpPolicy': 'pulse-event-poll-max2000us',
      'presentedSample': 1920,
      'underruns': 1,
    },
    phase: I023PulseLifecyclePhase.resume,
    timestampMs: 40,
  );
  collector.finalizeCurrentRun(runId: 'a23-run-1');
  final runs = collector.completedRuns;
  final allSamples = <I023PulsePhaseSample>[
    for (final run in runs) ...run.samples,
  ];
  final soakReport = I023PulseMultiRunSoakEvaluator.evaluate(runs);
  return AudioDiagnosticsBundleData(
    underrunSamples: allSamples,
    soakRuns: runs,
    closureSoakReport: soakReport,
  );
}

dsp.V024AutomationManualGainParityReport _v024ParityReport() {
  return dsp.V024AutomationManualGainParityReport(
    sampleRate: 48000,
    durationSeconds: 1.5,
    scenarios: <dsp.V024AutomationParityScenarioResult>[
      dsp.V024AutomationParityScenarioResult(
        scenarioId: 'linear_ramp_clean',
        ceilingDb: -1.0,
        measuredTruePeakDbtp: -1.02,
        preview512VsExportMaxDiff: 1.0e-7,
        preview1024VsExportMaxDiff: 1.2e-7,
        defaultExportBypassMaxDiff: 0.0,
        lengthDeltaSamples: 0,
        hasNonFinite: false,
        manualGainPreserved: true,
        rawMixSha256: 'raw_linear_ramp_clean',
        defaultExportSha256: 'raw_linear_ramp_clean',
        exportSha256: 'exp_linear_ramp_clean',
        preview512Sha256: 'p512_linear_ramp_clean',
        preview1024Sha256: 'p1024_linear_ramp_clean',
        passed: true,
      ),
    ],
    i009ManualGainPreserved: true,
    allPassed: true,
  );
}

List<dsp.V024SliceEvidenceRecord> _v024Records() {
  return const <dsp.V024SliceEvidenceRecord>[
    dsp.V024SliceEvidenceRecord(
      sliceId: 'slice1',
      schema: 'studio.audio.v024SLICE1.v1',
      passed: true,
      verifiedOnLinuxCpuOnly: true,
      defaultExportUsesLimiter: false,
      v024OfficialGateFlipped: false,
      evidenceSha256: '1111111111111111aaaaaaaaaaaaaaaa',
    ),
  ];
}

AudioDiagnosticsBundleData _v024OnlyBundle() {
  return AudioDiagnosticsBundleData(
    v024ParityReport: _v024ParityReport(),
  );
}

AudioDiagnosticsBundleData _combinedPartialBundle() {
  final i023 = _i023OnlyBundle();
  return AudioDiagnosticsBundleData(
    underrunSamples: i023.underrunSamples,
    v024ParityReport: _v024ParityReport(),
  );
}

AudioDiagnosticsBundleData _fullSixBundle() {
  final i023 = _i023OnlyBundle();
  return AudioDiagnosticsBundleData(
    underrunSamples: i023.underrunSamples,
    soakRuns: i023.soakRuns,
    trendBaseline: i023.closureSoakReport,
    trendCandidate: i023.closureSoakReport,
    closureSoakReport: i023.closureSoakReport,
    v024ParityReport: _v024ParityReport(),
    v024QualificationRecords: _v024Records(),
  );
}

Widget _wrapDock(Widget dock) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: dock,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice A23: AudioDiagnosticsDock CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys & JSON schema, renders 5-state liveRegion statusBadgeKey',
      (tester) async {
        final notifier = ValueNotifier<AudioDiagnosticsBundleData?>(null);
        final semanticsHandle = tester.ensureSemantics();
        addTearDown(notifier.dispose);
        try {

        await tester.pumpWidget(
          _wrapDock(
            AudioDiagnosticsDock(
              dataListenable: notifier,
              initiallyExpanded: true,
            ),
          ),
        );

        expect(find.byKey(AudioDiagnosticsDock.dockKey), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.toggleHeaderKey), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.emptyStateKey), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.statusBadgeKey), findsOneWidget);
        expect(find.text('状态：未采集样本'), findsOneWidget);

        final badgeSemantics = tester.getSemantics(
          find.byKey(AudioDiagnosticsDock.statusBadgeKey),
        );
        expect(
          badgeSemantics.flagsCollection.isLiveRegion,
          isTrue,
        );

        // State 2: I-023 only
        notifier.value = _i023OnlyBundle();
        await tester.pumpAndSettle();
        expect(find.text('状态：仅 I-023 采集'), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.liveSummaryKey), findsOneWidget);

        // State 3: V-024 only
        notifier.value = _v024OnlyBundle();
        await tester.pumpAndSettle();
        expect(find.text('状态：仅 V-024 采集'), findsOneWidget);

        // State 4: Combined partial
        notifier.value = _combinedPartialBundle();
        await tester.pumpAndSettle();
        expect(find.text('状态：I-023 / V-024 联合采集'), findsOneWidget);

        // State 5: Full 6/6
        notifier.value = _fullSixBundle();
        await tester.pumpAndSettle();
        expect(find.text('状态：6/6 已采集（门禁未翻转）'), findsOneWidget);
        expect(find.byType(AudioI023UnderrunPhaseStrip), findsOneWidget);
        expect(find.byType(AudioI023MultiRunSoakStrip), findsOneWidget);
        expect(find.byType(AudioI023SoakTrendStrip), findsOneWidget);
        expect(find.byType(AudioI023ClosureEvidenceGateStrip), findsOneWidget);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsOneWidget);
        expect(find.byType(AudioV024QualificationBundleStrip), findsOneWidget);

        // JSON schema & locks preserved
        final map = AudioDiagnosticsDock.buildDeterministicEvidenceMap(
          notifier.value,
        );
        expect(map['schema'], equals(AudioDiagnosticsDock.evidenceSchemaVersion));
        expect(map['activeStripCount'], equals(6));
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T2: I-023 / V-024 partition filter chips, filterEmptyKey & Semantics(button, selected)',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {

        await tester.pumpWidget(
          _wrapDock(
            AudioDiagnosticsDock(
              data: _i023OnlyBundle(),
              initiallyExpanded: true,
            ),
          ),
        );

        expect(find.byKey(AudioDiagnosticsDock.filterAllKey), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.filterI023Key), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.filterV024Key), findsOneWidget);
        expect(find.byKey(AudioDiagnosticsDock.filterEmptyKey), findsNothing);

        final headerSem = tester.getSemantics(
          find.byKey(AudioDiagnosticsDock.toggleHeaderKey),
        );
        expect(headerSem.flagsCollection.isButton, isTrue);

        final allSemBefore = tester.getSemantics(
          find.byKey(AudioDiagnosticsDock.filterAllKey),
        );
        expect(allSemBefore.flagsCollection.isButton, isTrue);
        expect(allSemBefore.flagsCollection.isSelected, Tristate.isTrue);

        // Switch to V-024 on I-023-only bundle -> honest filterEmptyKey
        await tester.tap(find.byKey(AudioDiagnosticsDock.filterV024Key));
        await tester.pumpAndSettle();

        expect(find.byKey(AudioDiagnosticsDock.filterEmptyKey), findsOneWidget);
        expect(find.byType(AudioI023UnderrunPhaseStrip), findsNothing);
        expect(find.byType(AudioV024ParityDiagnosticsStrip), findsNothing);

        final v024Sem = tester.getSemantics(
          find.byKey(AudioDiagnosticsDock.filterV024Key),
        );
        expect(v024Sem.flagsCollection.isButton, isTrue);
        expect(v024Sem.flagsCollection.isSelected, Tristate.isTrue);

        // Switch to I-023 -> restores I-023 strips
        await tester.tap(find.byKey(AudioDiagnosticsDock.filterI023Key));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.filterEmptyKey), findsNothing);
        expect(find.byType(AudioI023UnderrunPhaseStrip), findsOneWidget);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T3: copy JSON summary liveRegion notice + timer-free multi-route auto-reset',
      (tester) async {
        final clipboardWrites = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<Object?, Object?>;
              clipboardWrites.add(args['text']! as String);
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final notifier = ValueNotifier<AudioDiagnosticsBundleData?>(
          _i023OnlyBundle(),
        );
        final semanticsHandle = tester.ensureSemantics();
        addTearDown(notifier.dispose);
        try {

        await tester.pumpWidget(
          _wrapDock(
            AudioDiagnosticsDock(
              dataListenable: notifier,
              initiallyExpanded: true,
            ),
          ),
        );

        // Route 1: filter switch resets copied notice
        await tester.tap(find.byKey(AudioDiagnosticsDock.copyEvidenceJsonKey));
        await tester.pumpAndSettle();
        expect(clipboardWrites, hasLength(1));
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsOneWidget);
        final copiedSem = tester.getSemantics(
          find.byKey(AudioDiagnosticsDock.copiedNoticeKey),
        );
        expect(copiedSem.flagsCollection.isLiveRegion, isTrue);

        await tester.tap(find.byKey(AudioDiagnosticsDock.filterI023Key));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsNothing);

        // Route 2: JSON preview toggle resets copied notice
        await tester.tap(find.byKey(AudioDiagnosticsDock.copyEvidenceJsonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsOneWidget);

        await tester.tap(find.byKey(AudioDiagnosticsDock.toggleEvidenceJsonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsNothing);

        // Route 3: live dataListenable update resets copied notice
        await tester.tap(find.byKey(AudioDiagnosticsDock.copyEvidenceJsonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsOneWidget);

        notifier.value = _v024OnlyBundle();
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsNothing);

        // Route 4: collapse & re-expand resets copied notice
        await tester.tap(find.byKey(AudioDiagnosticsDock.copyEvidenceJsonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsOneWidget);

        await tester.tap(find.byKey(AudioDiagnosticsDock.toggleHeaderKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AudioDiagnosticsDock.toggleHeaderKey));
        await tester.pumpAndSettle();
        expect(find.byKey(AudioDiagnosticsDock.copiedNoticeKey), findsNothing);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final viewports = <Size>[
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

          await tester.pumpWidget(
            _wrapDock(
              AudioDiagnosticsDock(
                data: _combinedPartialBundle(),
                initiallyExpanded: true,
                onResetLiveCapture: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            AudioDiagnosticsDock.toggleHeaderKey,
            AudioDiagnosticsDock.filterAllKey,
            AudioDiagnosticsDock.filterI023Key,
            AudioDiagnosticsDock.filterV024Key,
            AudioDiagnosticsDock.toggleEvidenceJsonKey,
            AudioDiagnosticsDock.copyEvidenceJsonKey,
            AudioDiagnosticsDock.resetLiveCaptureKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48dp on $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48dp on $size',
            );
          }
        }
      },
    );

    test('T5: static Web-safe, redline & 12 permanentHonestyLocks guard', () {
      expect(AudioDiagnosticsDock.permanentHonestyLocks, hasLength(12));
      for (final lock in const <String>[
        'clockSource=pulse-service-noninterpolated',
        'pumpPolicy=pulse-event-poll-max2000us',
        'physicalPresentationVerified=false',
        'i023Closed=false',
        'canCloseI023=false',
        'verifiedOnLinuxNullSinkOnly=true',
        'singleRunPassIsSufficient=false',
        'provesPhysicalHardwareFix=false',
        'defaultExportUsesLimiter=false',
        'v024OfficialGateFlipped=false',
        'verifiedOnLinuxCpuOnly=true',
        'platformReviewAccepted=false',
      ]) {
        expect(AudioDiagnosticsDock.permanentHonestyLocks, contains(lock));
      }

      final source = File('lib/audio_diagnostics_dock.dart').readAsStringSync();
      for (final forbidden in const <String>[
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(
          source.contains(forbidden),
          isFalse,
          reason: 'Forbidden token $forbidden found in audio_diagnostics_dock.dart',
        );
      }
    });
  });
}
