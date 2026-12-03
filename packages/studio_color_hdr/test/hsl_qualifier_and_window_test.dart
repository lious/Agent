import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void expectRgb(Rgb actual, Rgb expected, {double eps = 1e-12}) {
  expect(actual.r, closeTo(expected.r, eps), reason: 'R');
  expect(actual.g, closeTo(expected.g, eps), reason: 'G');
  expect(actual.b, closeTo(expected.b, eps), reason: 'B');
}

HslQualifierSpec hueOnly({
  required double center,
  required double width,
  double softness = 0,
  double cleanBlack = 0,
  double cleanWhite = 1,
  bool invert = false,
}) => HslQualifierSpec(
  hueCenterDeg: center,
  hueWidthDeg: width,
  hueSoftnessDeg: softness,
  satEnabled: false,
  lumaEnabled: false,
  cleanBlack: cleanBlack,
  cleanWhite: cleanWhite,
  invert: invert,
);

void main() {
  group('HslQualifierSpec hue wrap and soft gates', () {
    test(
      'center 5° width 30° includes 355° and 15° across the red boundary',
      () {
        final spec = hueOnly(center: 5, width: 30);
        expect(spec.hueCenterDeg, closeTo(5, 1e-12));
        expect(spec.evaluateHsl(5, 1, 0.5), closeTo(1, 1e-12));
        expect(spec.evaluateHsl(355, 1, 0.5), closeTo(1, 1e-12));
        expect(spec.evaluateHsl(15, 1, 0.5), closeTo(1, 1e-12));
        // Hard edges sit at center ± width/2, i.e. 350° and 20°.
        expect(spec.evaluateHsl(350, 1, 0.5), closeTo(1, 1e-12));
        expect(spec.evaluateHsl(20, 1, 0.5), closeTo(1, 1e-12));
        expect(spec.evaluateHsl(21, 1, 0.5), closeTo(0, 1e-12));
        expect(spec.evaluateHsl(349, 1, 0.5), closeTo(0, 1e-12));
        // Pure red is hue 0°, 5° from the center, so it is inside.
        expect(spec.evaluateRgb(1, 0, 0), closeTo(1, 1e-12));
        expect(spec.evaluateRgb(0, 1, 0), closeTo(0, 1e-12));
        expect(spec.evaluateRgb(0, 0, 1), closeTo(0, 1e-12));
      },
    );

    test('negative hue centers wrap into [0, 360)', () {
      final spec = hueOnly(center: -10, width: 20);
      expect(spec.hueCenterDeg, closeTo(350, 1e-12));
      expect(spec.evaluateHsl(350, 1, 0.5), closeTo(1, 1e-12));
      expect(spec.evaluateHsl(0, 1, 0.5), closeTo(1, 1e-12));
      expect(spec.evaluateHsl(10, 1, 0.5), closeTo(0, 1e-12));
    });

    test('full 360° hue width selects every hue', () {
      final spec = hueOnly(center: 17, width: 360);
      for (final hue in [0.0, 17.0, 180.0, 359.9]) {
        expect(spec.evaluateHsl(hue, 1, 0.5), closeTo(1, 1e-12));
      }
    });

    test('hue softness is a monotone linear falloff past the hard edge', () {
      final spec = hueOnly(center: 5, width: 30, softness: 10);
      final samples = <double, double>{
        20: 1.0, // hard edge
        22: 0.8,
        25: 0.5,
        28: 0.2,
        30: 0.0, // hard edge + softness
        40: 0.0,
      };
      var previous = 1.1;
      for (final entry in samples.entries) {
        final alpha = spec.evaluateHsl(entry.key, 1, 0.5);
        expect(alpha, closeTo(entry.value, 1e-12), reason: 'hue ${entry.key}');
        expect(alpha, lessThanOrEqualTo(previous + 1e-15));
        previous = alpha;
      }
      // Symmetric falloff across the 0° boundary: 350° is the other
      // hard edge, 340° is fully outside.
      expect(spec.evaluateHsl(350, 1, 0.5), closeTo(1, 1e-12));
      expect(spec.evaluateHsl(345, 1, 0.5), closeTo(0.5, 1e-12));
      expect(spec.evaluateHsl(340, 1, 0.5), closeTo(0, 1e-12));
    });
  });

  group('HslQualifierSpec saturation, luma, clean and invert', () {
    test('saturation and luma gates isolate a key independently of hue', () {
      final sat = HslQualifierSpec(
        hueEnabled: false,
        satCenter: 1,
        satWidth: 0.4,
        satSoftness: 0,
        lumaEnabled: false,
      );
      expect(sat.evaluateRgb(1, 0, 0), closeTo(1, 1e-12));
      expect(sat.evaluateRgb(0.5, 0.5, 0.5), closeTo(0, 1e-12));
      expect(sat.evaluateHsl(0, 1, 0.5), closeTo(1, 1e-12));
      expect(sat.evaluateHsl(0, 0.7, 0.5), closeTo(0, 1e-12));

      final luma = HslQualifierSpec(
        hueEnabled: false,
        satEnabled: false,
        lumaCenter: 0.5,
        lumaWidth: 0.2,
      );
      expect(luma.evaluateHsl(0, 0, 0.5), closeTo(1, 1e-12));
      expect(luma.evaluateHsl(0, 0, 0.4), closeTo(1, 1e-12));
      expect(luma.evaluateHsl(0, 0, 0.39), closeTo(0, 1e-12));
      expect(luma.evaluateHsl(0, 0, 0.0), closeTo(0, 1e-12));
      expect(luma.evaluateHsl(0, 0, 1.0), closeTo(0, 1e-12));
    });

    test(
      'three enabled channels multiply so any closed gate zeros the mask',
      () {
        final spec = HslQualifierSpec(
          hueCenterDeg: 0,
          hueWidthDeg: 40,
          satCenter: 1,
          satWidth: 0.5,
          lumaCenter: 0.5,
          lumaWidth: 0.5,
        );
        // Pure red: hue 0, sat 1, lightness 0.5 — all inside.
        expect(spec.evaluateRgb(1, 0, 0), closeTo(1, 1e-12));
        // Green fails the hue gate.
        expect(spec.evaluateRgb(0, 1, 0), closeTo(0, 1e-12));
        // Mid gray fails the saturation gate.
        expect(spec.evaluateRgb(0.5, 0.5, 0.5), closeTo(0, 1e-12));
      },
    );

    test('cleanBlack / cleanWhite remap and crop residual matte noise', () {
      // Soft luma gate so raw alphas land at known values.
      final raw = HslQualifierSpec(
        hueEnabled: false,
        satEnabled: false,
        lumaCenter: 0.5,
        lumaWidth: 0,
        lumaSoftness: 0.5,
      );
      expect(raw.evaluateHsl(0, 0, 0.5), closeTo(1, 1e-12));
      expect(raw.evaluateHsl(0, 0, 0.25), closeTo(0.5, 1e-12));
      expect(raw.evaluateHsl(0, 0, 0.15), closeTo(0.3, 1e-12));
      expect(raw.evaluateHsl(0, 0, 0.0), closeTo(0, 1e-12));

      final cleaned = HslQualifierSpec(
        hueEnabled: false,
        satEnabled: false,
        lumaCenter: 0.5,
        lumaWidth: 0,
        lumaSoftness: 0.5,
        cleanBlack: 0.25,
        cleanWhite: 0.75,
      );
      // raw(l=0.075)=0.15 and raw(l=0.125)=0.25 collapse to 0;
      // raw(l=0.25)=0.5 remaps to (0.5-0.25)/(0.75-0.25)=0.5;
      // raw(l=0.375)=0.75 and raw(l=0.5)=1 lift to 1.
      expect(cleaned.evaluateHsl(0, 0, 0.075), closeTo(0, 1e-12));
      expect(cleaned.evaluateHsl(0, 0, 0.125), closeTo(0, 1e-12));
      expect(cleaned.evaluateHsl(0, 0, 0.25), closeTo(0.5, 1e-12));
      expect(cleaned.evaluateHsl(0, 0, 0.375), closeTo(1, 1e-12));
      expect(cleaned.evaluateHsl(0, 0, 0.5), closeTo(1, 1e-12));
    });

    test('invert flips the finished mask after cleanup', () {
      final spec = hueOnly(center: 0, width: 40, invert: true);
      expect(spec.evaluateRgb(1, 0, 0), closeTo(0, 1e-12));
      expect(spec.evaluateRgb(0, 1, 0), closeTo(1, 1e-12));
    });

    test('evaluateRgb clamps out-of-range channels into [0, 1]', () {
      final spec = hueOnly(center: 0, width: 20);
      expect(
        spec.evaluateRgb(1.8, -0.4, 0),
        closeTo(spec.evaluateRgb(1, 0, 0), 1e-12),
      );
    });
  });

  group('HslQualifierSpec validation and JSON', () {
    test(
      'rejects NaN, Inf, negative widths/softness and inverted clean range',
      () {
        expect(
          () => HslQualifierSpec(hueCenterDeg: double.nan),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(hueWidthDeg: double.infinity),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(hueWidthDeg: -1),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(hueWidthDeg: 361),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(hueSoftnessDeg: -0.1),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(satCenter: 1.2),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(satWidth: -0.01),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(satSoftness: -1),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(lumaCenter: -0.1),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(lumaSoftness: -1),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(cleanBlack: 0.6, cleanWhite: 0.6),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(cleanBlack: 0.8, cleanWhite: 0.2),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(cleanBlack: 1, cleanWhite: 1),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => HslQualifierSpec(cleanBlack: 0, cleanWhite: 0),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () => hueOnly(center: 0, width: 20).evaluateHsl(double.nan, 1, 0.5),
          throwsCode(hslQualifierInvalid),
        );
        expect(
          () =>
              hueOnly(center: 0, width: 20).evaluateRgb(double.infinity, 0, 0),
          throwsCode(hslQualifierInvalid),
        );
      },
    );

    test('normalized JSON round-trips and preserves evaluation', () {
      final spec = HslQualifierSpec(
        hueCenterDeg: 365, // wraps to 5
        hueWidthDeg: 30,
        hueSoftnessDeg: 8,
        satCenter: 0.7,
        satWidth: 0.4,
        satSoftness: 0.05,
        lumaCenter: 0.4,
        lumaWidth: 0.3,
        lumaSoftness: 0.1,
        lumaEnabled: true,
        cleanBlack: 0.05,
        cleanWhite: 0.95,
        invert: false,
      );
      final decoded = HslQualifierSpec.fromJson(spec.toJson());
      expect(decoded, equals(spec));
      expect(decoded.hueCenterDeg, closeTo(5, 1e-12));
      expect(decoded.toJson(), equals(spec.toJson()));
      expect(
        decoded.evaluateHsl(5, 0.7, 0.4),
        closeTo(spec.evaluateHsl(5, 0.7, 0.4), 1e-12),
      );
      expect(
        () => HslQualifierSpec.fromJson(const {'hueCenterDeg': true}),
        throwsCode(hslQualifierInvalid),
      );
    });
  });

  group('PowerWindowSpec circle', () {
    test('center is 1, hard radius is inclusive, outside is 0', () {
      final window = PowerWindowSpec.circle(
        centerX: 0.5,
        centerY: 0.5,
        radius: 0.2,
      );
      expect(window.evaluatePoint(0.5, 0.5), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.7, 0.5), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.5, 0.7), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.71, 0.5), closeTo(0, 1e-12));
      expect(window.evaluatePoint(0.0, 0.0), closeTo(0, 1e-12));
    });

    test('aspect ratio widens the ellipse along local X', () {
      final window = PowerWindowSpec.circle(
        centerX: 0.5,
        centerY: 0.5,
        radius: 0.2,
        aspectRatio: 2,
      );
      // Horizontal radius becomes 0.4; vertical radius stays 0.2.
      expect(window.evaluatePoint(0.9, 0.5), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.91, 0.5), closeTo(0, 1e-12));
      expect(window.evaluatePoint(0.5, 0.7), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.5, 0.71), closeTo(0, 1e-12));
    });

    test('rotation 90° swaps the long axis of an aspect-stretched ellipse', () {
      final window = PowerWindowSpec.circle(
        centerX: 0.5,
        centerY: 0.5,
        radius: 0.2,
        aspectRatio: 2,
        rotationDeg: 90,
        feather: 0,
      );
      // After a 90° rotation the 0.4 extent is vertical.
      expect(window.evaluatePoint(0.5, 0.9), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.5, 0.91), closeTo(0, 1e-12));
      expect(window.evaluatePoint(0.7, 0.5), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.71, 0.5), closeTo(0, 1e-12));
    });

    test('feather falls off linearly outside the hard radius', () {
      final window = PowerWindowSpec.circle(
        centerX: 0.5,
        centerY: 0.5,
        radius: 0.2,
        feather: 0.1,
      );
      expect(window.evaluatePoint(0.7, 0.5), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.75, 0.5), closeTo(0.5, 1e-12));
      expect(window.evaluatePoint(0.8, 0.5), closeTo(0, 1e-12));
    });

    test('invert complements the circular mask', () {
      final window = PowerWindowSpec.circle(
        centerX: 0.5,
        centerY: 0.5,
        radius: 0.2,
        invert: true,
      );
      expect(window.evaluatePoint(0.5, 0.5), closeTo(0, 1e-12));
      expect(window.evaluatePoint(0.0, 0.0), closeTo(1, 1e-12));
    });
  });

  group('PowerWindowSpec linear gradient', () {
    test('rotation 0° keeps the left half and feathers to the right', () {
      final window = PowerWindowSpec.linearGradient(
        centerX: 0.5,
        centerY: 0.5,
        feather: 0.1,
      );
      expect(window.evaluatePoint(0.4, 0.5), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.5, 0.5), closeTo(1, 1e-12));
      expect(window.evaluatePoint(0.55, 0.2), closeTo(0.5, 1e-12));
      expect(window.evaluatePoint(0.6, 0.9), closeTo(0, 1e-12));
      expect(window.evaluatePoint(0.9, 0.5), closeTo(0, 1e-12));
    });

    test('rotation 90° feathers along +Y and a hard cut has no softness', () {
      final soft = PowerWindowSpec.linearGradient(
        centerX: 0.5,
        centerY: 0.5,
        rotationDeg: 90,
        feather: 0.2,
      );
      expect(soft.evaluatePoint(0.1, 0.4), closeTo(1, 1e-12));
      expect(soft.evaluatePoint(0.8, 0.6), closeTo(0.5, 1e-12));
      expect(soft.evaluatePoint(0.8, 0.7), closeTo(0, 1e-12));

      final hard = PowerWindowSpec.linearGradient(
        centerX: 0.5,
        centerY: 0.5,
        rotationDeg: 180,
      );
      // Normal points to -X, so the keep side is x >= 0.5.
      expect(hard.evaluatePoint(0.51, 0.1), closeTo(1, 1e-12));
      expect(hard.evaluatePoint(0.49, 0.1), closeTo(0, 1e-12));
    });

    test('invert flips the keep / decay sides', () {
      final window = PowerWindowSpec.linearGradient(
        centerX: 0.5,
        centerY: 0.5,
        invert: true,
      );
      expect(window.evaluatePoint(0.2, 0.5), closeTo(0, 1e-12));
      expect(window.evaluatePoint(0.8, 0.5), closeTo(1, 1e-12));
    });
  });

  group('PowerWindowSpec polygon', () {
    final square = [
      PowerWindowVertex(x: 0.3, y: 0.3),
      PowerWindowVertex(x: 0.7, y: 0.3),
      PowerWindowVertex(x: 0.7, y: 0.7),
      PowerWindowVertex(x: 0.3, y: 0.7),
    ];

    test('inside is 1, outside is 0, feather softens the exterior', () {
      final hard = PowerWindowSpec.polygon(vertices: square);
      expect(hard.centerX, closeTo(0.5, 1e-12));
      expect(hard.centerY, closeTo(0.5, 1e-12));
      expect(hard.evaluatePoint(0.5, 0.5), closeTo(1, 1e-12));
      // Sample just inside / outside the left edge so the even-odd
      // test is not asked to classify a point that sits on a vertex.
      expect(hard.evaluatePoint(0.31, 0.5), closeTo(1, 1e-12));
      expect(hard.evaluatePoint(0.2, 0.5), closeTo(0, 1e-12));

      final soft = PowerWindowSpec.polygon(vertices: square, feather: 0.1);
      expect(soft.evaluatePoint(0.5, 0.5), closeTo(1, 1e-12));
      expect(soft.evaluatePoint(0.2, 0.5), closeTo(0, 1e-12));
      expect(soft.evaluatePoint(0.25, 0.5), closeTo(0.5, 1e-12));
    });

    test('rotation around the centroid moves a rest-pose vertex', () {
      final rest = PowerWindowSpec.polygon(vertices: square);
      expect(rest.evaluatePoint(0.69, 0.5), closeTo(1, 1e-12));
      expect(rest.evaluatePoint(0.71, 0.5), closeTo(0, 1e-12));
      expect(rest.evaluatePoint(0.5, 0.75), closeTo(0, 1e-12));

      final rotated = PowerWindowSpec.polygon(
        vertices: square,
        rotationDeg: 45,
      );
      // After 45° the axis-aligned square becomes a diamond whose
      // vertical reach is 0.5 + 0.2√2 ≈ 0.7828, so (0.5, 0.75) is
      // now inside and (0.5, 0.85) is still outside.
      expect(rotated.evaluatePoint(0.5, 0.5), closeTo(1, 1e-12));
      expect(rotated.evaluatePoint(0.5, 0.75), closeTo(1, 1e-12));
      expect(rotated.evaluatePoint(0.5, 0.85), closeTo(0, 1e-12));
      final reach = 0.5 + 0.2 * 1.4142135623730951;
      expect(rotated.evaluatePoint(0.5, reach - 0.01), closeTo(1, 1e-12));
      expect(rotated.evaluatePoint(0.5, reach + 0.01), closeTo(0, 1e-12));
    });

    test('invert complements the polygonal mask', () {
      final window = PowerWindowSpec.polygon(vertices: square, invert: true);
      expect(window.evaluatePoint(0.5, 0.5), closeTo(0, 1e-12));
      expect(window.evaluatePoint(0.05, 0.05), closeTo(1, 1e-12));
    });

    test('rejects polygons with fewer than three vertices', () {
      expect(
        () => PowerWindowSpec.polygon(
          vertices: [
            PowerWindowVertex(x: 0, y: 0),
            PowerWindowVertex(x: 1, y: 1),
          ],
        ),
        throwsCode(powerWindowInvalid),
      );
    });
  });

  group('PowerWindowSpec validation and JSON', () {
    test('rejects non-finite points, non-positive radius/aspect and negative feather', () {
      expect(
        () => PowerWindowSpec.circle(
          centerX: double.nan,
          centerY: 0.5,
          radius: 0.2,
        ),
        throwsCode(powerWindowInvalid),
      );
      expect(
        () => PowerWindowSpec.circle(centerX: 0.5, centerY: 0.5, radius: 0),
        throwsCode(powerWindowInvalid),
      );
      expect(
        () => PowerWindowSpec.circle(
          centerX: 0.5,
          centerY: 0.5,
          radius: 0.2,
          aspectRatio: 0,
        ),
        throwsCode(powerWindowInvalid),
      );
      expect(
        () => PowerWindowSpec.linearGradient(
          centerX: 0.5,
          centerY: 0.5,
          feather: -0.1,
        ),
        throwsCode(powerWindowInvalid),
      );
      expect(
        () => PowerWindowSpec.circle(
          centerX: 0.5,
          centerY: 0.5,
          radius: 0.2,
        ).evaluatePoint(double.infinity, 0.5),
        throwsCode(powerWindowInvalid),
      );
    });

    test('normalized JSON round-trips for all three window types', () {
      final windows = [
        PowerWindowSpec.circle(
          centerX: 0.4,
          centerY: 0.6,
          radius: 0.15,
          aspectRatio: 1.5,
          rotationDeg: 25,
          feather: 0.05,
        ),
        PowerWindowSpec.linearGradient(
          centerX: 0.5,
          centerY: 0.5,
          rotationDeg: 90,
          feather: 0.2,
          invert: true,
        ),
        PowerWindowSpec.polygon(
          vertices: [
            PowerWindowVertex(x: 0.2, y: 0.2),
            PowerWindowVertex(x: 0.8, y: 0.2),
            PowerWindowVertex(x: 0.5, y: 0.8),
          ],
          rotationDeg: 15,
          feather: 0.04,
        ),
      ];
      for (final window in windows) {
        final decoded = PowerWindowSpec.fromJson(window.toJson());
        expect(decoded, equals(window), reason: window.type.name);
        expect(decoded.toJson(), equals(window.toJson()));
        expect(
          decoded.evaluatePoint(0.5, 0.5),
          closeTo(window.evaluatePoint(0.5, 0.5), 1e-12),
        );
      }
    });
  });

  group('SecondaryColorGradeNode mask combination', () {
    final redHue = hueOnly(center: 0, width: 40);
    final midWindow = PowerWindowSpec.circle(
      centerX: 0.5,
      centerY: 0.5,
      radius: 0.25,
    );

    test('and multiplies soft masks and matches min() on 0/1 boundaries', () {
      final node = SecondaryColorGradeNode(
        qualifier: redHue,
        window: midWindow,
        combineMode: QualifierCombineMode.and,
      );
      // Red at the window center: 1 * 1 = 1.
      expect(node.evaluateMask(1, 0, 0, 0.5, 0.5), closeTo(1, 1e-12));
      // Red outside the window: 1 * 0 = 0, same as min(1, 0).
      expect(node.evaluateMask(1, 0, 0, 0.0, 0.0), closeTo(0, 1e-12));
      // Green inside the window: 0 * 1 = 0, same as min(0, 1).
      expect(node.evaluateMask(0, 1, 0, 0.5, 0.5), closeTo(0, 1e-12));

      final softNode = SecondaryColorGradeNode(
        qualifier: hueOnly(center: 0, width: 0, softness: 20),
        window: PowerWindowSpec.circle(
          centerX: 0.5,
          centerY: 0.5,
          radius: 0.2,
          feather: 0.1,
        ),
        combineMode: QualifierCombineMode.and,
      );
      // Pure red is at hue 0 (qualifier 1). A point 0.05 past the
      // hard radius has window alpha 0.5, so AND is 1 * 0.5 = 0.5.
      expect(softNode.evaluateMask(1, 0, 0, 0.75, 0.5), closeTo(0.5, 1e-12));
      // Mid values multiply rather than taking min: 0.5 * 0.5 = 0.25.
      // Hue 10° with softness 20 and width 0 → alpha 0.5.
      final midHue = hslToRgb(10, 1, 0.5);
      expect(
        softNode.evaluateMask(midHue.r, midHue.g, midHue.b, 0.75, 0.5),
        closeTo(0.25, 1e-9),
      );
    });

    test('or takes the max of the two masks', () {
      final node = SecondaryColorGradeNode(
        qualifier: redHue,
        window: midWindow,
        combineMode: QualifierCombineMode.or,
      );
      expect(node.evaluateMask(1, 0, 0, 0.0, 0.0), closeTo(1, 1e-12));
      expect(node.evaluateMask(0, 1, 0, 0.5, 0.5), closeTo(1, 1e-12));
      expect(node.evaluateMask(0, 1, 0, 0.0, 0.0), closeTo(0, 1e-12));
    });

    test('subtract removes the window from the HSL selection', () {
      final node = SecondaryColorGradeNode(
        qualifier: redHue,
        window: midWindow,
        combineMode: QualifierCombineMode.subtract,
      );
      expect(node.evaluateMask(1, 0, 0, 0.5, 0.5), closeTo(0, 1e-12));
      expect(node.evaluateMask(1, 0, 0, 0.0, 0.0), closeTo(1, 1e-12));
      expect(node.evaluateMask(0, 1, 0, 0.0, 0.0), closeTo(0, 1e-12));
    });

    test('a single provided mask is used directly; neither yields 1', () {
      final onlyHue = SecondaryColorGradeNode(qualifier: redHue);
      expect(onlyHue.evaluateMask(1, 0, 0, 0.0, 0.0), closeTo(1, 1e-12));
      expect(onlyHue.evaluateMask(0, 1, 0, 0.5, 0.5), closeTo(0, 1e-12));

      final onlyWindow = SecondaryColorGradeNode(window: midWindow);
      expect(onlyWindow.evaluateMask(0, 1, 0, 0.5, 0.5), closeTo(1, 1e-12));
      expect(onlyWindow.evaluateMask(0, 1, 0, 0.0, 0.0), closeTo(0, 1e-12));

      final open = SecondaryColorGradeNode();
      expect(open.evaluateMask(0, 0, 0, 0.0, 0.0), closeTo(1, 1e-12));
    });
  });

  group('SecondaryColorGradeNode local grade, isolation and clamp', () {
    test('hue / sat / luma / temp / tint apply only inside the selection', () {
      final hueNode = SecondaryColorGradeNode(
        qualifier: hueOnly(center: 0, width: 40),
        adjustment: SecondaryGradeAdjustment(hueShiftDeg: 120),
      );
      final shifted = hueNode.applyToPixel(1, 0, 0, 0.5, 0.5);
      expect(shifted.maskAlpha, closeTo(1, 1e-12));
      expectRgb(shifted.rgb, const Rgb(0, 1, 0), eps: 1e-9);
      expect(shifted.gamutClamped, isFalse);
      final greenUntouched = hueNode.applyToPixel(0, 1, 0, 0.5, 0.5);
      expect(greenUntouched.maskAlpha, closeTo(0, 1e-12));
      expectRgb(greenUntouched.rgb, const Rgb(0, 1, 0));

      final satNode = SecondaryColorGradeNode(
        qualifier: hueOnly(center: 0, width: 40),
        adjustment: SecondaryGradeAdjustment(saturation: 0),
      );
      final desat = satNode.applyToPixel(1, 0, 0, 0.5, 0.5);
      expect(desat.r, closeTo(desat.g, 1e-9));
      expect(desat.g, closeTo(desat.b, 1e-9));
      expectRgb(
        satNode.applyToPixel(0, 1, 0, 0.5, 0.5).rgb,
        const Rgb(0, 1, 0),
      );

      final lumaNode = SecondaryColorGradeNode(
        adjustment: SecondaryGradeAdjustment(lumaOffset: -0.25),
      );
      final dimmed = lumaNode.applyToPixel(1, 0, 0, 0.5, 0.5);
      expect(dimmed.r, lessThan(1));
      expect(dimmed.maskAlpha, closeTo(1, 1e-12));

      final tempNode = SecondaryColorGradeNode(
        adjustment: SecondaryGradeAdjustment(temperature: 0.2),
      );
      final warmed = tempNode.applyToPixel(0.5, 0.5, 0.5, 0.5, 0.5);
      expect(warmed.r, closeTo(0.7, 1e-9));
      expect(warmed.g, closeTo(0.5, 1e-9));
      expect(warmed.b, closeTo(0.3, 1e-9));

      final tintNode = SecondaryColorGradeNode(
        adjustment: SecondaryGradeAdjustment(tint: -0.2),
      );
      final magenta = tintNode.applyToPixel(0.5, 0.5, 0.5, 0.5, 0.5);
      expect(magenta.g, closeTo(0.3, 1e-9));
      expect(magenta.r, closeTo(0.5, 1e-9));
      expect(magenta.b, closeTo(0.5, 1e-9));
    });

    test('pixels outside the Power Window are strictly unchanged', () {
      final node = SecondaryColorGradeNode(
        window: PowerWindowSpec.circle(centerX: 0.5, centerY: 0.5, radius: 0.2),
        adjustment: SecondaryGradeAdjustment(hueShiftDeg: 180, saturation: 2),
      );
      final outside = node.applyToPixel(0.2, 0.4, 0.6, 0.0, 0.0);
      expect(outside.maskAlpha, closeTo(0, 1e-12));
      expectRgb(outside.rgb, const Rgb(0.2, 0.4, 0.6));
      expect(outside.gamutClamped, isFalse);
    });

    test(
      'mix scales the blend; identity parameters leave the pixel unchanged',
      () {
        final half = SecondaryColorGradeNode(
          adjustment: SecondaryGradeAdjustment(temperature: 0.4, mix: 0.5),
        );
        final mixed = half.applyToPixel(0.5, 0.5, 0.5, 0, 0);
        // Mid-gray grades to (0.9, 0.5, 0.1) before a 0.5 mix.
        expect(mixed.r, closeTo(0.7, 1e-12));
        expect(mixed.g, closeTo(0.5, 1e-12));
        expect(mixed.b, closeTo(0.3, 1e-12));

        final identity = SecondaryColorGradeNode(
          qualifier: hueOnly(center: 0, width: 40),
          window: PowerWindowSpec.circle(
            centerX: 0.5,
            centerY: 0.5,
            radius: 0.4,
          ),
          adjustment: SecondaryGradeAdjustment(mix: 1),
        );
        expect(identity.adjustment.isIdentity, isTrue);
        final kept = identity.applyToPixel(1, 0, 0, 0.5, 0.5);
        expectRgb(kept.rgb, const Rgb(1, 0, 0));
        expect(kept.maskAlpha, closeTo(1, 1e-12));
        expect(kept.gamutClamped, isFalse);
      },
    );

    test('extreme grade parameters clamp into the legal [0, 1] gamut', () {
      final node = SecondaryColorGradeNode(
        adjustment: SecondaryGradeAdjustment(temperature: 1, lumaOffset: 1),
      );
      final result = node.applyToPixel(1, 0, 0, 0.5, 0.5);
      expect(result.r, closeTo(1, 1e-12));
      expect(result.g, inInclusiveRange(0.0, 1.0));
      expect(result.b, inInclusiveRange(0.0, 1.0));
      expect(result.gamutClamped, isTrue);

      final clampedInput = node.applyToPixel(1.4, -0.2, 0.0, 0.5, 0.5);
      expect(clampedInput.r, inInclusiveRange(0.0, 1.0));
      expect(clampedInput.g, inInclusiveRange(0.0, 1.0));
      expect(clampedInput.b, inInclusiveRange(0.0, 1.0));
      expect(clampedInput.gamutClamped, isTrue);
    });

    test('invalid adjustment ranges throw a deterministic code', () {
      expect(
        () => SecondaryGradeAdjustment(hueShiftDeg: 181),
        throwsCode(secondaryColorGradeInvalid),
      );
      expect(
        () => SecondaryGradeAdjustment(saturation: -0.1),
        throwsCode(secondaryColorGradeInvalid),
      );
      expect(
        () => SecondaryGradeAdjustment(saturation: 3.1),
        throwsCode(secondaryColorGradeInvalid),
      );
      expect(
        () => SecondaryGradeAdjustment(lumaOffset: 1.5),
        throwsCode(secondaryColorGradeInvalid),
      );
      expect(
        () => SecondaryGradeAdjustment(temperature: -1.1),
        throwsCode(secondaryColorGradeInvalid),
      );
      expect(
        () => SecondaryGradeAdjustment(tint: 2),
        throwsCode(secondaryColorGradeInvalid),
      );
      expect(
        () => SecondaryGradeAdjustment(mix: 1.1),
        throwsCode(secondaryColorGradeInvalid),
      );
      expect(
        () => SecondaryColorGradeNode().applyToPixel(double.nan, 0, 0, 0, 0),
        throwsCode(secondaryColorGradeInvalid),
      );
    });

    test('normalized JSON round-trips the full node and its evaluation', () {
      final node = SecondaryColorGradeNode(
        qualifier: HslQualifierSpec(
          hueCenterDeg: 5,
          hueWidthDeg: 30,
          hueSoftnessDeg: 5,
          satEnabled: false,
          lumaEnabled: false,
        ),
        window: PowerWindowSpec.circle(
          centerX: 0.45,
          centerY: 0.55,
          radius: 0.3,
          feather: 0.05,
          aspectRatio: 1.2,
        ),
        combineMode: QualifierCombineMode.subtract,
        adjustment: SecondaryGradeAdjustment(
          hueShiftDeg: -20,
          saturation: 1.25,
          lumaOffset: 0.05,
          temperature: -0.1,
          tint: 0.08,
          mix: 0.85,
        ),
      );
      final decoded = SecondaryColorGradeNode.fromJson(node.toJson());
      expect(decoded, equals(node));
      expect(decoded.toJson(), equals(node.toJson()));
      final a = node.applyToPixel(0.9, 0.1, 0.15, 0.5, 0.5);
      final b = decoded.applyToPixel(0.9, 0.1, 0.15, 0.5, 0.5);
      expect(b.maskAlpha, closeTo(a.maskAlpha, 1e-12));
      expectRgb(b.rgb, a.rgb);
      expect(b.gamutClamped, a.gamutClamped);

      final viaStrength = SecondaryGradeAdjustment.fromJson(const {
        'strength': 0.4,
      });
      expect(viaStrength.mix, closeTo(0.4, 1e-12));
    });
  });
}
