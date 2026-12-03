import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void expectCode(CameraFxErrorCode code, void Function() body) {
  expect(
    body,
    throwsA(
      isA<CameraFxException>().having((error) => error.code, 'code', code),
    ),
  );
}

String canonicalJsonOf(Object value) {
  return switch (value) {
    CameraRig3DKeyframe() => value.toCanonicalJson(),
    MotionBlurShutterSpec() => value.toCanonicalJson(),
    CameraMatrixSummary() => value.toCanonicalJson(),
    CameraPathEvaluation() => value.toCanonicalJson(),
    TransitionShaderSpec() => value.toCanonicalJson(),
    CompiledTransitionUniforms() => value.toCanonicalJson(),
    _ => throw StateError('Unsupported canonical type: ${value.runtimeType}'),
  };
}

Object restoreFromJson(Object value, Object? decoded) {
  return switch (value) {
    CameraRig3DKeyframe() => CameraRig3DKeyframe.fromJson(decoded),
    MotionBlurShutterSpec() => MotionBlurShutterSpec.fromJson(decoded),
    CameraMatrixSummary() => CameraMatrixSummary.fromJson(decoded),
    CameraPathEvaluation() => CameraPathEvaluation.fromJson(decoded),
    TransitionShaderSpec() => TransitionShaderSpec.fromJson(decoded),
    CompiledTransitionUniforms() => CompiledTransitionUniforms.fromJson(
      decoded,
    ),
    _ => throw StateError('Unsupported round-trip type: ${value.runtimeType}'),
  };
}

void expectCanonicalRoundTrip(Object value) {
  final encoded = canonicalJsonOf(value);
  final restored = restoreFromJson(value, jsonDecode(encoded));
  expect(canonicalJsonOf(restored), encoded);
  expect(restored, value);
}

CameraRig3DKeyframe kf({
  required int timeMs,
  double x = 0,
  double y = 0,
  double z = 0,
  double pitchDeg = 0,
  double yawDeg = 0,
  double rollDeg = 0,
  double fovDeg = 50,
  double focusDistance = 5,
  double apertureFStop = 2.8,
  CameraInterpolationMode interpolation = CameraInterpolationMode.linear,
}) {
  return CameraRig3DKeyframe(
    timeMs: timeMs,
    x: x,
    y: y,
    z: z,
    pitchDeg: pitchDeg,
    yawDeg: yawDeg,
    rollDeg: rollDeg,
    fovDeg: fovDeg,
    focusDistance: focusDistance,
    apertureFStop: apertureFStop,
    interpolation: interpolation,
  );
}

CameraPathEvaluator pathOf(
  CameraInterpolationMode mode, {
  MotionBlurShutterSpec shutter = MotionBlurShutterSpec.cinematic,
  double fromX = 0,
  double toX = 10,
  double fromYaw = 0,
  double toYaw = 0,
  int durationMs = 1000,
}) {
  return CameraPathEvaluator(
    shutter: shutter,
    keyframes: [
      kf(timeMs: 0, x: fromX, yawDeg: fromYaw, interpolation: mode),
      kf(timeMs: durationMs, x: toX, yawDeg: toYaw, interpolation: mode),
    ],
  );
}

void expectNear(double actual, double expected, {double eps = 1e-9}) {
  expect(
    (actual - expected).abs(),
    lessThan(eps),
    reason: 'expected $expected, got $actual',
  );
}

void expectFiniteList(List<double> values, {required int length}) {
  expect(values, hasLength(length));
  for (final value in values) {
    expect(value.isFinite, isTrue);
    expect(value.isNaN, isFalse);
    if (value == 0.0) {
      expect(value, 0.0);
    }
  }
}

bool isNegativeZero(double value) => value == 0.0 && value.isNegative;

