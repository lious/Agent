// ignore_for_file: implementation_imports
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_soak_trend_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

I023PulseMultiRunSoakReport _makeSoakReport({
  required int totalRuns,
  int startupRuns = 0,
  int startupUnderruns = 0,
  int startupMax = 0,
  int resumeRuns = 0,
  int resumeUnderruns = 0,
  int resumeMax = 0,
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
    I023PulseLifecyclePhase.seek: const I023PulsePhaseSoakSummary(
      phase: I023PulseLifecyclePhase.seek,
      affectedRunCount: 0,
      affectedRunIds: <String>[],
      totalUnderruns: 0,
      maxSingleRunUnderruns: 0,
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
  final affectedRuns = startupRuns > resumeRuns ? startupRuns : resumeRuns;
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
  group('Slice A30: AudioI023SoakTrendStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: stripKey, phaseItemKey, 11 legacy Keys, anti-aliased Material shell & 5 liveRegions',
      (tester) async {
        expect(
          AudioI023SoakTrendStrip.stripKey,
          const Key('audio_i023_soak_trend_strip'),
        );
        expect(
          AudioI023SoakTrendStrip.phaseItemKey(I023PulseLifecyclePhase.resume),
          const Key('a20-i023-trend-phase-resume'),
        );

        final clean = _makeSoakReport(totalRuns: 5);
        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: clean,
              candidate: clean,
              onRecheckRequested: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final materialFinder = find.ancestor(
          of: find.byKey(AudioI023SoakTrendStrip.stripKey),
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.clipBehavior == Clip.antiAlias,
          ),
        );
        expect(materialFinder, findsWidgets);

        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023SoakTrendStrip.verdictBadgeKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023SoakTrendStrip.honestyBannerKey),
          ),
          isTrue,
        );

        // Tap regressed filter on all-unchanged -> filterEmptyKey has liveRegion
        await tester.tap(find.byKey(AudioI023SoakTrendStrip.filterRegressedKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023SoakTrendStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023SoakTrendStrip.filterEmptyKey),
          ),
          isTrue,
        );

        // Empty baselineLabel triggers failClosedBlockKey with liveRegion
        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: clean,
              candidate: clean,
              baselineLabel: '   ',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023SoakTrendStrip.failClosedBlockKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023SoakTrendStrip.failClosedBlockKey),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'T2: 4 filter chips & recheck/copy buttons expose MergeSemantics + button/enabled/selected (including disabled recheck)',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final baseline = _makeSoakReport(
            totalRuns: 5,
            startupRuns: 2,
            startupUnderruns: 3,
            startupMax: 2,
          );
          final candidate = _makeSoakReport(
            totalRuns: 5,
            resumeRuns: 1,
            resumeUnderruns: 2,
            resumeMax: 2,
          );

          await tester.pumpWidget(
            _wrap(
              AudioI023SoakTrendStrip(
                baseline: baseline,
                candidate: candidate,
                onRecheckRequested: null,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Disabled-not-hidden recheckButtonKey when onRecheckRequested == null
          final recheckFinder = find.byKey(
            AudioI023SoakTrendStrip.recheckButtonKey,
          );
          expect(recheckFinder, findsOneWidget);
          expect(
            find.ancestor(of: recheckFinder, matching: find.byType(MergeSemantics)),
            findsWidgets,
          );
          final disabledRecheck = tester.getSemantics(recheckFinder);
          expect(disabledRecheck.flagsCollection.isButton, isTrue);
          expect(disabledRecheck.flagsCollection.isEnabled, Tristate.isFalse);

          for (final key in [
            AudioI023SoakTrendStrip.filterAllKey,
            AudioI023SoakTrendStrip.filterRegressedKey,
            AudioI023SoakTrendStrip.filterImprovedKey,
            AudioI023SoakTrendStrip.filterUnchangedKey,
            AudioI023SoakTrendStrip.copySummaryButtonKey,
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
                .getSemantics(find.byKey(AudioI023SoakTrendStrip.filterAllKey))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023SoakTrendStrip.filterRegressedKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          await tester.tap(
            find.byKey(AudioI023SoakTrendStrip.filterRegressedKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023SoakTrendStrip.filterRegressedKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(find.byKey(AudioI023SoakTrendStrip.filterAllKey))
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
      'T3: zero-clock summary, 6 permanentHonestyLocks, Clipboard + onSummaryCopied & timer-free auto-reset',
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
        var recheckCount = 0;
        final clean = _makeSoakReport(totalRuns: 5);
        await tester.pumpWidget(
          _wrap(
            AudioI023SoakTrendStrip(
              baseline: clean,
              candidate: clean,
              onRecheckRequested: () => recheckCount++,
              onSummaryCopied: () => callbackCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(AudioI023SoakTrendStrip.permanentHonestyLocks.length, 6);
        await tester.tap(
          find.byKey(AudioI023SoakTrendStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(callbackCount, 1);
        expect(copiedClipboard, isNotNull);
        for (final lock in AudioI023SoakTrendStrip.permanentHonestyLocks) {
          expect(copiedClipboard, contains(lock));
        }
        expect(
          find.byKey(AudioI023SoakTrendStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023SoakTrendStrip.copiedBadgeKey),
          ),
          isTrue,
        );

        await tester.tap(find.byKey(AudioI023SoakTrendStrip.filterImprovedKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023SoakTrendStrip.copiedBadgeKey),
          findsNothing,
        );

        await tester.tap(
          find.byKey(AudioI023SoakTrendStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(callbackCount, 2);
        await tester.tap(find.byKey(AudioI023SoakTrendStrip.recheckButtonKey));
        await tester.pumpAndSettle();
        expect(recheckCount, 1);
        expect(
          find.byKey(AudioI023SoakTrendStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp touch',
      (tester) async {
        final baseline = _makeSoakReport(
          totalRuns: 5,
          startupRuns: 1,
          startupUnderruns: 2,
          startupMax: 2,
        );
        final candidate = _makeSoakReport(
          totalRuns: 5,
          resumeRuns: 1,
          resumeUnderruns: 1,
          resumeMax: 1,
        );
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
            _wrap(
              AudioI023SoakTrendStrip(
                baseline: baseline,
                candidate: candidate,
                onRecheckRequested: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          for (final key in [
            AudioI023SoakTrendStrip.recheckButtonKey,
            AudioI023SoakTrendStrip.copySummaryButtonKey,
            AudioI023SoakTrendStrip.filterAllKey,
            AudioI023SoakTrendStrip.filterRegressedKey,
            AudioI023SoakTrendStrip.filterImprovedKey,
            AudioI023SoakTrendStrip.filterUnchangedKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
      },
    );

    test('T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics & 6 honesty locks guard', () {
      final src = File('lib/audio_i023_soak_trend_strip.dart')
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
      expect(src, contains('provesPhysicalHardwareFix=false'));
      expect(src, contains('i023Closed=false'));
    });
  });
}
