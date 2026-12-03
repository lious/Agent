import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/luma_wipe.dart';
import 'package:studio_editor_ui/live_preview_math.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

void main() {
  const black = LiveRgb(0, 0, 0);
  const white = LiveRgb(1, 1, 1);
  const mid = LiveRgb(0.5, 0.5, 0.5);
  const red = LiveRgb(0.8, 0.1, 0.1);

  Matcher throwsUnsupported([String? technique]) => throwsA(
    isA<StudioException>().having(
      (e) => e.code,
      'code',
      motionTechniqueUnsupported,
    ),
  );

  test('LUT strength 0 returns the source and 1 returns the mapped sample', () {
    final lut = scaledCubeLut(red: 0.5, green: 0.25, blue: 0);
    final source = const LiveRgb(0.8, 0.8, 0.8);
    final none = applyLutStrength(source, lut, 0);
    expect(none.r, closeTo(0.8, 1e-12));
    expect(none.g, closeTo(0.8, 1e-12));
    expect(none.b, closeTo(0.8, 1e-12));
    final full = applyLutStrength(source, lut, 1);
    expect(full.r, closeTo(0.4, 1e-12));
    expect(full.g, closeTo(0.2, 1e-12));
    expect(full.b, closeTo(0.0, 1e-12));
    final half = applyLutStrength(source, lut, 0.5);
    expect(half.r, closeTo(0.6, 1e-12));
    expect(half.g, closeTo(0.5, 1e-12));
    expect(half.b, closeTo(0.4, 1e-12));
  });

  test('identity LUT leaves the source unchanged at full strength', () {
    final lut = identityCubeLut();
    final mapped = applyLutStrength(red, lut, 1);
    expect(mapped.r, closeTo(red.r, 1e-12));
    expect(mapped.g, closeTo(red.g, 1e-12));
    expect(mapped.b, closeTo(red.b, 1e-12));
  });

  test('split-compare shows original on the left and filtered on the right', () {
    expect(
      splitCompareSample(
        x: 4,
        width: 10,
        original: black,
        filtered: white,
        split: 0.5,
        compareOriginal: false,
      ),
      black,
    );
    expect(
      splitCompareSample(
        x: 5,
        width: 10,
        original: black,
        filtered: white,
        split: 0.5,
        compareOriginal: false,
      ),
      white,
    );
    expect(
      splitCompareSample(
        x: 9,
        width: 10,
        original: black,
        filtered: white,
        split: 0.5,
        compareOriginal: true,
      ),
      black,
    );
  });

  test('dissolve endpoints are exact and midpoints lerp in linear RGB', () {
    expect(dissolveBlend(black, white, 0), black);
    expect(dissolveBlend(black, white, 1), white);
    final midBlend = dissolveBlend(black, white, 0.5);
    expect(midBlend.r, closeTo(0.5, 1e-12));
    expect(midBlend.g, closeTo(0.5, 1e-12));
    expect(midBlend.b, closeTo(0.5, 1e-12));
  });

  test('incomingLuma p=0 is all A and p=1 is all B, including invert', () {
    for (final invert in [false, true]) {
      expect(
        incomingLumaBlend(
          a: black,
          b: white,
          p: 0,
          softness: 0.1,
          invert: invert,
        ),
        black,
      );
      expect(
        incomingLumaBlend(
          a: black,
          b: white,
          p: 1,
          softness: 0.1,
          invert: invert,
        ),
        white,
      );
    }
  });

  test('incomingLuma invert reverses which incoming luma crosses first', () {
    const soft = 0.1;
    const p = 0.5;
    // threshold = 0.5, smoothstep(0.4, 0.6, m). White m=1 -> w=1; black m=0 -> w=0.
    final bright = incomingLumaBlend(
      a: black,
      b: white,
      p: p,
      softness: soft,
      invert: false,
    );
    final dark = incomingLumaBlend(
      a: black,
      b: const LiveRgb(0, 0, 0),
      p: p,
      softness: soft,
      invert: false,
    );
    expect(bright.r, closeTo(1, 1e-12));
    expect(dark, black);

    final brightInv = incomingLumaBlend(
      a: black,
      b: white,
      p: p,
      softness: soft,
      invert: true,
    );
    final darkInv = incomingLumaBlend(
      a: black,
      b: const LiveRgb(0, 0, 0),
      p: p,
      softness: soft,
      invert: true,
    );
    expect(brightInv, black);
    expect(darkInv, black);

    final midPlain = incomingLumaBlend(
      a: black,
      b: mid,
      p: p,
      softness: soft,
      invert: false,
    );
    expect(midPlain.r, closeTo(0.25, 1e-9));
  });

  test('incomingLuma does not silently fall back to dissolve', () {
    // At p=0.5 a white incoming leg is already fully B under s8f,
    // while dissolve would still be the midpoint.
    final luma = incomingLumaBlend(
      a: black,
      b: white,
      p: 0.5,
      softness: 0.1,
      invert: false,
    );
    final faded = dissolveBlend(black, white, 0.5);
    expect(luma.r, closeTo(1, 1e-12));
    expect(faded.r, closeTo(0.5, 1e-12));
    expect(luma.r, isNot(closeTo(faded.r, 1e-6)));
  });

  test('incomingLuma softness outside [0.001, 0.5] is refused', () {
    expect(
      () => incomingLumaBlend(
        a: black,
        b: white,
        p: 0.5,
        softness: 0,
        invert: false,
      ),
      throwsUnsupported(),
    );
    expect(
      () => incomingLumaBlend(
        a: black,
        b: white,
        p: 0.5,
        softness: 0.51,
        invert: false,
      ),
      throwsUnsupported(),
    );
    expect(lumaWipeSoftnessMin, 0.001);
    expect(lumaWipeSoftnessMax, 0.5);
  });

  test('unadmitted transition techniques are refused and never become dissolve', () {
    for (final banned in ['maskWipe', 'assetLuma', 'assetAlpha', 'wipe', 'nerf']) {
      expect(
        () => admitLiveTransitionTechnique(banned),
        throwsUnsupported(),
      );
      expect(
        () => mixAdmittedTransition(
          technique: banned,
          a: black,
          b: white,
          p: 0.5,
        ),
        throwsUnsupported(),
      );
    }
    final dissolved = mixAdmittedTransition(
      technique: 'dissolve',
      a: black,
      b: white,
      p: 0.5,
    );
    expect(dissolved.r, closeTo(0.5, 1e-12));
  });

  test('lumaWipe is accepted as the incomingLuma alias, dissolve stays dissolve', () {
    expect(
      liveTransitionKindOrThrow('incomingLuma'),
      AdmittedTransitionKind.incomingLuma,
    );
    expect(
      liveTransitionKindOrThrow('lumaWipe'),
      AdmittedTransitionKind.incomingLuma,
    );
    expect(
      liveTransitionKindOrThrow('dissolve'),
      AdmittedTransitionKind.dissolve,
    );
  });

  test('hold interpolation keeps the left key until the next key', () {
    final marks = [
      const AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.opacity,
        timeSeconds: 0,
        value: 0.25,
        interpolation: AdmittedKeyframeInterpolation.hold,
      ),
      const AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.opacity,
        timeSeconds: 1,
        value: 0.75,
        interpolation: AdmittedKeyframeInterpolation.linear,
      ),
    ];
    expect(
      interpolateAdmittedKeyframes(
        marks: marks,
        timeSeconds: 0.5,
        defaultValue: 1,
      ),
      0.25,
    );
    expect(
      interpolateAdmittedKeyframes(
        marks: marks,
        timeSeconds: 1,
        defaultValue: 1,
      ),
      0.75,
    );
  });

  test('linear interpolation lerps between admitted keys', () {
    final marks = [
      const AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.opacity,
        timeSeconds: 0,
        value: 0,
        interpolation: AdmittedKeyframeInterpolation.linear,
      ),
      const AdmittedKeyframeMark(
        channel: AdmittedKeyframeChannel.opacity,
        timeSeconds: 2,
        value: 1,
      ),
    ];
    expect(
      interpolateAdmittedKeyframes(
        marks: marks,
        timeSeconds: 1,
        defaultValue: 0.5,
      ),
      closeTo(0.5, 1e-12),
    );
    expect(
      interpolateAdmittedKeyframes(
        marks: marks,
        timeSeconds: -1,
        defaultValue: 0.5,
      ),
      0,
    );
    expect(
      interpolateAdmittedKeyframes(
        marks: marks,
        timeSeconds: 4,
        defaultValue: 0.5,
      ),
      1,
    );
    expect(
      interpolateAdmittedKeyframes(
        marks: const [],
        timeSeconds: 1,
        defaultValue: 0.42,
      ),
      0.42,
    );
  });

  test('bezier and other interpolations are refused', () {
    expect(() => admitKeyframeInterpolation('bezier'), throwsUnsupported());
    expect(() => admitKeyframeInterpolation('easeIn'), throwsUnsupported());
    admitKeyframeInterpolation('hold');
    admitKeyframeInterpolation('linear');
  });

  test('contrast ratio flags 4.5:1 and parseRgbHex reads packed sRGB', () {
    expect(contrastRatio(white, black), closeTo(21, 1e-9));
    expect(meetsContrast45(white, black), isTrue);
    expect(meetsContrast45(mid, const LiveRgb(0.4, 0.4, 0.4)), isFalse);
    final parsed = parseRgbHex('#FF8000');
    expect(parsed.r, closeTo(1, 1e-12));
    expect(parsed.g, closeTo(128 / 255, 1e-12));
    expect(parsed.b, closeTo(0, 1e-12));
    expect(() => parseRgbHex('gg'), throwsUnsupported());
  });

  test('LUT preview raster honors compare-original and the split edge', () {
    final lut = scaledCubeLut(red: 0, green: 0, blue: 0, title: 'zero');
    final compared = renderLutPreviewArgb(
      width: 8,
      height: 4,
      lut: lut,
      strength: 1,
      split: 0.5,
      compareOriginal: true,
    );
    final split = renderLutPreviewArgb(
      width: 8,
      height: 4,
      lut: lut,
      strength: 1,
      split: 0.5,
      compareOriginal: false,
    );
    for (var x = 0; x < 8; x++) {
      final original = referencePatternPixel(x, 0, 8, 4).packedArgb;
      expect(compared[x], original);
      if (x < 4) {
        expect(split[x], original);
      } else {
        expect(split[x], isNot(original));
        expect(split[x], black.packedArgb);
      }
    }
  });

  test('transition preview raster is all A at p=0 and all B at p=1', () {
    final start = renderTransitionPreviewArgb(
      technique: 'incomingLuma',
      width: 6,
      height: 4,
      p: 0,
      softness: 0.1,
      invert: true,
    );
    final end = renderTransitionPreviewArgb(
      technique: 'incomingLuma',
      width: 6,
      height: 4,
      p: 1,
      softness: 0.1,
      invert: true,
    );
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 6; x++) {
        expect(start[y * 6 + x], transitionPatternA(x, y, 6, 4).packedArgb);
        expect(end[y * 6 + x], transitionPatternB(x, y, 6, 4).packedArgb);
      }
    }
  });
}
