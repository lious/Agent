import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

Uint8List _solidRgba(int w, int h, int r, int g, int b, [int a = 255]) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

int _expectedSrgbExposure(int channel, double stops) {
  final s = channel / 255.0;
  final linear = s <= 0.04045
      ? s / 12.92
      : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  final scaled = (linear * math.pow(2.0, stops).toDouble()).clamp(0.0, 1.0);
  final outS = scaled <= 0.0031308
      ? scaled * 12.92
      : 1.055 * math.pow(scaled, 1.0 / 2.4).toDouble() - 0.055;
  return (outS * 255.0).round().clamp(0, 255);
}

void main() {
  group('ClipAdjustmentLayer (Group B #1 / D3)', () {
    test(
      'T1: disabled/missing adjustment or lift==0 is identity with zero pixel change; invalid configs throw CLIP_ADJUSTMENT_LAYER_INVALID',
      () {
        final src = _solidRgba(4, 4, 120, 80, 200, 180);

        final disabledSpec = parseClipAdjustmentLayerSpec({
          'adjustment': false,
          'lift': 1.5,
        });
        expect(disabledSpec.isIdentity, isTrue);
        expect(
          applyClipAdjustmentLayerToRgba8(
            rgba: src,
            width: 4,
            height: 4,
            spec: disabledSpec,
            localTimeSec: 0.0,
          ),
          orderedEquals(src),
        );

        final missingSpec = parseClipAdjustmentLayerSpec({'lift': 2.0});
        expect(missingSpec.isIdentity, isTrue);

        final zeroLiftSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 0.0,
        });
        expect(zeroLiftSpec.enabled, isTrue);
        expect(zeroLiftSpec.isIdentity, isTrue);
        expect(
          applyClipAdjustmentLayerToRgba8(
            rgba: src,
            width: 4,
            height: 4,
            spec: zeroLiftSpec,
            localTimeSec: 0.0,
          ),
          orderedEquals(src),
        );

        // Extraction omits disabled/missing, preserves non-bool adjustment for fail-closed parse.
        expect(
          extractClipAdjustmentLayersByClipId({
            'c1': {'adjustment': false, 'lift': 1.0},
            'c2': {'lift': 1.0},
          }),
          isNull,
        );
        final badExtracted = extractClipAdjustmentLayersByClipId({
          'c1': {'adjustment': 'yes', 'lift': 1.0},
        });
        expect(badExtracted, isNotNull);
        expect(
          () => parseClipAdjustmentLayerSpec(badExtracted!['c1']!),
          throwsA(
            isA<ClipAdjustmentLayerException>().having(
              (e) => e.code,
              'code',
              clipAdjustmentLayerInvalidCode,
            ),
          ),
        );

        // Non-finite lift
        for (final badLift in [double.nan, double.infinity, 'not-a-num']) {
          expect(
            () => parseClipAdjustmentLayerSpec({
              'adjustment': true,
              'lift': badLift,
            }),
            throwsA(
              isA<ClipAdjustmentLayerException>().having(
                (e) => e.code,
                'code',
                clipAdjustmentLayerInvalidCode,
              ),
            ),
          );
        }

        // Unknown mask shape
        expect(
          () => parseClipAdjustmentLayerSpec({
            'adjustment': true,
            'lift': 1.0,
            'mask': 'unknown_shape',
          }),
          throwsA(
            isA<ClipAdjustmentLayerException>().having(
              (e) => e.code,
              'code',
              clipAdjustmentLayerInvalidCode,
            ),
          ),
        );

        // Lift clamped to [-4.0, 4.0]
        final clampedHigh = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 10.0,
        });
        final clampedLow = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': -10.0,
        });
        expect(clampedHigh.exposureStops, 4.0);
        expect(clampedLow.exposureStops, -4.0);
      },
    );

    test(
      'T2: positive and negative exposureStops transform RGB via IEC sRGB<->linear and preserve Alpha strictly',
      () {
        final src = _solidRgba(4, 4, 100, 150, 200, 123);

        final posSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 1.0,
        });
        final posOut = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 4,
          height: 4,
          spec: posSpec,
          localTimeSec: 0.0,
        );
        expect(posOut[0], _expectedSrgbExposure(100, 1.0));
        expect(posOut[1], _expectedSrgbExposure(150, 1.0));
        expect(posOut[2], _expectedSrgbExposure(200, 1.0));
        expect(posOut[3], 123);

        final negSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': -1.0,
        });
        final negOut = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 4,
          height: 4,
          spec: negSpec,
          localTimeSec: 0.0,
        );
        expect(negOut[0], _expectedSrgbExposure(100, -1.0));
        expect(negOut[1], _expectedSrgbExposure(150, -1.0));
        expect(negOut[2], _expectedSrgbExposure(200, -1.0));
        expect(negOut[3], 123);
      },
    );

    test(
      'T3: intensityTrack keyframes modulate exposure stops across localTimeSec',
      () {
        final src = _solidRgba(2, 2, 100, 100, 100, 200);
        final track = KeyframeTrack(
          property: 'opacity',
          schema: AnimatedPropertySchema.registered('opacity'),
          keys: [
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final spec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 2.0,
          'curve': {'opacity': track.toJson()},
        });

        final at0 = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 2,
          height: 2,
          spec: spec,
          localTimeSec: 0.0,
        );
        final atHalf = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 2,
          height: 2,
          spec: spec,
          localTimeSec: 0.5,
        );
        final at1 = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 2,
          height: 2,
          spec: spec,
          localTimeSec: 1.0,
        );

        expect(at0, orderedEquals(src));
        expect(atHalf[0], _expectedSrgbExposure(100, 1.0));
        expect(atHalf[3], 200);
        expect(at1[0], _expectedSrgbExposure(100, 2.0));
        expect(at1[3], 200);
      },
    );

    test(
      'T4: ShapeMask + feather + maskInvert apply locally in canvas coords; layerOpacity 0 skips and 0.5 halves effectiveStops',
      () {
        final src = _solidRgba(8, 8, 100, 100, 100, 210);
        final maskSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 1.0,
          'mask': 'circle',
          'feather': 0.0,
          'maskInvert': false,
        });
        final masked = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 8,
          height: 8,
          spec: maskSpec,
          localTimeSec: 0.0,
        );
        // Corner (0,0) outside circle -> unchanged
        expect(masked.sublist(0, 4), [100, 100, 100, 210]);
        // Center (4,4) inside circle -> +1.0 stop
        final centerIdx = (4 * 8 + 4) * 4;
        expect(masked[centerIdx], _expectedSrgbExposure(100, 1.0));
        expect(masked[centerIdx + 3], 210);

        // Inverted mask: corner gets +1.0 stop, center stays unchanged
        final invertedSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 1.0,
          'mask': 'circle',
          'feather': 0.0,
          'maskInvert': true,
        });
        final inverted = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 8,
          height: 8,
          spec: invertedSpec,
          localTimeSec: 0.0,
        );
        expect(inverted[0], _expectedSrgbExposure(100, 1.0));
        expect(inverted.sublist(centerIdx, centerIdx + 4), [100, 100, 100, 210]);

        // Feathered mask: edge pixel receives partial exposure
        final featherSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 1.0,
          'mask': 'rectangle',
          'feather': 0.25,
          'maskInvert': false,
        });
        final feathered = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 8,
          height: 8,
          spec: featherSpec,
          localTimeSec: 0.0,
        );
        expect(feathered[centerIdx], _expectedSrgbExposure(100, 1.0));
        expect(feathered[0], lessThan(feathered[centerIdx]));

        // layerOpacity == 0.0 -> identity skip
        final fullSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'lift': 2.0,
        });
        final zeroOpacityOut = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 8,
          height: 8,
          spec: fullSpec,
          localTimeSec: 0.0,
          layerOpacity: 0.0,
        );
        expect(zeroOpacityOut, orderedEquals(src));

        // layerOpacity == 0.5 -> halves effectiveStops (2.0 * 0.5 = 1.0)
        final halfOpacityOut = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 8,
          height: 8,
          spec: fullSpec,
          localTimeSec: 0.0,
          layerOpacity: 0.5,
        );
        expect(halfOpacityOut[0], _expectedSrgbExposure(100, 1.0));
        expect(halfOpacityOut[3], 210);
      },
    );

    test(
      'T5 (Full-Grade R2 T1): blendClipAdjustmentLayerRgba8 handles opacity, intensity keyframes, shape masks, alpha preservation, and invalid lengths',
      () {
        final base = _solidRgba(8, 8, 40, 80, 120, 177);
        final target = _solidRgba(8, 8, 200, 160, 40, 33);

        // Disabled spec -> returns copy of base unchanged
        final disabledSpec = parseClipAdjustmentLayerSpec({
          'adjustment': false,
        });
        expect(
          blendClipAdjustmentLayerRgba8(
            baseRgba: base,
            targetRgba: target,
            width: 8,
            height: 8,
            spec: disabledSpec,
            localTimeSec: 0.0,
          ),
          orderedEquals(base),
        );

        // Enabled spec without mask: opacity 0.0, 0.5, 1.0
        final fullSpec = parseClipAdjustmentLayerSpec({'adjustment': true});
        expect(
          blendClipAdjustmentLayerRgba8(
            baseRgba: base,
            targetRgba: target,
            width: 8,
            height: 8,
            spec: fullSpec,
            localTimeSec: 0.0,
            layerOpacity: 0.0,
          ),
          orderedEquals(base),
        );

        final halfOut = blendClipAdjustmentLayerRgba8(
          baseRgba: base,
          targetRgba: target,
          width: 8,
          height: 8,
          spec: fullSpec,
          localTimeSec: 0.0,
          layerOpacity: 0.5,
        );
        expect(halfOut.sublist(0, 4), [120, 120, 80, 177]);

        final fullOut = blendClipAdjustmentLayerRgba8(
          baseRgba: base,
          targetRgba: target,
          width: 8,
          height: 8,
          spec: fullSpec,
          localTimeSec: 0.0,
          layerOpacity: 1.0,
        );
        expect(fullOut.sublist(0, 4), [200, 160, 40, 177]);

        // intensityTrack keyframes across localTimeSec
        final track = KeyframeTrack(
          property: 'opacity',
          schema: AnimatedPropertySchema.registered('opacity'),
          keys: [
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final animSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'curve': {'opacity': track.toJson()},
        });
        expect(
          blendClipAdjustmentLayerRgba8(
            baseRgba: base,
            targetRgba: target,
            width: 8,
            height: 8,
            spec: animSpec,
            localTimeSec: 0.0,
          ).sublist(0, 4),
          [40, 80, 120, 177],
        );
        expect(
          blendClipAdjustmentLayerRgba8(
            baseRgba: base,
            targetRgba: target,
            width: 8,
            height: 8,
            spec: animSpec,
            localTimeSec: 0.5,
          ).sublist(0, 4),
          [120, 120, 80, 177],
        );
        expect(
          blendClipAdjustmentLayerRgba8(
            baseRgba: base,
            targetRgba: target,
            width: 8,
            height: 8,
            spec: animSpec,
            localTimeSec: 1.0,
          ).sublist(0, 4),
          [200, 160, 40, 177],
        );

        // Shape masks: ellipse (circle) + rectangle + feather + maskInvert
        final centerIdx = (4 * 8 + 4) * 4;
        final ellipseSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'mask': 'ellipse',
          'feather': 0.0,
          'maskInvert': false,
        });
        final ellipseOut = blendClipAdjustmentLayerRgba8(
          baseRgba: base,
          targetRgba: target,
          width: 8,
          height: 8,
          spec: ellipseSpec,
          localTimeSec: 0.0,
        );
        expect(ellipseOut.sublist(0, 4), [40, 80, 120, 177]);
        expect(ellipseOut.sublist(centerIdx, centerIdx + 4), [200, 160, 40, 177]);

        final invRectSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'mask': 'rectangle',
          'feather': 0.0,
          'maskInvert': true,
        });
        final invRectOut = blendClipAdjustmentLayerRgba8(
          baseRgba: base,
          targetRgba: target,
          width: 8,
          height: 8,
          spec: invRectSpec,
          localTimeSec: 0.0,
        );
        expect(invRectOut.sublist(0, 4), [200, 160, 40, 177]);
        expect(invRectOut.sublist(centerIdx, centerIdx + 4), [40, 80, 120, 177]);

        final featherSpec = parseClipAdjustmentLayerSpec({
          'adjustment': true,
          'mask': 'rectangle',
          'feather': 0.25,
          'maskInvert': false,
        });
        final featherOut = blendClipAdjustmentLayerRgba8(
          baseRgba: base,
          targetRgba: target,
          width: 8,
          height: 8,
          spec: featherSpec,
          localTimeSec: 0.0,
        );
        expect(featherOut.sublist(centerIdx, centerIdx + 4), [200, 160, 40, 177]);
        expect(featherOut[0], lessThan(featherOut[centerIdx]));
        expect(featherOut[3], 177);

        // Invalid buffer lengths throw ArgumentError
        expect(
          () => blendClipAdjustmentLayerRgba8(
            baseRgba: Uint8List(4),
            targetRgba: target,
            width: 8,
            height: 8,
            spec: fullSpec,
            localTimeSec: 0.0,
          ),
          throwsArgumentError,
        );
        expect(
          () => blendClipAdjustmentLayerRgba8(
            baseRgba: base,
            targetRgba: Uint8List(4),
            width: 8,
            height: 8,
            spec: fullSpec,
            localTimeSec: 0.0,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
