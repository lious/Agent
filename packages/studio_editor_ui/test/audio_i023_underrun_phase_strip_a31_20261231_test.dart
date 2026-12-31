// ignore_for_file: implementation_imports
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

List<I023PulsePhaseSample> _cleanSamples() => const [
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

List<I023PulsePhaseSample> _resumeIssueSamples() => const [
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
  group('Slice A31: AudioI023UnderrunPhaseStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material shell & 5 liveRegions',
      (tester) async {
        expect(
          AudioI023UnderrunPhaseStrip.stripKey,
          const Key('audio_i023_underrun_phase_strip'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.honestyBannerKey,
          const ValueKey<String>('i023_phase_honesty_banner'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.reevaluateButtonKey,
          const ValueKey<String>('i023_phase_reevaluate_button'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.errorCardKey,
          const ValueKey<String>('i023_phase_rejection_banner'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.copySummaryButtonKey,
          const Key('a21-i023-phase-copy-summary'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.copiedBadgeKey,
          const Key('a21-i023-phase-copied-badge'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.statusBadgeKey,
          const Key('a21-i023-phase-status-badge'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.filterAllKey,
          const Key('a21-i023-phase-filter-all'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.filterIssuesKey,
          const Key('a21-i023-phase-filter-issues'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.filterCleanKey,
          const Key('a21-i023-phase-filter-clean'),
        );
        expect(
          AudioI023UnderrunPhaseStrip.filterEmptyKey,
          const Key('a21-i023-phase-filter-empty'),
        );

        await tester.pumpWidget(
          _wrap(AudioI023UnderrunPhaseStrip(samples: _cleanSamples())),
        );
        await tester.pumpAndSettle();

        final materialFinder = find.ancestor(
          of: find.byKey(AudioI023UnderrunPhaseStrip.stripKey),
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.clipBehavior == Clip.antiAlias,
          ),
        );
        expect(materialFinder, findsWidgets);

        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023UnderrunPhaseStrip.statusBadgeKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023UnderrunPhaseStrip.honestyBannerKey),
          ),
          isTrue,
        );

        // Tap issues filter on clean samples -> empty state has liveRegion
        await tester.tap(
          find.byKey(AudioI023UnderrunPhaseStrip.filterIssuesKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023UnderrunPhaseStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023UnderrunPhaseStrip.filterEmptyKey),
          ),
          isTrue,
        );

        // Empty samples -> rejection banner (errorCardKey) has liveRegion
        await tester.pumpWidget(
          _wrap(const AudioI023UnderrunPhaseStrip(samples: [])),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023UnderrunPhaseStrip.errorCardKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023UnderrunPhaseStrip.errorCardKey),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'T2: 3 filter chips, reevaluate & copy buttons expose MergeSemantics + button/enabled/selected',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(AudioI023UnderrunPhaseStrip(samples: _resumeIssueSamples())),
          );
          await tester.pumpAndSettle();

          for (final key in [
            AudioI023UnderrunPhaseStrip.filterAllKey,
            AudioI023UnderrunPhaseStrip.filterIssuesKey,
            AudioI023UnderrunPhaseStrip.filterCleanKey,
            AudioI023UnderrunPhaseStrip.reevaluateButtonKey,
            AudioI023UnderrunPhaseStrip.copySummaryButtonKey,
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
                  find.byKey(AudioI023UnderrunPhaseStrip.filterAllKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023UnderrunPhaseStrip.filterIssuesKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          await tester.tap(
            find.byKey(AudioI023UnderrunPhaseStrip.filterIssuesKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023UnderrunPhaseStrip.filterIssuesKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioI023UnderrunPhaseStrip.filterAllKey),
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
        await tester.pumpWidget(
          _wrap(
            AudioI023UnderrunPhaseStrip(
              samples: _resumeIssueSamples(),
              onSummaryCopied: () => callbackCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(AudioI023UnderrunPhaseStrip.permanentHonestyLocks.length, 5);
        await tester.tap(
          find.byKey(AudioI023UnderrunPhaseStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(callbackCount, 1);
        expect(copiedClipboard, isNotNull);
        for (final lock in AudioI023UnderrunPhaseStrip.permanentHonestyLocks) {
          expect(copiedClipboard, contains(lock));
        }
        expect(
          find.byKey(AudioI023UnderrunPhaseStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioI023UnderrunPhaseStrip.copiedBadgeKey),
          ),
          isTrue,
        );

        await tester.tap(
          find.byKey(AudioI023UnderrunPhaseStrip.filterCleanKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023UnderrunPhaseStrip.copiedBadgeKey),
          findsNothing,
        );

        await tester.tap(
          find.byKey(AudioI023UnderrunPhaseStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(callbackCount, 2);
        await tester.tap(
          find.byKey(AudioI023UnderrunPhaseStrip.reevaluateButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023UnderrunPhaseStrip.copiedBadgeKey),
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
            _wrap(AudioI023UnderrunPhaseStrip(samples: _resumeIssueSamples())),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          for (final key in [
            AudioI023UnderrunPhaseStrip.reevaluateButtonKey,
            AudioI023UnderrunPhaseStrip.copySummaryButtonKey,
            AudioI023UnderrunPhaseStrip.filterAllKey,
            AudioI023UnderrunPhaseStrip.filterIssuesKey,
            AudioI023UnderrunPhaseStrip.filterCleanKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
      },
    );

    test('T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics & 5 honesty locks guard', () {
      final src = File('lib/audio_i023_underrun_phase_strip.dart')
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
