import 'dart:typed_data';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

Map<String, dynamic> _trackJson(
  String property,
  double v0,
  double v1, {
  double t0 = 0.0,
  double t1 = 1.0,
  KeyframeInterpolation interpolation = KeyframeInterpolation.linear,
  EasingPreset preset = EasingPreset.linear,
  BezierHandle? outHandle,
  BezierHandle? inHandle,
}) => KeyframeTrack(
  property: property,
  schema: AnimatedPropertySchema.registered(property),
  keys: [
    BezierKeyframe(
      time: t0,
      value: v0,
      interpolation: interpolation,
      preset: preset,
      outHandle: outHandle,
    ),
    BezierKeyframe(time: t1, value: v1, inHandle: inHandle),
  ],
).toJson();

Uint8List _solid(int w, int h, int r, int g, int b, [int a = 255]) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

void main() {
  group('ClipMotionMaskSpec & applyClipMotionMaskToRgba8 (T1/T5/T7)', () {
    test('default, null, empty, and none mask are identity; saved rectangle is non-identity', () {
      expect(ClipMotionMaskSpec.fromProfessionalClipConfig(const {}).isIdentity, isTrue);
      expect(ClipMotionMaskSpec.fromProfessionalClipConfig({'mask': null}).isIdentity, isTrue);
      expect(ClipMotionMaskSpec.fromProfessionalClipConfig({'mask': ''}).isIdentity, isTrue);
      expect(
        ClipMotionMaskSpec.fromProfessionalClipConfig({
          'mask': 'none',
          'feather': 0.5,
          'maskInvert': true,
        }).isIdentity,
        isTrue,
      );

      final rectSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'mask': 'rectangle',
      });
      expect(rectSpec.isIdentity, isFalse);
      expect(rectSpec.mask, isNotNull);
      expect(rectSpec.mask!.shape, MaskShape.rectangle);
    });

    test('audio.gainDb curve alone does not break visual isIdentity', () {
      final spec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {
          'audio.gainDb': _trackJson('audio.gainDb', -6.0, 3.0),
        },
      });
      expect(spec.isIdentity, isTrue);
      expect(spec.visualTracks, isEmpty);
    });

    test('anchor curve alone is identity when scale=(1,1) and rotation=0', () {
      final spec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {
          'anchor.x': _trackJson('anchor.x', 0.2, 0.8),
          'anchor.y': _trackJson('anchor.y', 0.1, 0.9),
        },
      });
      expect(spec.isIdentity, isTrue);
    });

    test('extractClipMotionMasksByClipId whitelists keys and deep-copies', () {
      final rawClips = <String, dynamic>{
        'c1': {
          'mask': 'circle',
          'feather': 0.2,
          'maskInvert': true,
          'curve': <String, dynamic>{'opacity': _trackJson('opacity', 0.2, 0.8)},
          'adjustment': true,
          'ramp': 'heroTime',
          'reverse': true,
          'freeze': true,
          'preservePitch': true,
        },
        'c2': {
          'adjustment': true,
          'ramp': 'montage',
        },
      };
      final extracted = extractClipMotionMasksByClipId(rawClips, clipIds: {'c1', 'c2'});
      expect(extracted, isNotNull);
      expect(extracted!.keys, ['c1']);
      expect(extracted['c1']!.keys.toSet(), {'mask', 'feather', 'maskInvert', 'curve'});

      // Mutating original must not affect extracted copy.
      ((rawClips['c1'] as Map)['curve'] as Map)['opacity'] = 'corrupted';
      expect(extracted['c1']!['curve'], isA<Map>());
      expect(
        ClipMotionMaskSpec.fromProfessionalClipConfig(extracted['c1']!).isIdentity,
        isFalse,
      );
    });

    test('all 6 MaskShape variants + feather + maskInvert evaluate deterministically', () {
      final src = _solid(16, 16, 200, 100, 50);
      for (final shape in MaskShape.values) {
        final spec = ClipMotionMaskSpec.fromProfessionalClipConfig({
          'mask': shape.name,
          'feather': 0.1,
          'maskInvert': false,
        });
        expect(spec.isIdentity, isFalse);
        final res = applyClipMotionMaskToRgba8(
          rgba: src,
          width: 16,
          height: 16,
          spec: spec,
          localTimeSec: 0.0,
        );
        expect(res.opacityFactor, 1.0);
        // Straight RGB preserved everywhere, alpha modulated.
        var hasOpaqueOrPartial = false;
        var hasTransparentOrReduced = false;
        for (var i = 0; i < res.rgba.length; i += 4) {
          expect(res.rgba[i], 200);
          expect(res.rgba[i + 1], 100);
          expect(res.rgba[i + 2], 50);
          if (res.rgba[i + 3] > 128) hasOpaqueOrPartial = true;
          if (res.rgba[i + 3] < 255) hasTransparentOrReduced = true;
        }
        expect(hasOpaqueOrPartial, isTrue, reason: 'shape ${shape.name}');
        expect(hasTransparentOrReduced, isTrue, reason: 'shape ${shape.name}');

        final invSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
          'mask': shape.name,
          'feather': 0.0,
          'maskInvert': true,
        });
        final normSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
          'mask': shape.name,
          'feather': 0.0,
          'maskInvert': false,
        });
        final rNorm = applyClipMotionMaskToRgba8(
          rgba: src,
          width: 16,
          height: 16,
          spec: normSpec,
          localTimeSec: 0.0,
        );
        final rInv = applyClipMotionMaskToRgba8(
          rgba: src,
          width: 16,
          height: 16,
          spec: invSpec,
          localTimeSec: 0.0,
        );
        // Center pixel inverted alpha sums to 255 with non-inverted.
        final cIdx = (8 * 16 + 8) * 4 + 3;
        expect(rNorm.rgba[cIdx] + rInv.rgba[cIdx], 255, reason: 'invert ${shape.name}');
      }
    });

    test('all 12 visual properties evaluate accurately (opacity, crop, position, anchor, scale, rotation)', () {
      final src = _solid(10, 10, 120, 180, 240);

      // Opacity
      final opSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {'opacity': _trackJson('opacity', 0.25, 0.75)},
      });
      final opMid = applyClipMotionMaskToRgba8(
        rgba: src,
        width: 10,
        height: 10,
        spec: opSpec,
        localTimeSec: 0.5,
      );
      expect(opMid.opacityFactor, closeTo(0.5, 1e-6));

      // Crop left/right/top/bottom
      final cropSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {
          'crop.left': _trackJson('crop.left', 0.3, 0.3),
          'crop.right': _trackJson('crop.right', 0.2, 0.2),
          'crop.top': _trackJson('crop.top', 0.2, 0.2),
          'crop.bottom': _trackJson('crop.bottom', 0.1, 0.1),
        },
      });
      final cropped = applyClipMotionMaskToRgba8(
        rgba: src,
        width: 10,
        height: 10,
        spec: cropSpec,
        localTimeSec: 0.0,
      );
      expect(cropped.rgba[(0 * 10 + 0) * 4 + 3], 0); // top-left cropped
      expect(cropped.rgba[(5 * 10 + 5) * 4 + 3], 255); // center kept
      expect(cropped.rgba[(5 * 10 + 9) * 4 + 3], 0); // right cropped
      expect(cropped.rgba[(9 * 10 + 5) * 4 + 3], 0); // bottom cropped

      // Position shift right by +0.5 -> left half transparent, right half opaque
      final posSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {
          'position.x': _trackJson('position.x', 0.5, 0.5),
          'position.y': _trackJson('position.y', 0.0, 0.0),
        },
      });
      final shifted = applyClipMotionMaskToRgba8(
        rgba: src,
        width: 10,
        height: 10,
        spec: posSpec,
        localTimeSec: 0.0,
      );
      expect(shifted.rgba[(5 * 10 + 1) * 4 + 3], 0);
      expect(shifted.rgba[(5 * 10 + 7) * 4 + 3], 255);

      // Scale 0.5 around anchor (0, 0) -> top-left quadrant opaque, bottom-right transparent
      final scaleSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {
          'anchor.x': _trackJson('anchor.x', 0.0, 0.0),
          'anchor.y': _trackJson('anchor.y', 0.0, 0.0),
          'scale.x': _trackJson('scale.x', 0.5, 0.5),
          'scale.y': _trackJson('scale.y', 0.5, 0.5),
        },
      });
      final scaled = applyClipMotionMaskToRgba8(
        rgba: src,
        width: 10,
        height: 10,
        spec: scaleSpec,
        localTimeSec: 0.0,
      );
      expect(scaled.rgba[(1 * 10 + 1) * 4 + 3], 255);
      expect(scaled.rgba[(8 * 10 + 8) * 4 + 3], 0);

      // Zero scale -> transparent, no NaN
      final zeroScale = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {'scale.x': _trackJson('scale.x', 0.0, 0.0)},
      });
      final zRes = applyClipMotionMaskToRgba8(
        rgba: src,
        width: 10,
        height: 10,
        spec: zeroScale,
        localTimeSec: 0.0,
      );
      expect(zRes.rgba.every((b) => b == 0), isTrue);

      // Rotation 90 deg clockwise on top-half-red / bottom-half-blue image -> right half red, left half blue
      final twoTone = Uint8List(10 * 10 * 4);
      for (var y = 0; y < 10; y++) {
        for (var x = 0; x < 10; x++) {
          final i = (y * 10 + x) * 4;
          twoTone[i] = y < 5 ? 255 : 0;
          twoTone[i + 1] = 0;
          twoTone[i + 2] = y < 5 ? 0 : 255;
          twoTone[i + 3] = 255;
        }
      }
      final rotSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {'rotation': _trackJson('rotation', 90.0, 90.0)},
      });
      final rotated = applyClipMotionMaskToRgba8(
        rgba: twoTone,
        width: 10,
        height: 10,
        spec: rotSpec,
        localTimeSec: 0.0,
      );
      // Right side (x=8, y=5) came from top (red); left side (x=1, y=5) came from bottom (blue).
      expect(rotated.rgba[(5 * 10 + 8) * 4], greaterThan(200));
      expect(rotated.rgba[(5 * 10 + 1) * 4 + 2], greaterThan(200));
    });

    test('T5: repairs saved schema.id mismatch in memory without mutating input (bucketed and legacy)', () {
      final mismatchedBucket = <String, dynamic>{
        'version': 1,
        'property': 'position.x',
        'schema': {
          'id': 'opacity',
          'unit': 'scalar',
          'minimum': 0.0,
          'maximum': 1.0,
        },
        'keys': [
          {
            'time': 0.0,
            'value': -0.25,
            'interpolation': 'linear',
            'preset': 'linear',
            'in': null,
            'out': null,
          },
          {
            'time': 1.0,
            'value': 0.25,
            'interpolation': 'linear',
            'preset': 'linear',
            'in': null,
            'out': null,
          },
        ],
      };
      final config = <String, dynamic>{
        'curve': {'position.x': mismatchedBucket},
      };
      final spec = ClipMotionMaskSpec.fromProfessionalClipConfig(config);
      expect(spec.isIdentity, isFalse);
      expect(spec.visualTracks['position.x']!.schema.id, 'position.x');
      // Input map must not be mutated.
      expect((mismatchedBucket['schema'] as Map)['id'], 'opacity');

      final correctSpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': {'position.x': _trackJson('position.x', -0.25, 0.25)},
      });
      final src = _solid(12, 12, 90, 140, 210);
      final rRepaired = applyClipMotionMaskToRgba8(
        rgba: src,
        width: 12,
        height: 12,
        spec: spec,
        localTimeSec: 0.2,
      );
      final rCorrect = applyClipMotionMaskToRgba8(
        rgba: src,
        width: 12,
        height: 12,
        spec: correctSpec,
        localTimeSec: 0.2,
      );
      expect(rRepaired.rgba, orderedEquals(rCorrect.rgba));

      // Legacy single-track format with mismatched schema.id
      final legacySpec = ClipMotionMaskSpec.fromProfessionalClipConfig({
        'curve': mismatchedBucket,
      });
      expect(legacySpec.visualTracks['position.x']!.schema.id, 'position.x');
    });

    test('T7: invalid mask and damaged curves throw ClipMotionMaskException with exact codes', () {
      expect(
        () => ClipMotionMaskSpec.fromProfessionalClipConfig({'mask': 'hexagon'}),
        throwsA(
          isA<ClipMotionMaskException>().having(
            (e) => e.code,
            'code',
            'CLIP_MOTION_MASK_INVALID',
          ),
        ),
      );

      // Bucket property mismatch against key
      final propMismatch = _trackJson('opacity', 0.2, 0.8);
      expect(
        () => ClipMotionMaskSpec.fromProfessionalClipConfig({
          'curve': {'position.x': propMismatch},
        }),
        throwsA(
          isA<ClipMotionMaskException>().having(
            (e) => e.code,
            'code',
            'CLIP_MOTION_CURVE_INVALID',
          ),
        ),
      );

      // Missing schema object
      final missingSchema = _trackJson('position.x', 0.0, 0.5)..remove('schema');
      expect(
        () => ClipMotionMaskSpec.fromProfessionalClipConfig({
          'curve': {'position.x': missingSchema},
        }),
        throwsA(
          isA<ClipMotionMaskException>().having(
            (e) => e.code,
            'code',
            'CLIP_MOTION_CURVE_INVALID',
          ),
        ),
      );

      // Non-monotone times
      final nonMonotone = {
        'version': 1,
        'property': 'opacity',
        'schema': AnimatedPropertySchema.registered('opacity').toJson(),
        'keys': [
          {'time': 1.0, 'value': 0.5, 'interpolation': 'linear', 'preset': 'linear'},
          {'time': 0.5, 'value': 0.8, 'interpolation': 'linear', 'preset': 'linear'},
        ],
      };
      expect(
        () => ClipMotionMaskSpec.fromProfessionalClipConfig({
          'curve': {'opacity': nonMonotone},
        }),
        throwsA(
          isA<ClipMotionMaskException>().having(
            (e) => e.code,
            'code',
            'CLIP_MOTION_CURVE_INVALID',
          ),
        ),
      );

      // Out-of-range value after schema resolution (opacity > 1)
      final outOfRange = {
        'version': 1,
        'property': 'opacity',
        'schema': AnimatedPropertySchema.registered('opacity').toJson(),
        'keys': [
          {'time': 0.0, 'value': 2.5, 'interpolation': 'linear', 'preset': 'linear'},
        ],
      };
      expect(
        () => ClipMotionMaskSpec.fromProfessionalClipConfig({
          'curve': {'opacity': outOfRange},
        }),
        throwsA(
          isA<ClipMotionMaskException>().having(
            (e) => e.code,
            'code',
            'CLIP_MOTION_CURVE_INVALID',
          ),
        ),
      );

      // Empty keys
      final emptyKeys = {
        'version': 1,
        'property': 'opacity',
        'schema': AnimatedPropertySchema.registered('opacity').toJson(),
        'keys': <dynamic>[],
      };
      expect(
        () => ClipMotionMaskSpec.fromProfessionalClipConfig({
          'curve': {'opacity': emptyKeys},
        }),
        throwsA(
          isA<ClipMotionMaskException>().having(
            (e) => e.code,
            'code',
            'CLIP_MOTION_CURVE_INVALID',
          ),
        ),
      );
    });
  });
}
