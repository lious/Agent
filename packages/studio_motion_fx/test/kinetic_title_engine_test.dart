import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void expectCode(KineticTitleErrorCode code, void Function() body) {
  expect(
    body,
    throwsA(
      isA<KineticTitleException>().having((error) => error.code, 'code', code),
    ),
  );
}

String canonicalJsonOf(Object value) {
  return switch (value) {
    TitleTransform3D() => value.toCanonicalJson(),
    TitlePhaseDurations() => value.toCanonicalJson(),
    TitleSafeAreaSpec() => value.toCanonicalJson(),
    KineticTitleTemplate() => value.toCanonicalJson(),
    KineticTitleFrameState() => value.toCanonicalJson(),
    KineticTitleUnitState() => value.toCanonicalJson(),
    KineticTitleToken() => value.toCanonicalJson(),
    _ => throw StateError('Unsupported canonical type: ${value.runtimeType}'),
  };
}

Object restoreFromJson(Object value, Object? decoded) {
  return switch (value) {
    TitleTransform3D() => TitleTransform3D.fromJson(decoded),
    TitlePhaseDurations() => TitlePhaseDurations.fromJson(decoded),
    TitleSafeAreaSpec() => TitleSafeAreaSpec.fromJson(decoded),
    KineticTitleTemplate() => KineticTitleTemplate.fromJson(decoded),
    KineticTitleFrameState() => KineticTitleFrameState.fromJson(decoded),
    KineticTitleUnitState() => KineticTitleUnitState.fromJson(decoded),
    KineticTitleToken() => KineticTitleToken.fromJson(decoded),
    _ => throw StateError('Unsupported round-trip type: ${value.runtimeType}'),
  };
}

void expectCanonicalRoundTrip(Object value) {
  final encoded = canonicalJsonOf(value);
  final restored = restoreFromJson(value, jsonDecode(encoded));
  expect(canonicalJsonOf(restored), encoded);
  expect(restored, value);
}

KineticTitleFrameState eval(
  KineticTitleTemplate template, {
  String text = 'HELLO WORLD',
  required int timeUs,
  TitleStaggerUnit? staggerUnit,
  TitleAspectRatioPreset aspectRatio = TitleAspectRatioPreset.landscape16x9,
  double? anchorX,
  double? anchorY,
  double? unitWidthPerRune,
  double? unitHeight,
}) {
  const evaluator = KineticTitleEvaluator();
  return evaluator.evaluate(
    template: template,
    text: text,
    timeUs: timeUs,
    staggerUnit: staggerUnit,
    aspectRatio: aspectRatio,
    anchorX: anchorX,
    anchorY: anchorY,
    unitWidthPerRune: unitWidthPerRune,
    unitHeight: unitHeight,
  );
}

int midEnter(KineticTitleTemplate template) =>
    template.durations.enterDurationUs ~/ 2;

int midHold(KineticTitleTemplate template) =>
    template.durations.enterDurationUs + template.durations.holdDurationUs ~/ 2;

int midExit(KineticTitleTemplate template) =>
    template.durations.exitStartUs + template.durations.exitDurationUs ~/ 2;

