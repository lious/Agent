import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

List<I023PulsePhaseSample> _cleanSamples() {
  return const <I023PulsePhaseSample>[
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
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 100,
      underflowCount: 0,
      presentedFrames: 4800,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.seek,
      timestampMs: 150,
      underflowCount: 0,
      presentedFrames: 7200,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.deviceRebind,
      timestampMs: 200,
      underflowCount: 0,
      presentedFrames: 9600,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.steadyState,
      timestampMs: 250,
      underflowCount: 0,
      presentedFrames: 12000,
    ),
  ];
}

List<I023PulsePhaseSample> _issueSamples() {
  return const <I023PulsePhaseSample>[
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 0,
      underflowCount: 0,
      presentedFrames: 0,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 40,
      underflowCount: 1,
      presentedFrames: 0,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 120,
      underflowCount: 1,
      presentedFrames: 1920,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 200,
      underflowCount: 2,
      presentedFrames: 1920,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 600,
      underflowCount: 2,
      presentedFrames: 1920,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.steadyState,
      timestampMs: 700,
      underflowCount: 2,
      presentedFrames: 4800,
    ),
  ];
}

List<I023PulsePhaseSample> _forgedSamples() {
  return const <I023PulsePhaseSample>[
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 0,
      underflowCount: 0,
      presentedFrames: 0,
      clockSource: 'interpolated-fake',
    ),
  ];
}

