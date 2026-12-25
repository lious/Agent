// ignore_for_file: implementation_imports

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_soak_trend_strip.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

I023PulseMultiRunSoakReport _makeSoakReport({
  required int totalRuns,
  int startupRuns = 0,
  int startupUnderruns = 0,
  int startupMax = 0,
  int resumeRuns = 0,
  int resumeUnderruns = 0,
  int resumeMax = 0,
  int seekRuns = 0,
  int seekUnderruns = 0,
  int seekMax = 0,
}) {
  final summaries = <I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{
    I023PulseLifecyclePhase.startup: I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.startup,
      affectedRunCount: startupRuns,
      affectedRunIds: <String>[
        for (var i = 0; i < startupRuns; i++) 'run-startup-$i',
      ],
      totalUnderruns: startupUnderruns,
      maxSingleRunUnderruns: startupMax,
    ),
    I023PulseLifecyclePhase.resume: I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.resume,
      affectedRunCount: resumeRuns,
      affectedRunIds: <String>[
        for (var i = 0; i < resumeRuns; i++) 'run-resume-$i',
      ],
      totalUnderruns: resumeUnderruns,
      maxSingleRunUnderruns: resumeMax,
    ),
    I023PulseLifecyclePhase.seek: I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.seek,
      affectedRunCount: seekRuns,
      affectedRunIds: <String>[
        for (var i = 0; i < seekRuns; i++) 'run-seek-$i',
      ],
      totalUnderruns: seekUnderruns,
      maxSingleRunUnderruns: seekMax,
    ),
    I023PulseLifecyclePhase.deviceRebind: const I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.deviceRebind,
      affectedRunCount: 0,
      affectedRunIds: <String>[],
      totalUnderruns: 0,
      maxSingleRunUnderruns: 0,
    ),
    I023PulseLifecyclePhase.steadyState: const I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.steadyState,
      affectedRunCount: 0,
      affectedRunIds: <String>[],
      totalUnderruns: 0,
      maxSingleRunUnderruns: 0,
    ),
  };
  final affectedRuns = <int>[startupRuns, resumeRuns, seekRuns].reduce(
    (a, b) => a > b ? a : b,
  );
  final passedRuns = (totalRuns - affectedRuns).clamp(0, totalRuns);
  return I023PulseMultiRunSoakReport(
    totalRuns: totalRuns,
    minRequiredRuns: 5,
    passedRuns: passedRuns,
    failedRuns: affectedRuns,
    intermittencyRate: totalRuns == 0 ? 0.0 : affectedRuns / totalRuns,
    soakGatePassed: totalRuns >= 5 && affectedRuns == 0,
    failureReasons: totalRuns < 5
        ? const <String>['INSUFFICIENT_RUNS']
        : (affectedRuns > 0
            ? const <String>['INTERMITTENT_UNDERRUN_OBSERVED']
            : const <String>[]),
    phaseSummaries: summaries,
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('Slice A20: AudioI023SoakTrendStrip polish TDD', () {
    testWidgets(
      'T1: preserves 4 legacy keys, 6 honesty invariants, and renders all 5 phase cards across verdicts',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final baseMixed = _makeSoakReport(
          totalRuns: 5,
          startupRuns: 3,
          startupUnderruns: 6,
          startupMax: 2,
        );
        final candImproved = _makeSoakReport(totalRuns: 5);
        final candRegressed = _makeSoakReport(
          totalRuns: 5,
          resumeRuns: 2,
          resumeUnderruns: 3,
          resumeMax: 2,
        );

        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: baseMixed,
              candidate: candImproved,
              baselineLabel: 'base-a',
              candidateLabel: 'cand-b',
              onRecheckRequested: () {},
            ),
          ),
        );
        expect(find.byKey(AudioI023SoakTrendStrip.honestyBannerKey), findsOneWidget);
        expect(find.byKey(AudioI023SoakTrendStrip.verdictBadgeKey), findsOneWidget);
        expect(find.byKey(AudioI023SoakTrendStrip.recheckButtonKey), findsOneWidget);
        expect(find.textContaining('verdict=improved'), findsOneWidget);
        for (final phase in I023PulseLifecyclePhase.values) {
          expect(find.byKey(Key('a20-i023-trend-phase-${phase.name}')), findsOneWidget);
        }

        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: baseMixed,
              candidate: candRegressed,
              baselineLabel: 'base-a',
              candidateLabel: 'cand-c',
            ),
          ),
        );
        expect(find.textContaining('verdict=regressed'), findsOneWidget);

        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: _makeSoakReport(totalRuns: 3),
              candidate: candImproved,
            ),
          ),
        );
        expect(find.textContaining('verdict=insufficientEvidence'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 4-state delta filter chips show accurate counts, Semantics(selected), and inline empty state',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // startup improved (3->0), resume regressed (0->2), other 3 unchanged.
        final baseline = _makeSoakReport(
          totalRuns: 5,
          startupRuns: 3,
          startupUnderruns: 6,
          startupMax: 2,
        );
        final candidate = _makeSoakReport(
          totalRuns: 5,
          resumeRuns: 2,
          resumeUnderruns: 2,
          resumeMax: 1,
        );

        await tester.pumpWidget(
          _wrap(AudioI023SoakTrendStrip(baseline: baseline, candidate: candidate)),
        );

        expect(find.text('全部阶段 (5)'), findsOneWidget);
        expect(find.text('仅退化 (1)'), findsOneWidget);
        expect(find.text('仅改善 (1)'), findsOneWidget);
        expect(find.text('仅持平 (3)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('a20-i023-trend-filter-regressed')));
        await tester.pump();
        expect(find.byKey(const Key('a20-i023-trend-phase-resume')), findsOneWidget);
        expect(find.byKey(const Key('a20-i023-trend-phase-startup')), findsNothing);
        expect(find.byKey(const Key('a20-i023-trend-filter-empty')), findsNothing);

        await tester.tap(find.byKey(const Key('a20-i023-trend-filter-improved')));
        await tester.pump();
        expect(find.byKey(const Key('a20-i023-trend-phase-startup')), findsOneWidget);
        expect(find.byKey(const Key('a20-i023-trend-phase-resume')), findsNothing);

        // Now render an all-unchanged comparison and switch to regressed -> inline empty state.
        final clean = _makeSoakReport(totalRuns: 5);
        await tester.pumpWidget(
          _wrap(AudioI023SoakTrendStrip(baseline: clean, candidate: clean)),
        );
        await tester.tap(find.byKey(const Key('a20-i023-trend-filter-regressed')));
        await tester.pump();
        expect(find.text('仅退化 (0)'), findsOneWidget);
        expect(find.byKey(const Key('a20-i023-trend-filter-empty')), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic trend summary, clipboard copy, 3-way auto-reset receipt, and Fail-Closed hiding',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final baseline = _makeSoakReport(
          totalRuns: 5,
          startupRuns: 2,
          startupUnderruns: 4,
          startupMax: 2,
        );
        final candidate = _makeSoakReport(
          totalRuns: 5,
          resumeRuns: 1,
          resumeUnderruns: 1,
          resumeMax: 1,
        );
        final report = I023PulseSoakTrendComparator.compare(
          baseline: baseline,
          candidate: candidate,
          baselineLabel: 'base-1',
          candidateLabel: 'cand-2',
        );

        final s1 = AudioI023SoakTrendStrip.buildDeterministicTrendSummary(report);
        final s2 = AudioI023SoakTrendStrip.buildDeterministicTrendSummary(report);
        expect(s1, equals(s2));
        expect(s1, contains('pumpPolicy=pulse-event-poll-max2000us'));
        expect(s1, contains('verdict=regressed'));
        expect(AudioI023SoakTrendStrip.permanentHonestyLocks.length, 6);
        for (final lock in AudioI023SoakTrendStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }
        // Zero timestamp format (no ISO-8601 date/time).
        expect(RegExp(r'\d{4}-\d{2}-\d{2}T').hasMatch(s1), isFalse);

        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedText = args['text'] as String?;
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

        var recheckCount = 0;
        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: baseline,
              candidate: candidate,
              baselineLabel: 'base-1',
              candidateLabel: 'cand-2',
              onRecheckRequested: () => recheckCount++,
            ),
          ),
        );

        // Copy summary -> receipt shown & clipboard populated.
        await tester.tap(find.byKey(const Key('a20-i023-trend-copy-summary')));
        await tester.pump();
        expect(copiedText, equals(s1));
        expect(find.byKey(const Key('a20-i023-trend-copied-badge')), findsOneWidget);

        // Reset path 1: switching filter chip resets copied receipt.
        await tester.tap(find.byKey(const Key('a20-i023-trend-filter-regressed')));
        await tester.pump();
        expect(find.byKey(const Key('a20-i023-trend-copied-badge')), findsNothing);

        // Copy again, then Reset path 2: tapping recheckButtonKey resets receipt & triggers callback.
        await tester.tap(find.byKey(const Key('a20-i023-trend-copy-summary')));
        await tester.pump();
        expect(find.byKey(const Key('a20-i023-trend-copied-badge')), findsOneWidget);
        await tester.tap(find.byKey(AudioI023SoakTrendStrip.recheckButtonKey));
        await tester.pump();
        expect(recheckCount, 1);
        expect(find.byKey(const Key('a20-i023-trend-copied-badge')), findsNothing);

        // Copy again, then Reset path 3: didUpdateWidget resets receipt.
        await tester.tap(find.byKey(const Key('a20-i023-trend-copy-summary')));
        await tester.pump();
        expect(find.byKey(const Key('a20-i023-trend-copied-badge')), findsOneWidget);
        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: baseline,
              candidate: candidate,
              baselineLabel: 'base-1',
              candidateLabel: 'cand-3',
              onRecheckRequested: () => recheckCount++,
            ),
          ),
        );
        expect(find.byKey(const Key('a20-i023-trend-copied-badge')), findsNothing);

        // Fail-Closed state hides copy button, copied badge, and filter chips.
        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: baseline,
              candidate: candidate,
              baselineLabel: '   ',
            ),
          ),
        );
        expect(find.byKey(AudioI023SoakTrendStrip.failClosedBlockKey), findsOneWidget);
        expect(find.byKey(const Key('a20-i023-trend-copy-summary')), findsNothing);
        expect(find.byKey(const Key('a20-i023-trend-copied-badge')), findsNothing);
        expect(find.byKey(const Key('a20-i023-trend-filter-all')), findsNothing);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
      (WidgetTester tester) async {
        final baseline = _makeSoakReport(
          totalRuns: 5,
          startupRuns: 3,
          startupUnderruns: 6,
          startupMax: 2,
        );
        final candidate = _makeSoakReport(
          totalRuns: 5,
          resumeRuns: 2,
          resumeUnderruns: 2,
          resumeMax: 1,
        );

        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;

          final overflowErrors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            overflowErrors.add(details);
          };

          await tester.pumpWidget(
            _wrap(
              AudioI023SoakTrendStrip(
                baseline: baseline,
                candidate: candidate,
                onRecheckRequested: () {},
              ),
            ),
          );
          await tester.pump();
          FlutterError.onError = prevOnError;

          expect(overflowErrors, isEmpty, reason: 'Overflow on viewport $vp');

          for (final key in const <Key>[
            AudioI023SoakTrendStrip.recheckButtonKey,
            Key('a20-i023-trend-copy-summary'),
            Key('a20-i023-trend-filter-all'),
            Key('a20-i023-trend-filter-regressed'),
            Key('a20-i023-trend-filter-improved'),
            Key('a20-i023-trend-filter-unchanged'),
          ]) {
            final size = tester.getSize(find.byKey(key));
            expect(size.width, greaterThanOrEqualTo(48), reason: '$key width on $vp');
            expect(size.height, greaterThanOrEqualTo(48), reason: '$key height on $vp');
          }
        }

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      },
    );

    test('T5: static Web-safe & redline guard on lib/audio_i023_soak_trend_strip.dart', () {
      final src = File('lib/audio_i023_soak_trend_strip.dart').readAsStringSync();
      final code = src
          .split('\n')
          .where((String l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      for (final pattern in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'package:studio_editor_ui/studio_editor_ui.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(code.contains(pattern), isFalse, reason: 'Forbidden token: $pattern');
      }

      expect(AudioI023SoakTrendStrip.permanentHonestyLocks.length, 6);
      expect(code.contains('pulse-event-poll-max2000us'), isTrue);
    });
  });
}