void main() {
  group('CameraRig3DKeyframe guard-rails and JSON', () {
    test('defaults, equality, copyWith, and canonical JSON round-trip', () {
      final key = CameraRig3DKeyframe(timeMs: 0);
      expect(key.timeMs, 0);
      expect(key.x, 0.0);
      expect(key.y, 0.0);
      expect(key.z, 0.0);
      expect(key.pitchDeg, 0.0);
      expect(key.yawDeg, 0.0);
      expect(key.rollDeg, 0.0);
      expect(key.fovDeg, CameraRig3DKeyframe.defaultFovDeg);
      expect(key.focusDistance, CameraRig3DKeyframe.defaultFocusDistance);
      expect(key.apertureFStop, CameraRig3DKeyframe.defaultApertureFStop);
      expect(key.interpolation, CameraInterpolationMode.easeInOut);
      expect(key, CameraRig3DKeyframe(timeMs: 0));
      expect(key.hashCode, CameraRig3DKeyframe(timeMs: 0).hashCode);

      final moved = key.copyWith(
        timeMs: 250,
        x: 1,
        interpolation: CameraInterpolationMode.linear,
      );
      expect(moved.timeMs, 250);
      expect(moved.x, 1.0);
      expect(moved.interpolation, CameraInterpolationMode.linear);
      expect(moved.fovDeg, key.fovDeg);
      expectCanonicalRoundTrip(key);
      expectCanonicalRoundTrip(moved);
      expectCanonicalRoundTrip(
        kf(
          timeMs: 40,
          x: -2.5,
          y: 3,
          z: 8,
          pitchDeg: -12,
          yawDeg: 45,
          rollDeg: 7.5,
          fovDeg: 35,
          focusDistance: 12,
          apertureFStop: 5.6,
          interpolation: CameraInterpolationMode.smoothstep,
        ),
      );
    });

    test('folds -0.0 and rejects NaN, Infinity, and illegal parameters', () {
      final folded = CameraRig3DKeyframe(
        timeMs: 0,
        x: -0.0,
        y: -0.0,
        z: -0.0,
        pitchDeg: -0.0,
        yawDeg: -0.0,
        rollDeg: -0.0,
      );
      expect(folded.x, 0.0);
      expect(isNegativeZero(folded.x), isFalse);
      expect(isNegativeZero(folded.pitchDeg), isFalse);

      expectCode(
        CameraFxErrorCode.invalidKeyframe,
        () => CameraRig3DKeyframe(timeMs: -1),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, x: double.nan),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, y: double.infinity),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, fovDeg: 0),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, fovDeg: 4.999),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, fovDeg: 170.001),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, fovDeg: double.nan),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, focusDistance: 0),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, focusDistance: -1),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, apertureFStop: 0),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, apertureFStop: 0.69),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, apertureFStop: 64.1),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraRig3DKeyframe(timeMs: 0, pitchDeg: 3600.1),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => CameraInterpolationMode.parse('ease_in_out'),
      );
    });

    test('parses stable interpolation wire keys and rejects unknown ones', () {
      expect(
        CameraInterpolationMode.parse('linear'),
        CameraInterpolationMode.linear,
      );
      expect(
        CameraInterpolationMode.parse('easeInOut'),
        CameraInterpolationMode.easeInOut,
      );
      expect(
        CameraInterpolationMode.parse('smoothstep'),
        CameraInterpolationMode.smoothstep,
      );
      for (final mode in CameraInterpolationMode.values) {
        expect(CameraInterpolationMode.parse(mode.wireKey), mode);
      }
    });
  });

  group('MotionBlurShutterSpec guard-rails and JSON', () {
    test(
      'defaults to a 180° cinematic shutter and exposes duty / exposure',
      () {
        final shutter = MotionBlurShutterSpec();
        expect(shutter, MotionBlurShutterSpec.cinematic);
        expect(shutter.shutterAngleDeg, 180.0);
        expect(shutter.sampleCount, 8);
        expect(shutter.referenceFps, 30.0);
        expect(shutter.intensityScale, 1.0);
        expect(shutter.phaseDeg, 0.0);
        expect(shutter.shutterDutyCycle, 0.5);
        expectNear(shutter.exposureSeconds, 0.5 / 30.0);
        expect(shutter.isClosed, isFalse);
        expectCanonicalRoundTrip(shutter);
        expectCanonicalRoundTrip(
          MotionBlurShutterSpec(
            shutterAngleDeg: 90,
            sampleCount: 16,
            referenceFps: 24,
            intensityScale: 1.5,
            phaseDeg: 45,
          ),
        );
      },
    );

    test('rejects illegal shutter angles, sample counts, NaN, and fps', () {
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(shutterAngleDeg: -0.01),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(shutterAngleDeg: 360.01),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(shutterAngleDeg: double.nan),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(shutterAngleDeg: double.infinity),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(sampleCount: 0),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(sampleCount: 65),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(referenceFps: 0),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(referenceFps: -24),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () => MotionBlurShutterSpec(intensityScale: -1),
      );
      final closed = MotionBlurShutterSpec(shutterAngleDeg: 0);
      expect(closed.isClosed, isTrue);
      expect(closed.shutterDutyCycle, 0.0);
      expect(closed.exposureSeconds, 0.0);
      expect(
        closed.intensityFor(
          linearSpeedUnitsPerSec: 100,
          angularSpeedDegPerSec: 180,
        ),
        0.0,
      );
    });
  });

  group('CameraPathEvaluator interpolation, velocity, and motion blur', () {
    test('rejects an empty, non-monotonic, or duplicate-timestamp path', () {
      expectCode(
        CameraFxErrorCode.invalidPath,
        () => CameraPathEvaluator(keyframes: const []),
      );
      expectCode(
        CameraFxErrorCode.invalidPath,
        () => CameraPathEvaluator(
          keyframes: [kf(timeMs: 0), kf(timeMs: 0, x: 1)],
        ),
      );
      expectCode(
        CameraFxErrorCode.invalidPath,
        () => CameraPathEvaluator(
          keyframes: [kf(timeMs: 10), kf(timeMs: 5, x: 1)],
        ),
      );
      expectCode(
        CameraFxErrorCode.invalidPath,
        () => CameraPathEvaluator(keyframes: [kf(timeMs: 0)], aspectRatio: 0),
      );
      expectCode(
        CameraFxErrorCode.invalidPath,
        () => CameraPathEvaluator(keyframes: [kf(timeMs: 0)], nearPlane: 0),
      );
      expectCode(
        CameraFxErrorCode.invalidPath,
        () => CameraPathEvaluator(
          keyframes: [kf(timeMs: 0)],
          nearPlane: 10,
          farPlane: 10,
        ),
      );
      expectCode(
        CameraFxErrorCode.invalidField,
        () =>
            CameraPathEvaluator(keyframes: [kf(timeMs: 0)])
                .evaluate(double.nan),
      );
    });

    test('linear interpolation is constant-speed and exact at anchors', () {
      final path = pathOf(CameraInterpolationMode.linear);
      final before = path.evaluate(-100);
      final first = path.evaluate(0);
      final mid = path.evaluate(500);
      final midFractional = path.evaluate(500.0);
      final last = path.evaluate(1000);
      final after = path.evaluate(1500);

      expect(before.x, 0.0);
      expect(before.linearSpeedUnitsPerSec, 0.0);
      expect(before.motionBlurIntensity, 0.0);
      expect(first.x, 0.0);
      expectNear(first.linearSpeedUnitsPerSec, 10.0);
      expectNear(first.vx, 10.0);
      expect(mid.x, 5.0);
      expectNear(mid.linearSpeedUnitsPerSec, 10.0);
      expect(midFractional.x, mid.x);
      expect(last.x, 10.0);
      expectNear(last.linearSpeedUnitsPerSec, 10.0);
      expect(after.x, 10.0);
      expect(after.linearSpeedUnitsPerSec, 0.0);
      expect(after.motionBlurIntensity, 0.0);
      expect(after.angularSpeedDegPerSec, 0.0);
    });

    test(
      'easeInOut and smoothstep have zero endpoint speed and a faster mid',
      () {
        final linear = pathOf(CameraInterpolationMode.linear);
        final ease = pathOf(CameraInterpolationMode.easeInOut);
        final smooth = pathOf(CameraInterpolationMode.smoothstep);
        final linearMidSpeed = linear.evaluate(500).linearSpeedUnitsPerSec;

        for (final path in [ease, smooth]) {
          expect(path.evaluate(0).x, 0.0);
          expect(path.evaluate(0).linearSpeedUnitsPerSec, 0.0);
          expect(path.evaluate(1000).x, 10.0);
          expect(path.evaluate(1000).linearSpeedUnitsPerSec, 0.0);
          expect(path.evaluate(-1).linearSpeedUnitsPerSec, 0.0);
          expect(path.evaluate(1001).linearSpeedUnitsPerSec, 0.0);
          final mid = path.evaluate(500);
          expect(mid.x, 5.0);
          expect(mid.linearSpeedUnitsPerSec, greaterThan(linearMidSpeed));
        }

        // Analytic midpoint derivatives: easeInOut π/2, smoothstep 1.5.
        expectNear(
          ease.evaluate(500).linearSpeedUnitsPerSec,
          10.0 * math.pi / 2.0,
        );
        expectNear(smooth.evaluate(500).linearSpeedUnitsPerSec, 15.0);
        expectNear(
          CameraInterpolationMode.easeInOut.weightDerivative(0.5),
          math.pi / 2.0,
        );
        expectNear(
          CameraInterpolationMode.smoothstep.weightDerivative(0.5),
          1.5,
        );
        expect(CameraInterpolationMode.easeInOut.weightDerivative(0), 0.0);
        expect(CameraInterpolationMode.easeInOut.weightDerivative(1), 0.0);
        expect(CameraInterpolationMode.smoothstep.weightDerivative(0), 0.0);
        expect(CameraInterpolationMode.smoothstep.weightDerivative(1), 0.0);
      },
    );

    test(
      'motion blur is 0 at shutter 0 or rest, and rises 90° → 180° → 360°',
      () {
        final moving90 = pathOf(
          CameraInterpolationMode.linear,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 90),
        );
        final moving180 = pathOf(
          CameraInterpolationMode.linear,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 180),
        );
        final moving360 = pathOf(
          CameraInterpolationMode.linear,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 360),
        );
        final closed = pathOf(
          CameraInterpolationMode.linear,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 0),
        );
        final rest = CameraPathEvaluator(
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 360),
          keyframes: [
            kf(timeMs: 0, interpolation: CameraInterpolationMode.linear),
            kf(timeMs: 1000, interpolation: CameraInterpolationMode.linear),
          ],
        );

        final i90 = moving90.evaluate(500).motionBlurIntensity;
        final i180 = moving180.evaluate(500).motionBlurIntensity;
        final i360 = moving360.evaluate(500).motionBlurIntensity;
        expect(closed.evaluate(500).motionBlurIntensity, 0.0);
        expect(closed.evaluate(0).motionBlurIntensity, 0.0);
        expect(rest.evaluate(500).linearSpeedUnitsPerSec, 0.0);
        expect(rest.evaluate(500).motionBlurIntensity, 0.0);
        expect(moving180.evaluate(-10).motionBlurIntensity, 0.0);
        expect(moving180.evaluate(2000).motionBlurIntensity, 0.0);
        expect(i90, greaterThan(0.0));
        expect(i180, greaterThan(i90));
        expect(i360, greaterThan(i180));
        expect(i360, lessThanOrEqualTo(1.0));
        // Mid-point 360° intensity must stay strictly below the clamp
        // so monotonicity is observable, not saturated.
        expect(i360, lessThan(1.0));

        final spinning = pathOf(
          CameraInterpolationMode.linear,
          toX: 0,
          toYaw: 90,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 180),
        );
        final spinMid = spinning.evaluate(500);
        expectNear(spinMid.yawDeg, 45);
        expectNear(spinMid.yawVelDegPerSec, 90);
        expect(spinMid.angularSpeedDegPerSec, greaterThan(0));
        expect(spinMid.motionBlurIntensity, greaterThan(0));
      },
    );

    test('a single keyframe path is a zero-velocity hold at every time', () {
      final path = CameraPathEvaluator(
        keyframes: [kf(timeMs: 40, x: 3, y: 1, z: -2, yawDeg: 15)],
      );
      for (final time in <num>[-10, 40, 40.5, 4000]) {
        final sample = path.evaluate(time);
        expect(sample.x, 3.0);
        expect(sample.y, 1.0);
        expect(sample.z, -2.0);
        expect(sample.yawDeg, 15.0);
        expect(sample.linearSpeedUnitsPerSec, 0.0);
        expect(sample.angularSpeedDegPerSec, 0.0);
        expect(sample.motionBlurIntensity, 0.0);
      }
    });
  });

  group('CameraMatrixSummary and CameraPathEvaluation JSON', () {
    test(
      'unit camera yields an identity view matrix and a valid projection',
      () {
        final path = CameraPathEvaluator(keyframes: [kf(timeMs: 0)]);
        final sample = path.evaluate(0);
        final matrix = sample.matrix;
        expectFiniteList(matrix.viewMatrix4x4, length: 16);
        expectFiniteList(matrix.projectionMatrix4x4, length: 16);
        for (final value in matrix.viewMatrix4x4) {
          expect(isNegativeZero(value), isFalse);
        }
        for (final value in matrix.projectionMatrix4x4) {
          expect(isNegativeZero(value), isFalse);
        }

        final identity = <double>[
          1,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          1,
        ];
        for (var i = 0; i < 16; i++) {
          expectNear(matrix.viewMatrix4x4[i], identity[i]);
        }
        expectNear(matrix.rightX, 1);
        expectNear(matrix.rightY, 0);
        expectNear(matrix.rightZ, 0);
        expectNear(matrix.upX, 0);
        expectNear(matrix.upY, 1);
        expectNear(matrix.upZ, 0);
        expectNear(matrix.forwardX, 0);
        expectNear(matrix.forwardY, 0);
        expectNear(matrix.forwardZ, -1);

        final eye = matrix.viewTransformPoint(0, 0, 0);
        expectNear(eye[0], 0);
        expectNear(eye[1], 0);
        expectNear(eye[2], 0);
        expectNear(eye[3], 1);

        final f = 1.0 / math.tan((50.0 * math.pi / 180.0) / 2.0);
        expectNear(matrix.projectionMatrix4x4[0], f / (16.0 / 9.0));
        expectNear(matrix.projectionMatrix4x4[5], f);
        expectNear(matrix.projectionMatrix4x4[11], -1);
        expect(matrix.projectionMatrix4x4[15], 0.0);
        expect(matrix.dofDispersion, closeTo(1.0 / 2.8, 1e-12));
      },
    );

    test('translated and yaw-rotated cameras have correct view transforms', () {
      final translated = CameraPathEvaluator(
        keyframes: [kf(timeMs: 0, x: 0, y: 0, z: 5)],
      ).evaluate(0).matrix;
      final atEye = translated.viewTransformPoint(0, 0, 5);
      expectNear(atEye[0], 0);
      expectNear(atEye[1], 0);
      expectNear(atEye[2], 0);
      expectNear(atEye[3], 1);
      expectNear(translated.viewMatrix4x4[14], -5);

      final yawed = CameraPathEvaluator(keyframes: [kf(timeMs: 0, yawDeg: 90)])
          .evaluate(0)
          .matrix;
      expectNear(yawed.forwardX, -1);
      expectNear(yawed.forwardY, 0);
      expectNear(yawed.forwardZ, 0);
      expectNear(yawed.upX, 0);
      expectNear(yawed.upY, 1);
      expectNear(yawed.upZ, 0);
      // Orthonormality of the basis.
      final rightLen = math.sqrt(
        yawed.rightX * yawed.rightX +
            yawed.rightY * yawed.rightY +
            yawed.rightZ * yawed.rightZ,
      );
      final upLen = math.sqrt(
        yawed.upX * yawed.upX + yawed.upY * yawed.upY + yawed.upZ * yawed.upZ,
      );
      final fwdLen = math.sqrt(
        yawed.forwardX * yawed.forwardX +
            yawed.forwardY * yawed.forwardY +
            yawed.forwardZ * yawed.forwardZ,
      );
      expectNear(rightLen, 1);
      expectNear(upLen, 1);
      expectNear(fwdLen, 1);
      expectNear(
        yawed.rightX * yawed.upX +
            yawed.rightY * yawed.upY +
            yawed.rightZ * yawed.upZ,
        0,
      );
      expectNear(
        yawed.forwardX * yawed.upX +
            yawed.forwardY * yawed.upY +
            yawed.forwardZ * yawed.upZ,
        0,
      );

      final pitched = CameraPathEvaluator(
        keyframes: [kf(timeMs: 0, pitchDeg: 90)],
      ).evaluate(0).matrix;
      expectNear(pitched.forwardX, 0);
      expectNear(pitched.forwardY, 1);
      expectNear(pitched.forwardZ, 0);
    });

    test('CameraPathEvaluation canonical JSON is byte-level stable', () {
      final path = CameraPathEvaluator(
        shutter: MotionBlurShutterSpec(
          shutterAngleDeg: 180,
          sampleCount: 8,
          referenceFps: 24,
        ),
        aspectRatio: 16 / 9,
        keyframes: [
          kf(timeMs: 0, x: 0, interpolation: CameraInterpolationMode.easeInOut),
          kf(
            timeMs: 1000,
            x: 4,
            y: 1,
            yawDeg: 30,
            fovDeg: 40,
            interpolation: CameraInterpolationMode.easeInOut,
          ),
        ],
      );
      final sample = path.evaluate(250);
      expect(sample.interpolation, CameraInterpolationMode.easeInOut);
      expectFiniteList(sample.matrix.viewMatrix4x4, length: 16);
      expectFiniteList(sample.matrix.projectionMatrix4x4, length: 16);
      expectCanonicalRoundTrip(sample);
      expectCanonicalRoundTrip(sample.matrix);
      expectCanonicalRoundTrip(sample.shutter);

      // Re-encoding the same snapshot must be an exact string match.
      final encoded = sample.toCanonicalJson();
      final again = CameraPathEvaluation.fromJson(jsonDecode(encoded))
          .toCanonicalJson();
      expect(again, encoded);
    });
  });

  group('TransitionShaderSpec presets and compiled uniforms', () {
    const progressSamples = [0.0, 0.25, 0.5, 0.75, 1.0];

    test('exposes six unique ids with bilingual names', () {
      final presets = TransitionShaderSpec.builtInPresets;
      expect(presets, hasLength(6));
      expect(presets.map((preset) => preset.id).toList(), [
        'whip_pan_blur',
        'zoom_burst_punch',
        'film_burn_leak',
        'glitch_rgb_split',
        'directional_wipe_soft',
        'cross_dissolve_filmic',
      ]);
      expect({for (final preset in presets) preset.kind}.length, 6);
      expect({for (final preset in presets) preset.id}.length, 6);
      expect({for (final preset in presets) preset.shaderKey}.length, 6);
      for (final preset in presets) {
        expect(preset.nameEn, isNotEmpty);
        expect(preset.nameZh, isNotEmpty);
        expect(preset.descriptionEn, isNotEmpty);
        expect(preset.descriptionZh, isNotEmpty);
        expect(preset.shaderKey, 'studio_motion_fx.transition.${preset.id}');
        expect(TransitionShaderSpec.byId(preset.id), preset);
        expect(TransitionShaderSpec.forKind(preset.kind), preset);
        expectCanonicalRoundTrip(preset);
      }
      expect(TransitionShaderSpec.whipPanBlur.nameEn, 'Whip Pan Blur');
      expect(TransitionShaderSpec.whipPanBlur.nameZh, '甩镜模糊');
      expect(TransitionShaderSpec.zoomBurstPunch.nameEn, 'Zoom Burst Punch');
      expect(TransitionShaderSpec.zoomBurstPunch.nameZh, '变焦冲击');
      expect(TransitionShaderSpec.filmBurnLeak.nameEn, 'Film Burn Leak');
      expect(TransitionShaderSpec.filmBurnLeak.nameZh, '胶片漏光灼烧');
      expect(TransitionShaderSpec.glitchRgbSplit.nameEn, 'Glitch RGB Split');
      expect(TransitionShaderSpec.glitchRgbSplit.nameZh, '故障 RGB 分离');
      expect(
        TransitionShaderSpec.directionalWipeSoft.nameEn,
        'Directional Wipe Soft',
      );
      expect(TransitionShaderSpec.directionalWipeSoft.nameZh, '柔和方向擦除');
      expect(
        TransitionShaderSpec.crossDissolveFilmic.nameEn,
        'Cross Dissolve Filmic',
      );
      expect(TransitionShaderSpec.crossDissolveFilmic.nameZh, '电影感叠化');
      expectCode(
        CameraFxErrorCode.unknownPreset,
        () => TransitionShaderSpec.byId('not_a_real_preset'),
      );
    });

    test('compiles characteristic uniforms at 0 / 0.25 / 0.5 / 0.75 / 1', () {
      for (final preset in TransitionShaderSpec.builtInPresets) {
        CompiledTransitionUniforms? mid;
        CompiledTransitionUniforms? previous;
        for (final progress in progressSamples) {
          final compiled = preset.compile(progress: progress);
          expect(compiled.presetId, preset.id);
          expect(compiled.shaderKey, preset.shaderKey);
          expect(compiled.progress, progress);
          expect(compiled.motionBlurWeight, inInclusiveRange(0.0, 1.0));
          expect(
            compiled.uniforms['u_motion_blur_weight'],
            compiled.motionBlurWeight,
          );
          expect(compiled.uniforms['u_progress'], progress);
          expect(compiled.uniforms.containsKey('u_mix'), isTrue);
          expect(compiled.uniforms.containsKey('u_blur_strength'), isTrue);
          expect(compiled.uniforms.containsKey('u_zoom_scale'), isTrue);
          expect(compiled.uniforms.containsKey('u_rgb_offset'), isTrue);
          expect(compiled.uniforms.containsKey('u_burn_intensity'), isTrue);
          expect(compiled.uniforms.containsKey('u_wipe_angle_deg'), isTrue);
          expect(compiled.uniforms.containsKey('u_feather'), isTrue);
          for (final value in compiled.uniforms.values) {
            expect(value.isFinite, isTrue);
            expect(value.isNaN, isFalse);
            expect(isNegativeZero(value), isFalse);
          }
          if (progress == 0.0 || progress == 1.0) {
            expect(compiled.motionBlurWeight, 0.0);
          }
          if (progress == 0.5) {
            mid = compiled;
          }
          if (previous != null &&
              previous.progress < 0.5 &&
              progress <= 0.5 &&
              preset.kind != TransitionShaderPresetKind.crossDissolveFilmic) {
            expect(
              compiled.motionBlurWeight,
              greaterThanOrEqualTo(previous.motionBlurWeight),
            );
          }
          previous = compiled;
          expectCanonicalRoundTrip(compiled);
        }

        expect(mid, isNotNull);
        switch (preset.kind) {
          case TransitionShaderPresetKind.whipPanBlur:
            expect(mid!.motionBlurWeight, closeTo(0.8, 1e-12));
            expect(mid.uniforms['u_blur_strength'], closeTo(1.0, 1e-12));
            expect(mid.uniforms['u_wipe_angle_deg'], 0.0);
          case TransitionShaderPresetKind.zoomBurstPunch:
            expect(mid!.motionBlurWeight, closeTo(0.75 * 0.95, 1e-12));
            expect(mid.uniforms['u_zoom_scale'], greaterThan(1.0));
            expect(mid.uniforms['u_blur_strength']!, greaterThan(0.0));
            expect(preset.compile(progress: 0).uniforms['u_zoom_scale'], 1.0);
            expect(preset.compile(progress: 1).uniforms['u_zoom_scale'], 1.0);
          case TransitionShaderPresetKind.filmBurnLeak:
            expect(mid!.uniforms['u_burn_intensity']!, greaterThan(0.0));
            expect(
              preset.compile(progress: 0).uniforms['u_burn_intensity'],
              0.0,
            );
            expect(
              preset.compile(progress: 1).uniforms['u_burn_intensity'],
              0.0,
            );
          case TransitionShaderPresetKind.glitchRgbSplit:
            expect(mid!.uniforms['u_rgb_offset']!, greaterThan(0.0));
            expect(preset.compile(progress: 0).uniforms['u_rgb_offset'], 0.0);
            expect(preset.compile(progress: 1).uniforms['u_rgb_offset'], 0.0);
          case TransitionShaderPresetKind.directionalWipeSoft:
            expect(mid!.uniforms['u_feather']!, greaterThan(0.0));
            expect(mid.uniforms['u_wipe_angle_deg'], 0.0);
            expect(mid.uniforms['u_mix'], 0.5);
          case TransitionShaderPresetKind.crossDissolveFilmic:
            expect(mid!.motionBlurWeight, 0.0);
            expect(mid.uniforms['u_mix'], closeTo(0.5, 1e-12));
            expect(preset.compile(progress: 0).uniforms['u_mix'], 0.0);
            expect(preset.compile(progress: 1).uniforms['u_mix'], 1.0);
            // Filmic mix is an S-curve: below the line early, above late.
            final early = preset.compile(progress: 0.25).uniforms['u_mix']!;
            final late = preset.compile(progress: 0.75).uniforms['u_mix']!;
            expect(early, lessThan(0.25));
            expect(late, greaterThan(0.75));
        }
      }

      final whipMid = TransitionShaderSpec.whipPanBlur
          .compile(progress: 0.5)
          .motionBlurWeight;
      final zoomMid = TransitionShaderSpec.zoomBurstPunch
          .compile(progress: 0.5)
          .motionBlurWeight;
      final dissolveMid = TransitionShaderSpec.crossDissolveFilmic
          .compile(progress: 0.5)
          .motionBlurWeight;
      expect(whipMid, greaterThan(0.5));
      expect(zoomMid, greaterThan(0.5));
      expect(dissolveMid, 0.0);
      expect(whipMid, greaterThan(dissolveMid));
      expect(zoomMid, greaterThan(dissolveMid));
    });

    test(
      'clamps out-of-range progress and modulates blur with shutter angle',
      () {
        final whip = TransitionShaderSpec.whipPanBlur;
        expect(whip.compile(progress: -1).progress, 0.0);
        expect(whip.compile(progress: -1).motionBlurWeight, 0.0);
        expect(whip.compile(progress: 2).progress, 1.0);
        expect(whip.compile(progress: 2).motionBlurWeight, 0.0);

        final closed = whip.compile(
          progress: 0.5,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 0),
        );
        final half = whip.compile(
          progress: 0.5,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 90),
        );
        final full = whip.compile(
          progress: 0.5,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 180),
        );
        final open = whip.compile(
          progress: 0.5,
          shutter: MotionBlurShutterSpec(shutterAngleDeg: 360),
        );
        expect(closed.motionBlurWeight, 0.0);
        expect(half.motionBlurWeight, greaterThan(0.0));
        expect(full.motionBlurWeight, greaterThan(half.motionBlurWeight));
        expect(open.motionBlurWeight, greaterThan(full.motionBlurWeight));
        expect(open.motionBlurWeight, lessThanOrEqualTo(1.0));

        // Cross-dissolve stays at zero even with a fully open shutter.
        expect(
          TransitionShaderSpec.crossDissolveFilmic
              .compile(
                progress: 0.5,
                shutter: MotionBlurShutterSpec(shutterAngleDeg: 360),
              )
              .motionBlurWeight,
          0.0,
        );

        final overridden = whip.copyWith(wipeAngleDeg: 90, blurScale: 2);
        final compiled = overridden.compile(progress: 0.5);
        expect(compiled.uniforms['u_wipe_angle_deg'], 90.0);
        expect(compiled.uniforms['u_blur_strength'], closeTo(2.0, 1e-12));
        expectCanonicalRoundTrip(overridden);
      },
    );

    test('CompiledTransitionUniforms canonical JSON is byte-level stable', () {
      for (final preset in TransitionShaderSpec.builtInPresets) {
        final compiled = preset.compile(progress: 0.5);
        final encoded = compiled.toCanonicalJson();
        final restored = CompiledTransitionUniforms.fromJson(
          jsonDecode(encoded),
        );
        expect(restored.toCanonicalJson(), encoded);
        expect(restored, compiled);
      }
    });
  });
}