Widget _wrapStrip({
  required List<I023PulsePhaseSample> samples,
  int maxRecoveryWindowMs = 250,
}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: AudioI023UnderrunPhaseStrip(
          samples: samples,
          maxRecoveryWindowMs: maxRecoveryWindowMs,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice A21: AudioI023UnderrunPhaseStrip responsive polish & TDD', () {
    testWidgets(
      'T1: legacy Keys, honesty banner, read-only invariant, onAccent contrast & status badge',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrapStrip(samples: _cleanSamples()));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('i023_phase_honesty_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_reevaluate_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('a21-i023-phase-status-badge')),
          findsOneWidget,
        );
        for (final phase in I023PulseLifecyclePhase.values) {
          expect(
            find.byKey(ValueKey<String>('i023_phase_bucket_${phase.name}')),
            findsOneWidget,
          );
        }

        // Strict read-only invariant: zero write toggles.
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);

        // Primary button foreground uses EditingBayTokens.onAccent.
        final ElevatedButton btn = tester.widget<ElevatedButton>(
          find.descendant(
            of: find.byKey(
              const ValueKey<String>('i023_phase_reevaluate_button'),
            ),
            matching: find.byType(ElevatedButton),
          ),
        );
        expect(
          btn.style?.foregroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.onAccent),
        );

        // Issue state still preserves status badge and all 5 buckets.
        await tester.pumpWidget(_wrapStrip(samples: _issueSamples()));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a21-i023-phase-status-badge')),
          findsOneWidget,
        );
        expect(find.textContaining('检测到未恢复卡顿或超窗'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: three-state phase filter chips (all/issues/clean) with Semantics(selected) & empty state',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrapStrip(samples: _issueSamples()));
        await tester.pumpAndSettle();

        final Finder allChip = find.byKey(const Key('a21-i023-phase-filter-all'));
        final Finder issuesChip = find.byKey(
          const Key('a21-i023-phase-filter-issues'),
        );
        final Finder cleanChip = find.byKey(
          const Key('a21-i023-phase-filter-clean'),
        );

        expect(allChip, findsOneWidget);
        expect(issuesChip, findsOneWidget);
        expect(cleanChip, findsOneWidget);
        expect(find.text('全部阶段 (5)'), findsOneWidget);
        expect(find.text('仅告警 (2)'), findsOneWidget);
        expect(find.text('仅洁净 (3)'), findsOneWidget);

        // Switch to issues: only startup & resume buckets remain visible.
        await tester.tap(issuesChip);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_startup')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_resume')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_seek')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_deviceRebind')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_steadyState')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('a21-i023-phase-filter-empty')),
          findsNothing,
        );

        // Switch to clean: only seek, deviceRebind, steadyState remain visible.
        await tester.tap(cleanChip);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_startup')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_resume')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_seek')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_deviceRebind')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('i023_phase_bucket_steadyState')),
          findsOneWidget,
        );

        // All-clean samples + issues filter => in-place empty state.
        await tester.pumpWidget(_wrapStrip(samples: _cleanSamples()));
        await tester.pumpAndSettle();
        expect(find.text('仅告警 (0)'), findsOneWidget);
        expect(find.text('仅洁净 (5)'), findsOneWidget);

        await tester.tap(issuesChip);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('a21-i023-phase-filter-empty')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic summary, copy receipt, 3-way auto-reset & Fail-Closed hiding',
      (WidgetTester tester) async {
        final report = I023PulseUnderrunPhaseClassifier.evaluate(
          _issueSamples(),
        );
        final String s1 =
            AudioI023UnderrunPhaseStrip.buildDeterministicPhaseSummary(report);
        final String s2 =
            AudioI023UnderrunPhaseStrip.buildDeterministicPhaseSummary(report);

        expect(s1, equals(s2));
        expect(s1, contains('pumpPolicy=pulse-event-poll-max2000us'));
        expect(AudioI023UnderrunPhaseStrip.permanentHonestyLocks.length, 5);
        for (final lock in AudioI023UnderrunPhaseStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }
        // Zero ISO timestamp pattern.
        expect(
          RegExp(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}').hasMatch(s1),
          isFalse,
        );

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final map = call.arguments as Map<dynamic, dynamic>;
            copiedText = map['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(_wrapStrip(samples: _issueSamples()));
        await tester.pumpAndSettle();

        final Finder copyBtn = find.byKey(
          const Key('a21-i023-phase-copy-summary'),
        );
        final Finder copiedBadge = find.byKey(
          const Key('a21-i023-phase-copied-badge'),
        );
        expect(copyBtn, findsOneWidget);
        expect(copiedBadge, findsNothing);

        // Tap copy => writes deterministic summary & shows receipt.
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedText, equals(s1));
        expect(copiedBadge, findsOneWidget);

        // Reset path 1: switching filter clears copied receipt.
        await tester.tap(find.byKey(const Key('a21-i023-phase-filter-issues')));
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Copy again, then Reset path 2: tapping reevaluate clears copied receipt.
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedBadge, findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('i023_phase_reevaluate_button')),
        );
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Copy again, then Reset path 3: didUpdateWidget clears copied receipt.
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedBadge, findsOneWidget);

        await tester.pumpWidget(_wrapStrip(samples: _cleanSamples()));
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Fail-Closed rejection hides copy button, receipt & filter bar.
        await tester.pumpWidget(_wrapStrip(samples: _forgedSamples()));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('i023_phase_rejection_banner')),
          findsOneWidget,
        );
        expect(copyBtn, findsNothing);
        expect(copiedBadge, findsNothing);
        expect(
          find.byKey(const Key('a21-i023-phase-filter-all')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final List<Size> viewports = <Size>[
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

          await tester.pumpWidget(_wrapStrip(samples: _issueSamples()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final List<Key> interactiveKeys = <Key>[
            const ValueKey<String>('i023_phase_reevaluate_button'),
            const Key('a21-i023-phase-copy-summary'),
            const Key('a21-i023-phase-filter-all'),
            const Key('a21-i023-phase-filter-issues'),
            const Key('a21-i023-phase-filter-clean'),
          ];

          for (final key in interactiveKeys) {
            final Size targetSize = tester.getSize(find.byKey(key));
            expect(
              targetSize.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48dp on $size',
            );
            expect(
              targetSize.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48dp on $size',
            );
          }
        }
      },
    );

    test('T5: static Web-safe & UI redline guard on audio_i023_underrun_phase_strip.dart', () {
      final File file = File('lib/audio_i023_underrun_phase_strip.dart');
      expect(file.existsSync(), isTrue);
      final String code = file
          .readAsLinesSync()
          .where((String line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      final List<RegExp> forbidden = <RegExp>[
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'package:studio_editor_ui/studio_editor_ui\.dart'),
        RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        RegExp(r'Color\(0x'),
        RegExp(r'showDialog'),
        RegExp(r'AlertDialog'),
        RegExp(r'showModalBottomSheet'),
        RegExp(r'DateTime\.now'),
        RegExp(r'\bTimer\b'),
      ];

      for (final pattern in forbidden) {
        expect(
          pattern.hasMatch(code),
          isFalse,
          reason: 'Forbidden pattern matched: ${pattern.pattern}',
        );
      }

      for (final lock in AudioI023UnderrunPhaseStrip.permanentHonestyLocks) {
        expect(code, contains(lock));
      }
    });
  });
}