void main() {
  const evaluator = KineticTitleEvaluator();
  const splitter = KineticTitleTextSplitter();

  group('built-in KineticTitleTemplate presets and duration guards', () {
    test('exposes six unique ids with bilingual names', () {
      final presets = KineticTitleTemplate.builtInPresets;
      expect(presets, hasLength(6));
      expect(presets.map((preset) => preset.id).toList(), [
        'lower_third_broadcast',
        'kinetic_pop_in',
        '3d_flip_reveal',
        'typewriter_minimal',
        'neon_glitch_slam',
        'cinematic_fade_track',
      ]);
      expect({for (final preset in presets) preset.kind}.length, 6);
      expect({for (final preset in presets) preset.id}.length, 6);
      for (final preset in presets) {
        expect(preset.displayNameEn, isNotEmpty);
        expect(preset.displayNameZh, isNotEmpty);
        expect(preset.durations.enterDurationUs, greaterThanOrEqualTo(0));
        expect(preset.durations.holdDurationUs, greaterThanOrEqualTo(0));
        expect(preset.durations.exitDurationUs, greaterThanOrEqualTo(0));
        expect(preset.durations.totalDurationUs, greaterThan(0));
        expect(preset.staggerStepUs, greaterThanOrEqualTo(0));
        expect(preset.unitActiveDurationUs, greaterThan(0));
        expect(KineticTitleTemplate.byId(preset.id), preset);
        expect(KineticTitleTemplate.builtIn(preset.kind), preset);
      }
      expect(
        KineticTitleTemplate.lowerThirdBroadcast.displayNameEn,
        'Lower-Third Broadcast',
      );
      expect(
        KineticTitleTemplate.lowerThirdBroadcast.displayNameZh,
        '广播级下三分之一条',
      );
      expect(KineticTitleTemplate.kineticPopIn.displayNameEn, 'Kinetic Pop-In');
      expect(KineticTitleTemplate.flipReveal3d.displayNameEn, '3D Flip Reveal');
      expect(
        KineticTitleTemplate.typewriterMinimal.displayNameEn,
        'Typewriter Minimal',
      );
      expect(
        KineticTitleTemplate.neonGlitchSlam.displayNameEn,
        'Neon Glitch Slam',
      );
      expect(
        KineticTitleTemplate.cinematicFadeTrack.displayNameEn,
        'Cinematic Fade Track',
      );
    });

    test(
      'rejects negative phase durations, a zero total, and illegal stagger',
      () {
        expectCode(
          KineticTitleErrorCode.invalidDuration,
          () => TitlePhaseDurations(
            enterDurationUs: -1,
            holdDurationUs: 1000,
            exitDurationUs: 1000,
          ),
        );
        expectCode(
          KineticTitleErrorCode.invalidDuration,
          () => TitlePhaseDurations(
            enterDurationUs: 1000,
            holdDurationUs: -1,
            exitDurationUs: 1000,
          ),
        );
        expectCode(
          KineticTitleErrorCode.invalidDuration,
          () => TitlePhaseDurations(
            enterDurationUs: 1000,
            holdDurationUs: 1000,
            exitDurationUs: -1,
          ),
        );
        expectCode(
          KineticTitleErrorCode.invalidDuration,
          () => TitlePhaseDurations(
            enterDurationUs: 0,
            holdDurationUs: 0,
            exitDurationUs: 0,
          ),
        );
        expectCode(
          KineticTitleErrorCode.invalidStagger,
          () => KineticTitleTemplate.lowerThirdBroadcast.copyWith(
            staggerStepUs: -1,
          ),
        );
        expectCode(
          KineticTitleErrorCode.invalidStagger,
          () => KineticTitleTemplate.lowerThirdBroadcast.copyWith(
            unitActiveDurationUs: 0,
          ),
        );
        expectCode(
          KineticTitleErrorCode.invalidStagger,
          () => KineticTitleTemplate.lowerThirdBroadcast.copyWith(
            unitActiveDurationUs: -10,
          ),
        );
        expectCode(
          KineticTitleErrorCode.unknownTemplate,
          () => KineticTitleTemplate.byId('not_a_real_template'),
        );
      },
    );
  });

  group('TitleTransform3D guard-rails and JSON', () {
    test(
      'clamps out-of-range components, folds -0.0, and rejects non-finite',
      () {
        final clamped = TitleTransform3D(
          translateX: -1000,
          translateY: 1000,
          translateZ: -0.0,
          rotateXDeg: -400,
          rotateYDeg: 400,
          rotateZDeg: -0.0,
          perspectiveDepth: 1,
          scaleX: -1,
          scaleY: 50,
          opacity: 2,
          blurRadius: -4,
        );
        expect(clamped.translateX, TitleTransform3D.minTranslate);
        expect(clamped.translateY, TitleTransform3D.maxTranslate);
        expect(clamped.translateZ, 0.0);
        expect(identical(clamped.translateZ, 0.0), isTrue);
        expect(clamped.rotateXDeg, TitleTransform3D.minRotationDeg);
        expect(clamped.rotateYDeg, TitleTransform3D.maxRotationDeg);
        expect(identical(clamped.rotateZDeg, 0.0), isTrue);
        expect(clamped.perspectiveDepth, TitleTransform3D.minPerspectiveDepth);
        expect(clamped.scaleX, TitleTransform3D.minScale);
        expect(clamped.scaleY, TitleTransform3D.maxScale);
        expect(clamped.opacity, TitleTransform3D.maxOpacity);
        expect(clamped.blurRadius, TitleTransform3D.minBlurRadius);
        expect(TitleTransform3D.identity.perspectiveDepth, 1000.0);
        expect(TitleTransform3D.identity.scale, 1.0);
        expect(TitleTransform3D.identity.isUniformScale, isTrue);

        expectCode(
          KineticTitleErrorCode.invalidField,
          () => TitleTransform3D(opacity: double.nan),
        );
        expectCode(
          KineticTitleErrorCode.invalidField,
          () => TitleTransform3D(scaleX: double.infinity),
        );
        expectCode(
          KineticTitleErrorCode.invalidField,
          () => TitleTransform3D(perspectiveDepth: double.negativeInfinity),
        );
        expectCode(
          KineticTitleErrorCode.invalidTransform,
          () => TitleTransform3D.strict(opacity: 1.5),
        );
        expectCode(
          KineticTitleErrorCode.invalidTransform,
          () => TitleTransform3D.strict(perspectiveDepth: 0),
        );
        expect(
          TitleTransform3D.strict(opacity: 0.25, scaleX: 1, scaleY: 1).opacity,
          0.25,
        );
      },
    );

    test('lerps, copyWith, and canonical JSON survive a round-trip', () {
      final a = TitleTransform3D.identity;
      final b = TitleTransform3D(
        translateX: 2,
        rotateYDeg: 90,
        perspectiveDepth: 400,
        scaleX: 2,
        scaleY: 2,
        opacity: 0,
        blurRadius: 10,
      );
      final mid = a.lerp(b, 0.5);
      expect(mid.translateX, closeTo(1.0, 1e-12));
      expect(mid.rotateYDeg, closeTo(45.0, 1e-12));
      expect(mid.perspectiveDepth, closeTo(700.0, 1e-12));
      expect(mid.opacity, closeTo(0.5, 1e-12));
      expect(a.lerp(b, -1), a);
      expect(a.lerp(b, 2), b);
      expect(a.copyWith(opacity: 0.2).opacity, 0.2);
      expectCanonicalRoundTrip(a);
      expectCanonicalRoundTrip(b);
      expectCanonicalRoundTrip(mid);
    });
  });

  group('KineticTitleEvaluator template animation features', () {
    test(
      'lower-third slides up from the bottom, blurs out, then slides away',
      () {
        final template = KineticTitleTemplate.lowerThirdBroadcast;
        final before = eval(template, timeUs: -1);
        final enter = eval(template, timeUs: midEnter(template));
        final laterEnter = eval(
          template,
          timeUs: (template.durations.enterDurationUs * 3) ~/ 4,
        );
        final hold = eval(template, timeUs: midHold(template));
        final exit = eval(template, timeUs: midExit(template));
        final after = eval(template, timeUs: template.totalDurationUs + 1000);

        expect(before.phase, TitlePlaybackPhase.beforeEnter);
        expect(enter.phase, TitlePlaybackPhase.entering);
        expect(hold.phase, TitlePlaybackPhase.holding);
        expect(exit.phase, TitlePlaybackPhase.exiting);
        expect(after.phase, TitlePlaybackPhase.afterExit);

        final first = enter.units.first.transform;
        expect(first.translateY, greaterThan(0));
        expect(first.blurRadius, greaterThan(0));
        expect(first.opacity, inExclusiveRange(0.0, 1.0));
        expect(
          laterEnter.units.first.transform.translateY,
          lessThan(first.translateY),
        );
        expect(
          laterEnter.units.first.transform.blurRadius,
          lessThan(first.blurRadius),
        );
        expect(hold.units.first.transform.translateY, 0.0);
        expect(hold.units.first.transform.blurRadius, 0.0);
        expect(hold.units.first.transform.opacity, 1.0);
        expect(exit.units.first.transform.translateY, greaterThan(0));
        expect(exit.units.first.transform.opacity, lessThan(1.0));
        expect(before.units.first.visible, isFalse);
        expect(after.units.first.visible, isFalse);
        expect(after.units.first.transform.opacity, 0.0);
      },
    );

    test('kinetic pop-in overshoots scale and uses a Z displacement', () {
      final template = KineticTitleTemplate.kineticPopIn;
      final early = eval(
        template,
        timeUs: template.durations.enterDurationUs ~/ 5,
      );
      // Sample late in the first unit's enter window (not the global
      // enter mid-point, which can already be in that unit's hold).
      final overshootAt = (template.unitActiveDurationUs * 0.85).round();
      final overshoot = eval(template, timeUs: overshootAt);
      expect(overshoot.units.first.phase, TitlePlaybackPhase.entering);
      final hold = eval(template, timeUs: midHold(template));
      final exit = eval(template, timeUs: midExit(template));
      final after = eval(template, timeUs: template.totalDurationUs);

      expect(early.units.first.transform.scale, lessThan(1.0));
      expect(early.units.first.transform.translateZ, greaterThan(0));
      expect(overshoot.units.first.transform.scale, greaterThan(1.0));
      expect(hold.units.first.transform.scale, 1.0);
      expect(hold.units.first.transform.translateZ, 0.0);
      expect(exit.units.first.transform.opacity, lessThan(1.0));
      expect(after.phase, TitlePlaybackPhase.afterExit);
      expect(after.units.first.visible, isFalse);
    });

    test('3D flip reveal rotates about Y and changes perspective depth', () {
      final template = KineticTitleTemplate.flipReveal3d;
      final before = eval(template, text: 'FLIP', timeUs: -10);
      final enter = eval(template, text: 'FLIP', timeUs: midEnter(template));
      final laterEnter = eval(
        template,
        text: 'FLIP',
        timeUs: (template.durations.enterDurationUs * 4) ~/ 5,
      );
      final hold = eval(template, text: 'FLIP', timeUs: midHold(template));
      final exit = eval(template, text: 'FLIP', timeUs: midExit(template));
      final after = eval(
        template,
        text: 'FLIP',
        timeUs: template.totalDurationUs + 1,
      );

      expect(before.units.first.transform.rotateYDeg, 90.0);
      expect(
        enter.units.first.transform.rotateYDeg,
        inExclusiveRange(0.0, 90.0),
      );
      expect(enter.units.first.transform.rotateXDeg, greaterThan(0));
      expect(
        enter.units.first.transform.perspectiveDepth,
        lessThan(TitleTransform3D.defaultPerspectiveDepth),
      );
      expect(
        laterEnter.units.first.transform.rotateYDeg,
        lessThan(enter.units.first.transform.rotateYDeg),
      );
      expect(
        laterEnter.units.first.transform.perspectiveDepth,
        greaterThan(enter.units.first.transform.perspectiveDepth),
      );
      expect(hold.units.first.transform.rotateYDeg, 0.0);
      expect(
        hold.units.first.transform.perspectiveDepth,
        TitleTransform3D.defaultPerspectiveDepth,
      );
      expect(exit.units.first.transform.rotateYDeg, lessThan(0));
      expect(
        exit.units.first.transform.perspectiveDepth,
        lessThan(TitleTransform3D.defaultPerspectiveDepth),
      );
      expect(after.units.first.transform.rotateYDeg, -90.0);
      expect(after.units.first.visible, isFalse);
    });

    test(
      'typewriter reveals glyphs in steps with no blur and a clean fade',
      () {
        final template = KineticTitleTemplate.typewriterMinimal;
        const text = 'TYPE';
        // Early in the enter window the first glyph is already visible
        // (stepped) while later glyphs are still waiting.
        final entering = eval(template, text: text, timeUs: 80000);
        expect(entering.phase, TitlePlaybackPhase.entering);
        expect(entering.units, hasLength(4));
        expect(entering.units.first.visible, isTrue);
        expect(entering.units.first.transform.opacity, 1.0);
        expect(entering.units.last.visible, isFalse);
        expect(entering.units.last.transform.opacity, 0.0);
        for (final unit in entering.units) {
          expect(unit.transform.blurRadius, 0.0);
          // Enter is a hard step: opacity is either 0 or 1.
          expect(
            unit.transform.opacity == 0.0 || unit.transform.opacity == 1.0,
            isTrue,
          );
        }

        final hold = eval(template, text: text, timeUs: midHold(template));
        for (final unit in hold.units) {
          expect(unit.visible, isTrue);
          expect(unit.transform.opacity, 1.0);
          expect(unit.transform.blurRadius, 0.0);
        }

        // Sample inside the first glyph's (short) exit window, not the
        // global mid-exit, which can already be past that unit's fade.
        final exit = eval(
          template,
          text: text,
          timeUs:
              template.durations.exitStartUs +
              template.unitActiveDurationUs ~/ 2,
        );
        expect(exit.units.first.phase, TitlePlaybackPhase.exiting);
        expect(exit.units.first.transform.opacity, inExclusiveRange(0.0, 1.0));
        expect(exit.units.first.transform.blurRadius, 0.0);

        final after = eval(
          template,
          text: text,
          timeUs: template.totalDurationUs,
        );
        expect(after.units.first.visible, isFalse);
        expect(after.units.first.transform.opacity, 0.0);
        expect(after.units.first.transform.blurRadius, 0.0);
      },
    );

    test('neon glitch slams in with deterministic horizontal jitter', () {
      final template = KineticTitleTemplate.neonGlitchSlam;
      const text = 'SLAM IT';
      final early = eval(
        template,
        text: text,
        timeUs: template.durations.enterDurationUs ~/ 4,
      );
      final enter = eval(template, text: text, timeUs: midEnter(template));
      final hold = eval(template, text: text, timeUs: midHold(template));
      final exit = eval(template, text: text, timeUs: midExit(template));
      final again = eval(template, text: text, timeUs: midEnter(template));

      expect(early.units.first.transform.scale, greaterThan(1.0));
      expect(enter.units.first.transform.scale, greaterThan(1.0));
      expect(
        enter.units.first.transform.scale,
        lessThan(early.units.first.transform.scale),
      );
      final jitter = [
        for (final unit in enter.units) unit.transform.translateX,
      ];
      expect(jitter.any((dx) => dx != 0.0), isTrue);
      expect(
        enter.units.any((unit) => unit.transform.rotateZDeg != 0.0),
        isTrue,
      );
      expect(
        hold.units.any((unit) => unit.transform.translateX != 0.0),
        isTrue,
      );
      expect(exit.units.first.transform.opacity, lessThan(1.0));
      expect(again.toCanonicalJson(), enter.toCanonicalJson());
    });

    test('cinematic fade expands tracking and dissolves blur', () {
      final template = KineticTitleTemplate.cinematicFadeTrack;
      const text = 'WIDE TITLE';
      final early = eval(
        template,
        text: text,
        timeUs: template.durations.enterDurationUs ~/ 5,
      );
      final late = eval(
        template,
        text: text,
        timeUs: (template.durations.enterDurationUs * 4) ~/ 5,
      );
      final hold = eval(template, text: text, timeUs: midHold(template));
      final exit = eval(template, text: text, timeUs: midExit(template));

      expect(early.units.first.transform.opacity, inExclusiveRange(0.0, 1.0));
      expect(early.units.first.transform.blurRadius, greaterThan(0));
      expect(
        late.units.first.transform.blurRadius,
        lessThan(early.units.first.transform.blurRadius),
      );
      expect(
        late.units.first.transform.opacity,
        greaterThan(early.units.first.transform.opacity),
      );

      double span(KineticTitleFrameState frame) =>
          (frame.units.last.unclampedPositionX -
                  frame.units.first.unclampedPositionX)
              .abs();

      expect(span(late), greaterThan(span(early)));
      expect(span(hold), greaterThan(span(late) - 1e-9));
      expect(hold.units.first.transform.blurRadius, 0.0);
      expect(hold.units.first.transform.opacity, 1.0);
      expect(exit.units.first.transform.opacity, lessThan(1.0));
      expect(exit.units.first.transform.blurRadius, greaterThan(0));
      expect(span(exit), greaterThan(span(hold)));
    });
  });

  group('glyph and word stagger, mixed scripts, and emoji runes', () {
    test('adjacent units keep a monotone enter stagger in both modes', () {
      final template = KineticTitleTemplate.kineticPopIn;
      const text = 'ONE TWO THREE FOUR';
      final word = eval(
        template,
        text: text,
        timeUs: midEnter(template),
        staggerUnit: TitleStaggerUnit.word,
      );
      expect(word.staggerUnit, TitleStaggerUnit.word);
      expect(word.units.length, greaterThanOrEqualTo(4));
      for (var i = 0; i < word.units.length - 1; i++) {
        expect(
          word.units[i].enterProgress,
          greaterThanOrEqualTo(word.units[i + 1].enterProgress),
        );
      }

      final glyph = eval(
        template,
        text: text,
        timeUs: midEnter(template),
        staggerUnit: TitleStaggerUnit.glyph,
      );
      expect(glyph.staggerUnit, TitleStaggerUnit.glyph);
      expect(glyph.units.length, text.runes.length);
      for (var i = 0; i < glyph.units.length - 1; i++) {
        expect(
          glyph.units[i].enterProgress,
          greaterThanOrEqualTo(glyph.units[i + 1].enterProgress),
        );
      }
    });

    test('keeps CJK blocks, Latin words, and emoji surrogate pairs intact', () {
      const mixed = 'Hi 你好👍世界';
      final words = splitter.tokenize(mixed, TitleStaggerUnit.word);
      expect([for (final token in words) token.text], ['Hi', '你好', '👍', '世界']);
      expect(words.every((token) => !token.isWhitespace), isTrue);

      final glyphs = splitter.tokenize(mixed, TitleStaggerUnit.glyph);
      expect([for (final token in glyphs) token.text].join(), mixed);
      expect(glyphs.any((token) => token.text == '👍'), isTrue);
      expect(glyphs.where((token) => token.text == '👍'), hasLength(1));
      expect(glyphs.where((token) => token.isWhitespace), hasLength(1));
      // The emoji is a single rune (U+1F44D), never split into surrogates.
      expect(
        glyphs.firstWhere((token) => token.text == '👍').text.runes.length,
        1,
      );

      final empty = splitter.tokenize('', TitleStaggerUnit.word);
      expect(empty, isEmpty);
      final frame = evaluator.evaluate(
        template: KineticTitleTemplate.typewriterMinimal,
        text: mixed,
        timeUs: midHold(KineticTitleTemplate.typewriterMinimal),
        staggerUnit: TitleStaggerUnit.glyph,
      );
      expect(frame.units.any((unit) => unit.text == '👍'), isTrue);
      expect([for (final unit in frame.units) unit.text].join(), mixed);
    });
  });

  group('16:9 / 9:16 / 1:1 safe-area clamping', () {
    test('clamps an out-of-range anchor into each documented safe area', () {
      final template = KineticTitleTemplate.kineticPopIn;
      const text = 'SAFE';
      // Far outside every documented safe rectangle.
      const farX = 1.4;
      const farY = -0.3;

      final specs = {
        TitleAspectRatioPreset.landscape16x9: (
          minX: 0.10,
          maxX: 0.90,
          minY: 0.10,
          maxY: 0.90,
        ),
        TitleAspectRatioPreset.portrait9x16: (
          minX: 0.08,
          maxX: 0.92,
          minY: 0.12,
          maxY: 0.80,
        ),
        TitleAspectRatioPreset.square1x1: (
          minX: 0.10,
          maxX: 0.90,
          minY: 0.10,
          maxY: 0.90,
        ),
      };

      for (final entry in specs.entries) {
        final frame = eval(
          template,
          text: text,
          timeUs: midHold(template),
          aspectRatio: entry.key,
          anchorX: farX,
          anchorY: farY,
        );
        final bounds = entry.value;
        expect(frame.safeArea.minX, bounds.minX);
        expect(frame.safeArea.maxX, bounds.maxX);
        expect(frame.safeArea.minY, bounds.minY);
        expect(frame.safeArea.maxY, bounds.maxY);
        expect(frame.wasAnchorClampedToSafeArea, isTrue);
        expect(frame.wasClampedToSafeArea, isTrue);
        expect(frame.unclampedAnchorX, farX);
        expect(frame.unclampedAnchorY, farY);
        expect(
          frame.clampedAnchorX,
          inInclusiveRange(bounds.minX, bounds.maxX),
        );
        expect(
          frame.clampedAnchorY,
          inInclusiveRange(bounds.minY, bounds.maxY),
        );
        // The out-of-range anchor is pushed to the opposite corner of
        // the safe rectangle (minX / minY for a point far up and right
        // would be maxX / minY). farX=1.4 → maxX, farY=-0.3 → minY.
        expect(frame.clampedAnchorX, bounds.maxX);
        expect(frame.clampedAnchorY, bounds.minY);

        for (final unit in frame.units) {
          expect(unit.wasClampedToSafeArea, isTrue);
          final halfW = unit.boxWidth / 2.0;
          final halfH = unit.boxHeight / 2.0;
          expect(
            unit.clampedPositionX,
            inInclusiveRange(bounds.minX + halfW, bounds.maxX - halfW),
          );
          expect(
            unit.clampedPositionY,
            inInclusiveRange(bounds.minY + halfH, bounds.maxY - halfH),
          );
          expect(unit.unclampedPositionY, lessThan(bounds.minY));
        }
      }
    });

    test('a lower-third default anchor is clamped on 9:16 but not 16:9', () {
      final template = KineticTitleTemplate.lowerThirdBroadcast;
      // Default anchor Y is 0.82: inside 16:9 ([0.10, 0.90]) but below
      // the 9:16 bottom margin (maxY = 0.80). Use a short word and a
      // tiny box so only the anchor, not a wide layout, drives the
      // title-level clamp.
      final landscape = eval(
        template,
        text: 'NOW',
        timeUs: midHold(template),
        aspectRatio: TitleAspectRatioPreset.landscape16x9,
        unitWidthPerRune: 0.01,
        unitHeight: 0.01,
      );
      expect(landscape.wasAnchorClampedToSafeArea, isFalse);
      expect(landscape.anchorY, 0.82);

      final portrait = eval(
        template,
        text: 'NOW',
        timeUs: midHold(template),
        aspectRatio: TitleAspectRatioPreset.portrait9x16,
        unitWidthPerRune: 0.01,
        unitHeight: 0.01,
      );
      expect(portrait.wasAnchorClampedToSafeArea, isTrue);
      expect(portrait.clampedAnchorY, 0.80);
      expect(
        portrait.units.every((unit) => unit.clampedPositionY <= 0.80),
        isTrue,
      );
    });
  });

  group('determinism and canonical JSON round-trips', () {
    test('the same evaluation encodes identically twice, byte for byte', () {
      final template = KineticTitleTemplate.neonGlitchSlam;
      const text = 'Hi 你好👍世界';
      final a = evaluator.evaluate(
        template: template,
        text: text,
        timeUs: midEnter(template),
        staggerUnit: TitleStaggerUnit.glyph,
        aspectRatio: TitleAspectRatioPreset.portrait9x16,
        anchorX: 0.4,
        anchorY: 0.35,
      );
      final b = evaluator.evaluate(
        template: template,
        text: text,
        timeUs: midEnter(template),
        staggerUnit: TitleStaggerUnit.glyph,
        aspectRatio: TitleAspectRatioPreset.portrait9x16,
        anchorX: 0.4,
        anchorY: 0.35,
      );
      expect(a.toCanonicalJson(), b.toCanonicalJson());
      expect(a, b);
    });

    test('templates, transforms, and frames round-trip at the byte level', () {
      for (final preset in KineticTitleTemplate.builtInPresets) {
        expectCanonicalRoundTrip(preset);
        expectCanonicalRoundTrip(preset.durations);
        final frame = evaluator.evaluate(
          template: preset,
          text: 'Hi 你好👍',
          timeUs: midEnter(preset),
          aspectRatio: TitleAspectRatioPreset.square1x1,
        );
        expectCanonicalRoundTrip(frame);
        if (frame.units.isNotEmpty) {
          expectCanonicalRoundTrip(frame.units.first);
          expectCanonicalRoundTrip(frame.units.first.transform);
        }
      }
      expectCanonicalRoundTrip(
        TitleSafeAreaSpec.forAspectRatio(TitleAspectRatioPreset.portrait9x16),
      );
      expectCanonicalRoundTrip(
        splitter.tokenize('👍', TitleStaggerUnit.glyph).single,
      );

      // fromJson(jsonDecode(toCanonicalJson())) re-encodes identically
      // even after the payload has been parsed as a generic JSON tree.
      final template = KineticTitleTemplate.cinematicFadeTrack;
      final original = template.toCanonicalJson();
      final viaTree = KineticTitleTemplate.fromJson(jsonDecode(original));
      expect(viaTree.toCanonicalJson(), original);
    });
  });
}
