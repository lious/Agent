// ignore_for_file: implementation_imports

import 'dart:io';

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

void main() {
  group('Slice A17: AudioI023ClosureEvidenceGateStrip responsive polish & deterministic summary', () {
    testWidgets('T1: status badge, default all gates, external/local filter chips & empty state', (tester) async {
      final reportWithLocalAndExternal = _buildSoakReport(runCount: 2, includeUnderrun: true);
      final evaluated = I023PulseClosureEvidenceGate.evaluate(
        soakReport: reportWithLocalAndExternal,
        releaseCandidateLabel: 'rc-a17-mixed',
      );
      expect(evaluated.remainingBlockingGates.length, greaterThanOrEqualTo(2));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioI023ClosureEvidenceGateStrip(
                soakReport: reportWithLocalAndExternal,
                releaseCandidateLabel: 'rc-a17-mixed',
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(AudioI023ClosureEvidenceGateStrip.honestyBannerKey), findsOneWidget);
      expect(find.byKey(const Key('a17-i023-gate-status-badge')), findsOneWidget);
      expect(
        find.textContaining('阻断 ${evaluated.remainingBlockingGates.length} 项'),
        findsOneWidget,
      );

      // Default filter = all shows every gate.
      for (final gate in evaluated.remainingBlockingGates) {
        expect(find.text(gate), findsOneWidget);
      }

      // Switch to local Soak/trend blocking gates.
      await tester.tap(find.byKey(const Key('a17-i023-filter-local')));
      await tester.pumpAndSettle();
      expect(find.text('LINUX_NULL_SINK_SOAK_FAILED'), findsOneWidget);

      // Switch to external/physical blocking gates.
      await tester.tap(find.byKey(const Key('a17-i023-filter-external')));
      await tester.pumpAndSettle();
      expect(find.text('LINUX_NULL_SINK_SOAK_FAILED'), findsNothing);
      expect(find.byKey(AudioI023ClosureEvidenceGateStrip.honestyBannerKey), findsOneWidget);

      // When all local soak runs pass (>= 5), local filter shows inline empty state.
      final passingSoak = _buildSoakReport(runCount: 5, includeUnderrun: false);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioI023ClosureEvidenceGateStrip(
                soakReport: passingSoak,
                releaseCandidateLabel: 'rc-a17-passing',
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('a17-i023-filter-local')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('a17-i023-filter-empty')), findsOneWidget);
    });

    testWidgets('T2: deterministic closure summary copy, 8 honesty locks, and auto-reset on filter/recheck/update', (tester) async {
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<Object?, Object?>;
          copiedText = args['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final soak1 = _buildSoakReport(runCount: 3, includeUnderrun: false);
      final soak2 = _buildSoakReport(runCount: 5, includeUnderrun: false);
      final evaluated1 = I023PulseClosureEvidenceGate.evaluate(
        soakReport: soak1,
        releaseCandidateLabel: 'rc-a17-copy',
      );
      final summaryA = AudioI023ClosureEvidenceGateStrip.buildDeterministicClosureSummary(evaluated1);
      final summaryB = AudioI023ClosureEvidenceGateStrip.buildDeterministicClosureSummary(evaluated1);
      expect(summaryA, equals(summaryB));
      expect(summaryA, contains(evaluated1.evidenceSha256));
      expect(summaryA, contains('releaseCandidateLabel=rc-a17-copy'));
      expect(summaryA, contains('syncLockUntouched=true'));
      expect(summaryA, contains('sixPlatformVerified=false'));
      for (final lock in AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks) {
        expect(summaryA, contains(lock));
      }
      expect(AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks.length, equals(8));

      var recheckCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioI023ClosureEvidenceGateStrip(
                soakReport: soak1,
                releaseCandidateLabel: 'rc-a17-copy',
                onRecheckRequested: () => recheckCalls++,
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('a17-i023-copied-badge')), findsNothing);
      await tester.tap(find.byKey(const Key('a17-i023-copy-summary')));
      await tester.pumpAndSettle();
      expect(copiedText, equals(summaryA));
      expect(find.byKey(const Key('a17-i023-copied-badge')), findsOneWidget);

      // Switching filter auto-resets copied receipt.
      await tester.tap(find.byKey(const Key('a17-i023-filter-external')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('a17-i023-copied-badge')), findsNothing);

      // Copy again, then tap recheck -> auto-resets copied receipt and fires callback.
      await tester.tap(find.byKey(const Key('a17-i023-copy-summary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('a17-i023-copied-badge')), findsOneWidget);
      await tester.tap(find.byKey(AudioI023ClosureEvidenceGateStrip.recheckButtonKey));
      await tester.pumpAndSettle();
      expect(recheckCalls, equals(1));
      expect(find.byKey(const Key('a17-i023-copied-badge')), findsNothing);

      // Copy again, then parent updates soakReport -> didUpdateWidget auto-resets receipt.
      await tester.tap(find.byKey(const Key('a17-i023-copy-summary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('a17-i023-copied-badge')), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioI023ClosureEvidenceGateStrip(
                soakReport: soak2,
                releaseCandidateLabel: 'rc-a17-copy-v2',
                onRecheckRequested: () => recheckCalls++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('a17-i023-copied-badge')), findsNothing);
    });

    testWidgets('T3: fail-closed invalid input shows Fail-Closed status badge and hides copy button', (tester) async {
      final soak = _buildSoakReport(runCount: 2, includeUnderrun: false);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioI023ClosureEvidenceGateStrip(
                soakReport: soak,
                releaseCandidateLabel: '   ',
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(AudioI023ClosureEvidenceGateStrip.failClosedBlockKey), findsOneWidget);
      expect(find.byKey(const Key('a17-i023-gate-status-badge')), findsOneWidget);
      expect(find.text('Fail-Closed 拦截'), findsOneWidget);
      expect(find.byKey(const Key('a17-i023-copy-summary')), findsNothing);
    });

    testWidgets('T4: three viewports (1280x800, 390x844, 844x390) zero overflow and >=48x48dp touch targets', (tester) async {
      final soak = _buildSoakReport(runCount: 2, includeUnderrun: true);
      final viewports = <Size>[
        const Size(1280, 800),
        const Size(390, 844),
        const Size(844, 390),
      ];
      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AudioI023ClosureEvidenceGateStrip(
                  soakReport: soak,
                  releaseCandidateLabel: 'rc-a17-vp',
                  onRecheckRequested: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final key in <Key>[
          AudioI023ClosureEvidenceGateStrip.recheckButtonKey,
          const Key('a17-i023-copy-summary'),
          const Key('a17-i023-filter-all'),
          const Key('a17-i023-filter-external'),
          const Key('a17-i023-filter-local'),
        ]) {
          final boxSize = tester.getSize(find.byKey(key));
          expect(boxSize.width, greaterThanOrEqualTo(48.0), reason: 'width < 48 for $key at $size');
          expect(boxSize.height, greaterThanOrEqualTo(48.0), reason: 'height < 48 for $key at $size');
        }
      }
    });

    test('T5: static Web-safe & I-023 honesty redline guard', () {
      final src = File('lib/audio_i023_closure_evidence_gate_strip.dart').readAsStringSync();
      final codeLines = src
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in <String>[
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
        'SetAudioTrackState',
      ]) {
        expect(codeLines.contains(forbidden), isFalse, reason: 'Forbidden token found: $forbidden');
      }

      for (final lock in AudioI023ClosureEvidenceGateStrip.permanentHonestyLocks) {
        expect(src.contains(lock), isTrue, reason: 'Missing I-023 honesty lock: $lock');
      }
    });
  });
}
