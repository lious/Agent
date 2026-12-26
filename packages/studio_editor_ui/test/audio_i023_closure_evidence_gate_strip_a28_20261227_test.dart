// ignore_for_file: implementation_imports

import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

I023PulseMultiRunSoakReport _buildSoakReport({
  required int runCount,
  bool includeUnderrun = false,
}) {
  final runs = <I023PulseSoakRunInput>[
    for (var i = 0; i < runCount; i++)
      I023PulseSoakRunInput(
        runId: 'run-${i + 1}',
        samples: <I023PulsePhaseSample>[
          const I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.startup,
            timestampMs: 0,
            underflowCount: 0,
            presentedFrames: 960,
          ),
          I023PulsePhaseSample(
            phase: I023PulseLifecyclePhase.resume,
            timestampMs: 1000,
            underflowCount: (includeUnderrun && i == 0) ? 1 : 0,
            presentedFrames: 48960,
          ),
        ],
      ),
  ];
  return I023PulseMultiRunSoakEvaluator.evaluate(runs);
}

bool _hasLiveRegion(WidgetTester tester, Finder finder) {
  final semanticsNode = tester.getSemantics(finder);
  if (semanticsNode.flagsCollection.isLiveRegion) {
    return true;
  }
  final ancestorLiveRegion = find.ancestor(
    of: finder,
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.liveRegion == true,
    ),
  );
  return ancestorLiveRegion.evaluate().isNotEmpty;
}

