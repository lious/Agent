import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

void main() {
  test('only admitted keyframe and transition techniques are accepted', () {
    for (final id in [
      'opacity',
      'transform2d',
      'gain',
      'dissolve',
      'incomingLuma',
      'lumaWipe',
    ]) {
      MotionLanguagePolicy.admitOrThrow(id);
    }
    for (final banned in [
      'maskWipe',
      'assetLuma',
      'assetAlpha',
      'colorBasic',
      'nerf',
      '3dgs',
    ]) {
      expect(
        () => MotionLanguagePolicy.admitOrThrow(banned),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            motionTechniqueUnsupported,
          ),
        ),
      );
    }
  });

  test('reduced motion zeroes chrome duration but keeps program motion', () {
    const reduced = MotionLanguagePolicy(reducedMotion: true);
    const full = MotionLanguagePolicy(reducedMotion: false);
    expect(reduced.chromeFeedbackDuration, Duration.zero);
    expect(reduced.retainProgramMotion, isTrue);
    expect(reduced.autoplay, isFalse);
    expect(reduced.flickerPreview, isFalse);
    expect(full.chromeFeedbackDuration, isNot(Duration.zero));
    expect(full.retainProgramMotion, isTrue);
  });

  test('legend pairs color with a shape and a text label', () {
    for (final channel in AdmittedKeyframeChannel.values) {
      expect(channel.label, isNotEmpty);
      expect(MotionLanguageLegend.shapeForChannel(channel), isNotEmpty);
      expect(MotionLanguageLegend.colorForChannel(channel), isNonZero);
    }
    expect(
      MotionLanguageLegend.shapeForChannel(AdmittedKeyframeChannel.opacity),
      'diamond',
    );
    expect(
      MotionLanguageLegend.shapeForChannel(AdmittedKeyframeChannel.transform2d),
      'square',
    );
    expect(
      MotionLanguageLegend.shapeForChannel(AdmittedKeyframeChannel.gain),
      'triangle',
    );
    expect(
      MotionLanguageLegend.shapeForTransition(AdmittedTransitionKind.dissolve),
      'crossfade-hatch',
    );
    expect(
      MotionLanguageLegend.shapeForTransition(
        AdmittedTransitionKind.incomingLuma,
      ),
      'threshold-bar',
    );
  });

  testWidgets('motion lane keeps marks and text under reduced motion', (
    tester,
  ) async {
    const keys = [
      AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.opacity,
        timeSeconds: 0,
        value: 0,
      ),
      AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.opacity,
        timeSeconds: 1,
        value: 1,
      ),
      AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.transform2d,
        timeSeconds: 0.5,
        value: 1,
      ),
      AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.gain,
        timeSeconds: 0.75,
        value: 0.8,
      ),
    ];
    const transitions = [
      AdmittedTransitionMark(
        kind: AdmittedTransitionKind.dissolve,
        startSeconds: 0.9,
        endSeconds: 1.2,
      ),
      AdmittedTransitionMark(
        kind: AdmittedTransitionKind.incomingLuma,
        startSeconds: 1.4,
        endSeconds: 1.8,
      ),
    ];
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: EditingBayTheme.wrap(
            child: const Scaffold(
              body: AdmittedMotionLane(
                startSeconds: 0,
                endSeconds: 2,
                keyframes: keys,
                transitions: transitions,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(AdmittedMotionLane), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.textContaining('Opacity keyframe'), findsOneWidget);
    expect(find.textContaining('Transform 2D keyframe'), findsOneWidget);
    expect(find.textContaining('Clip gain keyframe'), findsOneWidget);
    expect(find.textContaining('Dissolve'), findsOneWidget);
    expect(find.textContaining('Luma wipe (incomingLuma)'), findsOneWidget);
    expect(find.textContaining('at 0s'), findsOneWidget);
    expect(find.textContaining('at 1s'), findsOneWidget);
  });

  testWidgets('status feedback duration is zero when animations are disabled', (
    tester,
  ) async {
    late Duration duration;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              duration = MotionLanguagePolicy.of(context)
                  .chromeFeedbackDuration;
              return const EditingBayStatusFeedback(child: Text('ready'));
            },
          ),
        ),
      ),
    );
    expect(duration, Duration.zero);
    expect(find.text('ready'), findsOneWidget);
  });
}
