// ignore_for_file: implementation_imports
import 'dart:io';

import 'package:flutter/services.dart';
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

List<I023PulseSoakRunInput> _fiveCleanRuns() => [
      for (var i = 1; i <= 5; i++)
        I023PulseSoakRunInput(runId: 'clean-$i', samples: _cleanSamples()),
    ];

List<I023PulseSoakRunInput> _fiveRunsWithResumeIssue() => [
      I023PulseSoakRunInput(runId: 'run-1', samples: _cleanSamples()),
      I023PulseSoakRunInput(runId: 'run-2', samples: _cleanSamples()),
      I023PulseSoakRunInput(
        runId: 'run-3',
        samples: _intermittentResumeUnderrunSamples(),
      ),
      I023PulseSoakRunInput(runId: 'run-4', samples: _cleanSamples()),
      I023PulseSoakRunInput(runId: 'run-5', samples: _cleanSamples()),
    ];

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('Slice A19: AudioI023MultiRunSoakStrip polish TDD', () {
    testWidgets(
      'T1: responsive status badge & legacy Keys preserved across insufficient, intermittent-issue, and 5-run-clean states',
      (tester) async {
        // 2 runs -> blocked (INSUFFICIENT_SOAK_RUNS)
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: _fiveCleanRuns().take(2).toList(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('audio_i023_multi_run_soak_strip')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('i023_soak_honesty_banner')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('i023_soak_rerun_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('a19-i023-soak-status-badge')),
          findsOneWidget,
        );
        expect(find.textContaining('多轮 Soak 门禁未通过'), findsWidgets);

        // 5 runs with resume issue -> blocked
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(runs: _fiveRunsWithResumeIssue()),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-status-badge')),
          findsOneWidget,
        );
        expect(
          find.textContaining('INTERMITTENT_UNDERRUN_DETECTED:resume'),
          findsWidgets,
        );

        // 5 clean runs -> Linux null-sink gate passed, i023Closed remains false
        await tester.pumpWidget(
          _wrap(AudioI023MultiRunSoakStrip(runs: _fiveCleanRuns())),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-status-badge')),
          findsOneWidget,
        );
        expect(
          find.textContaining('多轮 Soak 门禁通过（仅 Linux 虚拟槽）'),
          findsWidgets,
        );
        expect(find.textContaining('i023Closed: false'), findsWidgets);
        for (final phase in I023PulseLifecyclePhase.values) {
          expect(
            find.byKey(Key('i023_soak_phase_${phase.name}')),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'T2: 3-state phase filter chips (all/issues/clean) with accurate counts and inline empty state',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(runs: _fiveRunsWithResumeIssue()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('全部阶段 (5)'), findsOneWidget);
        expect(find.text('仅告警阶段 (1)'), findsOneWidget);
        expect(find.text('仅无欠载 (4)'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('a19-i023-soak-filter-issues')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('i023_soak_phase_resume')), findsOneWidget);
        expect(
          find.byKey(const Key('i023_soak_phase_startup')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('a19-i023-soak-filter-empty')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const Key('a19-i023-soak-filter-clean')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('i023_soak_phase_resume')), findsNothing);
        expect(
          find.byKey(const Key('i023_soak_phase_startup')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('i023_soak_phase_steadyState')),
          findsOneWidget,
        );

        // Switch to 5 clean runs -> issues filter shows inline empty state
        await tester.pumpWidget(
          _wrap(AudioI023MultiRunSoakStrip(runs: _fiveCleanRuns())),
        );
        await tester.pumpAndSettle();
        expect(find.text('仅告警阶段 (0)'), findsOneWidget);
        expect(find.text('仅无欠载 (5)'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('a19-i023-soak-filter-issues')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-filter-empty')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('i023_soak_phase_startup')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T3: deterministic soak summary, clipboard copy, 3-way auto-reset receipt, and Fail-Closed hiding',
      (tester) async {
        String? clipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardText = args['text'] as String?;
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

        I023PulseMultiRunSoakReport? captured;
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: _fiveRunsWithResumeIssue(),
              onReportUpdated: (r) => captured = r,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(captured, isNotNull);

        final s1 = AudioI023MultiRunSoakStrip.buildDeterministicSoakSummary(
          captured!,
        );
        final s2 = AudioI023MultiRunSoakStrip.buildDeterministicSoakSummary(
          captured!,
        );
        expect(s1, equals(s2));
        for (final lock in AudioI023MultiRunSoakStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }
        expect(s1, contains('pumpPolicy=pulse-event-poll-max2000us'));
        expect(s1, contains('provesPhysicalHardwareFix=false'));
        expect(s1, contains('INTERMITTENT_UNDERRUN_DETECTED:resume'));
        expect(s1, isNot(matches(RegExp(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}'))));

        // Copy -> badge appears
        expect(
          find.byKey(const Key('a19-i023-soak-copied-badge')),
          findsNothing,
        );
        await tester.tap(find.byKey(const Key('a19-i023-soak-copy-summary')));
        await tester.pumpAndSettle();
        expect(clipboardText, equals(s1));
        expect(
          find.byKey(const Key('a19-i023-soak-copied-badge')),
          findsOneWidget,
        );

        // Reset path 1: filter tap
        await tester.tap(
          find.byKey(const Key('a19-i023-soak-filter-issues')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-copied-badge')),
          findsNothing,
        );

        // Copy again -> reset path 2: rerun tap
        await tester.tap(find.byKey(const Key('a19-i023-soak-copy-summary')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-copied-badge')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('i023_soak_rerun_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-copied-badge')),
          findsNothing,
        );

        // Copy again -> reset path 3: didUpdateWidget
        await tester.tap(find.byKey(const Key('a19-i023-soak-copy-summary')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-copied-badge')),
          findsOneWidget,
        );
        await tester.pumpWidget(
          _wrap(AudioI023MultiRunSoakStrip(runs: _fiveCleanRuns())),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a19-i023-soak-copied-badge')),
          findsNothing,
        );

        // Fail-Closed hides copy button, receipt, and filters
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: _fiveCleanRuns().take(1).toList(),
              minRequiredRuns: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('i023_soak_fail_closed_error_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('a19-i023-soak-copy-summary')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('a19-i023-soak-filter-all')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
      (tester) async {
        const viewports = [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        final errors = <FlutterErrorDetails>[];
        final origOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() {
          FlutterError.onError = origOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrap(
              AudioI023MultiRunSoakStrip(runs: _fiveRunsWithResumeIssue()),
            ),
          );
          await tester.pumpAndSettle();

          for (final key in const [
            Key('i023_soak_rerun_btn'),
            Key('a19-i023-soak-copy-summary'),
            Key('a19-i023-soak-filter-all'),
            Key('a19-i023-soak-filter-issues'),
            Key('a19-i023-soak-filter-clean'),
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height at $size',
            );
          }
        }
        expect(errors, isEmpty);
      },
    );

    test('T5: static Web-safe & EditingBayTokens UI redline guard', () {
      final src = File('lib/audio_i023_multi_run_soak_strip.dart')
          .readAsStringSync();
      final noComments = src.replaceAll(RegExp(r'//.*'), '');
      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_editor_ui/studio_editor_ui.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(noComments.contains(forbidden), isFalse, reason: forbidden);
      }
      expect(
        AudioI023MultiRunSoakStrip.permanentHonestyLocks,
        hasLength(5),
      );
      expect(
        AudioI023MultiRunSoakStrip.permanentHonestyLocks,
        contains('i023Closed=false'),
      );
    });
  });
}