void main() {
  group('Slice A28: AudioI023ClosureEvidenceGateStrip CapCut dark a11y & honesty gate polish', () {
    testWidgets(
      'T1: all 10 existing keys compatible + liveRegion on statusBadge, honestyBanner, failClosedBlock & filterEmpty',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final passingSoak = _buildSoakReport(runCount: 5, includeUnderrun: false);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioI023ClosureEvidenceGateStrip(
                    soakReport: passingSoak,
                    releaseCandidateLabel: 'rc-a28-passing',
                    onRecheckRequested: () {},
                  ),
                ),
              ),
            ),
          );

          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.honestyBannerKey), findsOneWidget);
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.statusBadgeKey), findsOneWidget);
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.copySummaryButtonKey), findsOneWidget);
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.recheckButtonKey), findsOneWidget);
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.filterAllKey), findsOneWidget);
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.filterExternalKey), findsOneWidget);
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.filterLocalKey), findsOneWidget);

          expect(_hasLiveRegion(tester, find.byKey(AudioI023ClosureEvidenceGateStrip.statusBadgeKey)), isTrue);
          expect(_hasLiveRegion(tester, find.byKey(AudioI023ClosureEvidenceGateStrip.honestyBannerKey)), isTrue);

          // Local filter shows inline empty state with liveRegion.
          await tester.tap(find.byKey(AudioI023ClosureEvidenceGateStrip.filterLocalKey));
          await tester.pumpAndSettle();
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.filterEmptyKey), findsOneWidget);
          expect(_hasLiveRegion(tester, find.byKey(AudioI023ClosureEvidenceGateStrip.filterEmptyKey)), isTrue);

          // Fail-closed card (blank releaseCandidateLabel triggers ArgumentError) has liveRegion.
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioI023ClosureEvidenceGateStrip(
                    soakReport: passingSoak,
                    releaseCandidateLabel: '   ',
                  ),
                ),
              ),
            ),
          );
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.failClosedBlockKey), findsOneWidget);
          expect(_hasLiveRegion(tester, find.byKey(AudioI023ClosureEvidenceGateStrip.failClosedBlockKey)), isTrue);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T2: filter chips & action buttons expose MergeSemantics + button/enabled/selected semantics and disabled recheck state',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final soak = _buildSoakReport(runCount: 2, includeUnderrun: true);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioI023ClosureEvidenceGateStrip(
                    soakReport: soak,
                    releaseCandidateLabel: 'rc-a28-disabled-recheck',
                  ),
                ),
              ),
            ),
          );

          // Filter chips: all selected by default, external/local unselected.
          final allNode = tester.getSemantics(find.byKey(AudioI023ClosureEvidenceGateStrip.filterAllKey));
          final extNode = tester.getSemantics(find.byKey(AudioI023ClosureEvidenceGateStrip.filterExternalKey));
          final locNode = tester.getSemantics(find.byKey(AudioI023ClosureEvidenceGateStrip.filterLocalKey));
          expect(allNode.flagsCollection.isButton, isTrue);
          expect(allNode.flagsCollection.isSelected, Tristate.isTrue);
          expect(extNode.flagsCollection.isButton, isTrue);
          expect(extNode.flagsCollection.isSelected, Tristate.isFalse);
          expect(locNode.flagsCollection.isButton, isTrue);
          expect(locNode.flagsCollection.isSelected, Tristate.isFalse);

          // Switch to external filter and verify selection flips.
          await tester.tap(find.byKey(AudioI023ClosureEvidenceGateStrip.filterExternalKey));
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(find.byKey(AudioI023ClosureEvidenceGateStrip.filterExternalKey)).flagsCollection.isSelected,
            Tristate.isTrue,
          );
          expect(
            tester.getSemantics(find.byKey(AudioI023ClosureEvidenceGateStrip.filterAllKey)).flagsCollection.isSelected,
            Tristate.isFalse,
          );

          // Copy button enabled; recheck button present and disabled when onRecheckRequested == null.
          final copyNode = tester.getSemantics(find.byKey(AudioI023ClosureEvidenceGateStrip.copySummaryButtonKey));
          expect(copyNode.flagsCollection.isButton, isTrue);
          expect(copyNode.flagsCollection.isEnabled, Tristate.isTrue);

          final recheckFinder = find.byKey(AudioI023ClosureEvidenceGateStrip.recheckButtonKey);
          expect(recheckFinder, findsOneWidget);
          final recheckDisabledNode = tester.getSemantics(recheckFinder);
          expect(recheckDisabledNode.flagsCollection.isButton, isTrue);
          expect(recheckDisabledNode.flagsCollection.isEnabled, Tristate.isFalse);

          // With callback wired, recheck becomes enabled and fires on tap.
          var recheckCount = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioI023ClosureEvidenceGateStrip(
                    soakReport: soak,
                    releaseCandidateLabel: 'rc-a28-enabled-recheck',
                    onRecheckRequested: () => recheckCount++,
                  ),
                ),
              ),
            ),
          );
          final recheckEnabledNode = tester.getSemantics(recheckFinder);
          expect(recheckEnabledNode.flagsCollection.isButton, isTrue);
          expect(recheckEnabledNode.flagsCollection.isEnabled, Tristate.isTrue);
          await tester.tap(recheckFinder);
          await tester.pumpAndSettle();
          expect(recheckCount, 1);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock buildDeterministicClosureSummary idempotent, 8 locks, Clipboard + onSummaryCopied + copiedBadge liveRegion & auto-reset',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        String? copiedClipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedClipboardText = args['text'] as String?;
          }
          return null;
        });

        try {
          final soak = _buildSoakReport(runCount: 3, includeUnderrun: true);
          final evaluated = I023PulseClosureEvidenceGate.evaluate(
            soakReport: soak,
            releaseCandidateLabel: 'rc-a28-summary',
          );
          final summaryA = AudioI023ClosureEvidenceGateStrip.buildDeterministicClosureSummary(evaluated);
          final summaryB = AudioI023ClosureEvidenceGateStrip.buildDeterministicClosureSummary(evaluated);
          expect(summaryA, equals(summaryB));
          expect(AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks.length, 8);
          for (final lock in AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks) {
            expect(summaryA, contains(lock));
          }

          var copiedCallbackCount = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioI023ClosureEvidenceGateStrip(
                    soakReport: soak,
                    releaseCandidateLabel: 'rc-a28-summary',
                    onRecheckRequested: () {},
                    onSummaryCopied: () => copiedCallbackCount++,
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.byKey(AudioI023ClosureEvidenceGateStrip.copySummaryButtonKey));
          await tester.pumpAndSettle();
          expect(copiedCallbackCount, 1);
          expect(copiedClipboardText, equals(summaryA));
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.copiedBadgeKey), findsOneWidget);
          expect(_hasLiveRegion(tester, find.byKey(AudioI023ClosureEvidenceGateStrip.copiedBadgeKey)), isTrue);

          // Switching filter auto-resets copied badge without Timer.
          await tester.tap(find.byKey(AudioI023ClosureEvidenceGateStrip.filterExternalKey));
          await tester.pumpAndSettle();
          expect(find.byKey(AudioI023ClosureEvidenceGateStrip.copiedBadgeKey), findsNothing);
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero modal dialogs, and >=48x48dp touch targets across 1280x800, 390x844 & 844x390',
      (tester) async {
        final soak = _buildSoakReport(runCount: 2, includeUnderrun: true);
        for (final size in const <Size>[Size(1280, 800), Size(390, 844), Size(844, 390)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AudioI023ClosureEvidenceGateStrip(
                    soakReport: soak,
                    releaseCandidateLabel: 'rc-a28-viewport',
                    onRecheckRequested: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          for (final key in const <Key>[
            AudioI023ClosureEvidenceGateStrip.copySummaryButtonKey,
            AudioI023ClosureEvidenceGateStrip.recheckButtonKey,
            AudioI023ClosureEvidenceGateStrip.filterAllKey,
            AudioI023ClosureEvidenceGateStrip.filterExternalKey,
            AudioI023ClosureEvidenceGateStrip.filterLocalKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0), reason: 'width < 48 for $key at $size');
            expect(rect.height, greaterThanOrEqualTo(48.0), reason: 'height < 48 for $key at $size');
          }
        }
      },
    );

    test('T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics, liveRegion & 8 permanentHonestyLocks guard', () {
      final src = File('lib/audio_i023_closure_evidence_gate_strip.dart').readAsStringSync();
      final nonDoc = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('///'))
          .join('\n');

      for (final forbidden in const <String>[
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
        expect(nonDoc.contains(forbidden), isFalse, reason: 'Forbidden token found: $forbidden');
      }

      expect(nonDoc.contains('Clip.antiAlias'), isTrue);
      expect(nonDoc.contains('MergeSemantics'), isTrue);
      expect(nonDoc.contains('liveRegion: true'), isTrue);
      expect(AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks.length, 8);
      expect(
        AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks,
        contains('pumpPolicy == "pulse-event-poll-max2000us"'),
      );
      expect(
        AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks,
        contains('i023Closed == false'),
      );
    });
  });
}
