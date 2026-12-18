// ignore_for_file: implementation_imports
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_multi_run_soak_strip.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

List<I023PulsePhaseSample> _cleanSamples() {
  return const [
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 0,
      underflowCount: 0,
      presentedFrames: 0,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 50,
      underflowCount: 0,
      presentedFrames: 2400,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.steadyState,
      timestampMs: 100,
      underflowCount: 0,
      presentedFrames: 4800,
    ),
  ];
}

List<I023PulsePhaseSample> _intermittentResumeUnderrunSamples() {
  return const [
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 0,
      underflowCount: 0,
      presentedFrames: 0,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 100,
      underflowCount: 2,
      presentedFrames: 4800,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 160,
      underflowCount: 2,
      presentedFrames: 7680,
    ),
  ];
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('AudioI023MultiRunSoakStrip (UI Batch 11 TDD)', () {
    testWidgets(
      'T1: blocks <5 runs with INSUFFICIENT_SOAK_RUNS anti-greenwashing and surfaces 5-run intermittent underrun across 5 phases',
      (tester) async {
        I023PulseMultiRunSoakReport? shortReport;
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: [
                I023PulseSoakRunInput(runId: 'run-1', samples: _cleanSamples()),
                I023PulseSoakRunInput(runId: 'run-2', samples: _cleanSamples()),
              ],
              onReportUpdated: (report) => shortReport = report,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(shortReport, isNotNull);
        expect(shortReport!.soakGatePassed, isFalse);
        expect(shortReport!.failureReasons, contains('INSUFFICIENT_SOAK_RUNS'));
        expect(find.textContaining('INSUFFICIENT_SOAK_RUNS'), findsWidgets);

        I023PulseMultiRunSoakReport? fiveRunReport;
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: [
                I023PulseSoakRunInput(runId: 'run-1', samples: _cleanSamples()),
                I023PulseSoakRunInput(runId: 'run-2', samples: _cleanSamples()),
                I023PulseSoakRunInput(
                  runId: 'run-3',
                  samples: _intermittentResumeUnderrunSamples(),
                ),
                I023PulseSoakRunInput(runId: 'run-4', samples: _cleanSamples()),
                I023PulseSoakRunInput(runId: 'run-5', samples: _cleanSamples()),
              ],
              onReportUpdated: (report) => fiveRunReport = report,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(fiveRunReport, isNotNull);
        expect(fiveRunReport!.soakGatePassed, isFalse);
        expect(fiveRunReport!.passedRuns, 4);
        expect(fiveRunReport!.failedRuns, 1);
        expect(
          fiveRunReport!.failureReasons,
          contains('INTERMITTENT_UNDERRUN_DETECTED:resume'),
        );
        expect(
          find.textContaining('INTERMITTENT_UNDERRUN_DETECTED:resume'),
          findsWidgets,
        );
        expect(find.textContaining('run-3'), findsWidgets);
        for (final phase in I023PulseLifecyclePhase.values) {
          expect(
            find.byKey(Key('i023_soak_phase_${phase.name}')),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'T2: fail-closed inline intercepts minRequiredRuns < 5, duplicate runId, and forged clockSource telemetry',
      (tester) async {
        String? capturedError;
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: [
                I023PulseSoakRunInput(runId: 'run-1', samples: _cleanSamples()),
              ],
              minRequiredRuns: 1,
              onEvaluationError: (msg) => capturedError = msg,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedError, isNotNull);
        expect(
          find.byKey(const Key('i023_soak_fail_closed_error_card')),
          findsOneWidget,
        );

        capturedError = null;
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: [
                I023PulseSoakRunInput(runId: 'dup-1', samples: _cleanSamples()),
                I023PulseSoakRunInput(runId: 'dup-1', samples: _cleanSamples()),
              ],
              onEvaluationError: (msg) => capturedError = msg,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedError, isNotNull);
        expect(
          find.byKey(const Key('i023_soak_fail_closed_error_card')),
          findsOneWidget,
        );
        expect(find.textContaining('dup-1'), findsWidgets);

        I023PulseMultiRunSoakReport? forgedClockReport;
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: [
                I023PulseSoakRunInput(
                  runId: 'forged-clock',
                  samples: const [
                    I023PulsePhaseSample(
                      phase: I023PulseLifecyclePhase.startup,
                      timestampMs: 0,
                      underflowCount: 0,
                      presentedFrames: 0,
                      clockSource: 'interpolated-clock',
                    ),
                  ],
                ),
                I023PulseSoakRunInput(runId: 'run-2', samples: _cleanSamples()),
                I023PulseSoakRunInput(runId: 'run-3', samples: _cleanSamples()),
                I023PulseSoakRunInput(runId: 'run-4', samples: _cleanSamples()),
                I023PulseSoakRunInput(runId: 'run-5', samples: _cleanSamples()),
              ],
              onReportUpdated: (report) => forgedClockReport = report,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(forgedClockReport, isNotNull);
        expect(forgedClockReport!.soakGatePassed, isFalse);
        expect(
          forgedClockReport!.failureReasons,
          contains('INVALID_RUN_TELEMETRY:forged-clock'),
        );
        expect(
          find.textContaining('INVALID_RUN_TELEMETRY:forged-clock'),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'T3: locks five non-dismissible honesty invariants, zero write switches/sliders, >=48x48dp touch targets, and zero modal dialogs',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: [
                for (var i = 1; i <= 5; i++)
                  I023PulseSoakRunInput(
                    runId: 'clean-$i',
                    samples: _cleanSamples(),
                  ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('i023_soak_honesty_banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('pulse-service-noninterpolated'),
          findsWidgets,
        );
        expect(
          find.textContaining('physicalPresentationVerified: false'),
          findsWidgets,
        );
        expect(find.textContaining('i023Closed: false'), findsWidgets);
        expect(
          find.textContaining('verifiedOnLinuxNullSinkOnly: true'),
          findsWidgets,
        );
        expect(
          find.textContaining('singleRunPassIsSufficient: false'),
          findsWidgets,
        );

        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        final rerunFinder = find.byKey(const Key('i023_soak_rerun_btn'));
        final rerunSize = tester.getSize(rerunFinder);
        expect(rerunSize.width, greaterThanOrEqualTo(48.0));
        expect(rerunSize.height, greaterThanOrEqualTo(48.0));

        await tester.tap(rerunFinder);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
      },
    );
  });
}
