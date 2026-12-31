// ignore_for_file: implementation_imports
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_multi_run_soak_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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

List<I023PulsePhaseSample> _intermittentResumeSamples() {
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
        samples: _intermittentResumeSamples(),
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

bool _hasLiveRegion(WidgetTester tester, Finder target) {
  final ancestors = find.ancestor(of: target, matching: find.byType(Semantics));
  for (final element in ancestors.evaluate()) {
    final widget = element.widget as Semantics;
    if (widget.properties.liveRegion == true) {
      return true;
    }
  }
  final self = target.evaluate().first.widget;
  if (self is Semantics && self.properties.liveRegion == true) {
    return true;
  }
  return false;
}

void main() {
  group('Slice A29: AudioI023MultiRunSoakStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, anti-aliased Material shell & Semantics(liveRegion: true)',
      (tester) async {
        expect(
          AudioI023MultiRunSoakStrip.stripKey,
          const Key('audio_i023_multi_run_soak_strip'),
        );
        expect(
          AudioI023MultiRunSoakStrip.honestyBannerKey,
          const Key('i023_soak_honesty_banner'),
        );
        expect(
          AudioI023MultiRunSoakStrip.statusBadgeKey,
          const Key('a19-i023-soak-status-badge'),
        );
        expect(
          AudioI023MultiRunSoakStrip.rerunButtonKey,
          const Key('i023_soak_rerun_btn'),
        );
        expect(
          AudioI023MultiRunSoakStrip.copySummaryButtonKey,
          const Key('a19-i023-soak-copy-summary'),
        );
        expect(
          AudioI023MultiRunSoakStrip.copiedBadgeKey,
          const Key('a19-i023-soak-copied-badge'),
        );
        expect(
          AudioI023MultiRunSoakStrip.failClosedCardKey,
          const Key('i023_soak_fail_closed_error_card'),
        );
        expect(
          AudioI023MultiRunSoakStrip.filterAllKey,
          const Key('a19-i023-soak-filter-all'),
        );
        expect(
          AudioI023MultiRunSoakStrip.filterIssuesKey,
          const Key('a19-i023-soak-filter-issues'),
        );
        expect(
          AudioI023MultiRunSoakStrip.filterCleanKey,
          const Key('a19-i023-soak-filter-clean'),
        );
        expect(
          AudioI023MultiRunSoakStrip.filterEmptyKey,
          const Key('a19-i023-soak-filter-empty'),
        );
        expect(
          AudioI023MultiRunSoakStrip.phaseItemKey(
            I023PulseLifecyclePhase.resume,
          ),
          const Key('i023_soak_phase_resume'),
        );

        await tester.pumpWidget(
          _wrap(AudioI023MultiRunSoakStrip(runs: _fiveCleanRuns())),
        );
        await tester.pumpAndSettle();

        final materialFinder = find.ancestor(
          of: find.byKey(AudioI023MultiRunSoakStrip.stripKey),
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.clipBehavior == Clip.antiAlias,
          ),
        );
        expect(materialFinder, findsWidgets);

        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023MultiRunSoakStrip.statusBadgeKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023MultiRunSoakStrip.honestyBannerKey),
          ),
          isTrue,
        );

        // Tap issues filter on all-clean runs -> empty state has liveRegion
        await tester.tap(find.byKey(AudioI023MultiRunSoakStrip.filterIssuesKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023MultiRunSoakStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023MultiRunSoakStrip.filterEmptyKey),
          ),
          isTrue,
        );

        // Invalid minRequiredRuns -> fail-closed card has liveRegion
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: _fiveCleanRuns(),
              minRequiredRuns: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023MultiRunSoakStrip.failClosedCardKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023MultiRunSoakStrip.failClosedCardKey),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'T2: 3 phase filter chips & rerun/copy buttons expose MergeSemantics + button/enabled/selected',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(AudioI023MultiRunSoakStrip(runs: _fiveRunsWithResumeIssue())),
          );
          await tester.pumpAndSettle();

          for (final key in [
            AudioI023MultiRunSoakStrip.filterAllKey,
            AudioI023MultiRunSoakStrip.filterIssuesKey,
            AudioI023MultiRunSoakStrip.filterCleanKey,
            AudioI023MultiRunSoakStrip.rerunButtonKey,
            AudioI023MultiRunSoakStrip.copySummaryButtonKey,
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            expect(
              find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
              findsWidgets,
            );
            final node = tester.getSemantics(finder);
            expect(node.flagsCollection.isButton, isTrue);
            expect(node.flagsCollection.isEnabled, Tristate.isTrue);
          }

          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023MultiRunSoakStrip.filterAllKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023MultiRunSoakStrip.filterIssuesKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          await tester.tap(
            find.byKey(AudioI023MultiRunSoakStrip.filterIssuesKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023MultiRunSoakStrip.filterIssuesKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023MultiRunSoakStrip.filterAllKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock summary, 5 permanentHonestyLocks, Clipboard + onSummaryCopied & timer-free auto-reset',
      (tester) async {
        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedClipboard = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        var callbackCount = 0;
        final runs = _fiveRunsWithResumeIssue();
        await tester.pumpWidget(
          _wrap(
            AudioI023MultiRunSoakStrip(
              runs: runs,
              onSummaryCopied: () => callbackCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          AudioI023MultiRunSoakStrip.permanentHonestyLocks.length,
          5,
        );
        expect(
          AudioI023MultiRunSoakStrip.permanentHonestyLocks,
          containsAll(<String>[
            'clockSource=pulse-service-noninterpolated',
            'physicalPresentationVerified=false',
            'i023Closed=false',
            'verifiedOnLinuxNullSinkOnly=true',
            'singleRunPassIsSufficient=false',
          ]),
        );

        await tester.tap(
          find.byKey(AudioI023MultiRunSoakStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(callbackCount, 1);
        expect(copiedClipboard, isNotNull);
        for (final lock in AudioI023MultiRunSoakStrip.permanentHonestyLocks) {
          expect(copiedClipboard, contains(lock));
        }
        expect(
          find.byKey(AudioI023MultiRunSoakStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023MultiRunSoakStrip.copiedBadgeKey),
          ),
          isTrue,
        );

        // Filter switch resets copied badge without Timer
        await tester.tap(find.byKey(AudioI023MultiRunSoakStrip.filterCleanKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023MultiRunSoakStrip.copiedBadgeKey),
          findsNothing,
        );

        // Copy again, then rerun resets copied badge
        await tester.tap(
          find.byKey(AudioI023MultiRunSoakStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(callbackCount, 2);
        expect(
          find.byKey(AudioI023MultiRunSoakStrip.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.tap(find.byKey(AudioI023MultiRunSoakStrip.rerunButtonKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023MultiRunSoakStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp touch',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrap(AudioI023MultiRunSoakStrip(runs: _fiveRunsWithResumeIssue())),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          for (final key in [
            AudioI023MultiRunSoakStrip.rerunButtonKey,
            AudioI023MultiRunSoakStrip.copySummaryButtonKey,
            AudioI023MultiRunSoakStrip.filterAllKey,
            AudioI023MultiRunSoakStrip.filterIssuesKey,
            AudioI023MultiRunSoakStrip.filterCleanKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
      },
    );

    test('T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics & 5 honesty locks guard', () {
      final src = File('lib/audio_i023_multi_run_soak_strip.dart')
          .readAsStringSync();
      for (final forbidden in [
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
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(src, isNot(contains(forbidden)));
      }
      expect(src, contains('Clip.antiAlias'));
      expect(src, contains('MergeSemantics'));
      expect(src, contains('liveRegion: true'));
      expect(src, contains('permanentHonestyLocks'));
      expect(src, contains('singleRunPassIsSufficient=false'));
      expect(src, contains('i023Closed=false'));
    });
  });
}
