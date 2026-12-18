import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
// Intentional direct pure-Dart subpath import to keep Web-safety without pulling native runtime barrels.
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
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 40,
      underflowCount: 0,
      presentedFrames: 1920,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.seek,
      timestampMs: 80,
      underflowCount: 0,
      presentedFrames: 3840,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.deviceRebind,
      timestampMs: 120,
      underflowCount: 0,
      presentedFrames: 5760,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.steadyState,
      timestampMs: 160,
      underflowCount: 0,
      presentedFrames: 7680,
    ),
  ];
}

List<I023PulsePhaseSample> _stalledSamples() {
  return const <I023PulsePhaseSample>[
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.startup,
      timestampMs: 0,
      underflowCount: 0,
      presentedFrames: 0,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 50,
      underflowCount: 1,
      presentedFrames: 1920,
    ),
    I023PulsePhaseSample(
      phase: I023PulseLifecyclePhase.resume,
      timestampMs: 400,
      underflowCount: 1,
      presentedFrames: 1920,
    ),
  ];
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 960, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: renders all five lifecycle phase buckets and surfaces unrecovered stall warnings',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(AudioI023UnderrunPhaseStrip(samples: _cleanSamples())),
      );
      await tester.pumpAndSettle();

      for (final phase in I023PulseLifecyclePhase.values) {
        expect(
          find.byKey(ValueKey<String>('i023_phase_bucket_${phase.name}')),
          findsOneWidget,
        );
      }
      expect(find.textContaining('样本评估通过'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(AudioI023UnderrunPhaseStrip(samples: _stalledSamples())),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('检测到未恢复卡顿或超窗'), findsOneWidget);
    },
  );

  testWidgets(
    'T2: pins non-dismissible honesty banner, forbids switches, and fails closed on forged clockSource or physicalPresentationVerified',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(AudioI023UnderrunPhaseStrip(samples: _cleanSamples())),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('clockSource: pulse-service-noninterpolated'),
        findsOneWidget,
      );
      expect(
        find.textContaining('physicalPresentationVerified: false'),
        findsOneWidget,
      );
      expect(find.textContaining('i023Closed: false'), findsOneWidget);
      expect(
        find.textContaining('verifiedOnLinuxNullSinkOnly: true'),
        findsOneWidget,
      );
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(Checkbox), findsNothing);

      await tester.pumpWidget(
        _wrap(
          AudioI023UnderrunPhaseStrip(
            samples: const <I023PulsePhaseSample>[
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 0,
                underflowCount: 0,
                presentedFrames: 0,
                clockSource: 'forged-wall-clock',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('i023_phase_rejection_banner')),
        findsOneWidget,
      );
      expect(find.textContaining('已拒绝'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          AudioI023UnderrunPhaseStrip(
            samples: const <I023PulsePhaseSample>[
              I023PulsePhaseSample(
                phase: I023PulseLifecyclePhase.startup,
                timestampMs: 0,
                underflowCount: 0,
                presentedFrames: 0,
                physicalPresentationVerified: true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('i023_phase_rejection_banner')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T3: enforces >=48x48dp re-evaluate touch target and zero modal dialogs',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(AudioI023UnderrunPhaseStrip(samples: _cleanSamples())),
      );
      await tester.pumpAndSettle();

      final btnFinder = find.byKey(
        const ValueKey<String>('i023_phase_reevaluate_button'),
      );
      expect(btnFinder, findsOneWidget);
      final size = tester.getSize(btnFinder);
      expect(size.width, greaterThanOrEqualTo(48.0));
      expect(size.height, greaterThanOrEqualTo(48.0));

      await tester.tap(btnFinder);
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
