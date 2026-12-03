import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  for (final field in [
    'centerX',
    'centerY',
    'width',
    'height',
    'rotation',
    'feather',
    'expansion',
    'opacity',
  ]) {
    test(
      'animated mask $field has finite CPU sampling and full JSON roundtrip',
      () {
        final lower = field == 'rotation' ? 0.0 : .1,
            upper = field == 'rotation' ? 90.0 : .5;
        final property = 'mask.$field';
        final track = KeyframeTrack(
          property: property,
          schema: AnimatedPropertySchema(id: property),
          keys: [
            BezierKeyframe(time: 0, value: lower),
            BezierKeyframe(
              time: 1,
              value: upper,
              interpolation: KeyframeInterpolation.bezier,
            ),
          ],
        );
        final mask = ShapeMask(
          id: 'animated',
          shape: MaskShape.ellipse,
          animation: {field: track},
        );
        final copy = ShapeMask.fromJson(
          jsonDecode(jsonEncode(mask.toJson())) as Map<String, dynamic>,
        );
        expect(copy.toJson(), mask.toJson());
        for (var i = 0; i <= 10; i++) {
          final a = copy.coverageAt(i / 10, .5, time: i / 10);
          expect(a.isFinite, isTrue);
          expect(a, inInclusiveRange(0, 1));
        }
      },
    );
  }
  test('occluded local patch yields unusable heuristic path, not fictitious AI tracking', () {
    final first = LumaTrackingFrame(
      time: 0,
      width: 5,
      height: 5,
      luma: [for (var i = 0; i < 25; i++) i == 12 ? 1 : 0],
    );
    final missing = LumaTrackingFrame(
      time: 1,
      width: 5,
      height: 5,
      luma: List.filled(25, 0),
    );
    final path = const LocalPatchTracker().track(
      [first, missing],
      startX: 2,
      startY: 2,
    );
    expect(path.samples.last.occluded, isTrue);
    expect(path.evaluate(1).usable, isFalse);
  });

  for (final shape in MaskShape.values) {
    test(
      '${shape.name} CPU coverage inside/outside, versioned JSON roundtrip',
      () {
        final mask = ShapeMask(
          id: 'm',
          shape: shape,
          polygon: [
            MotionPoint(-.5, -.5),
            MotionPoint(.5, -.5),
            MotionPoint(0, .5),
          ],
        );
        expect(mask.coverageAt(.5, .5), 1);
        expect(mask.coverageAt(.99, .99), 0);
        final copy = ShapeMask.fromJson(
          jsonDecode(jsonEncode(mask.toJson())) as Map<String, dynamic>,
        );
        expect(copy.toJson(), mask.toJson());
        expect(copy.coverageAt(.5, .5), 1);
      },
    );
  }
  test('feather smooth boundary golden, expansion, invert, opacity and ellipse distinction', () {
    final soft = ShapeMask(id: 'm', shape: MaskShape.rectangle, feather: .1);
    expect(soft.coverageAt(.75, .5), closeTo(.5, 1e-12));
    expect(soft.coverageAt(.725, .5), closeTo(.84375, 1e-12));
    expect(
      ShapeMask(
        id: 'm',
        shape: MaskShape.circle,
        expansion: .1,
      ).coverageAt(.8, .5),
      1,
    );
    expect(
      ShapeMask(
        id: 'm',
        shape: MaskShape.circle,
        invert: true,
        opacity: .4,
      ).coverageAt(.99, .5),
      .4,
    );
    expect(
      ShapeMask(
        id: 'm',
        shape: MaskShape.ellipse,
        width: .8,
        height: .2,
      ).coverageAt(.8, .5),
      1,
    );
    expect(
      ShapeMask(
        id: 'm',
        shape: MaskShape.circle,
        width: .8,
        height: .2,
      ).coverageAt(.8, .5),
      0,
    );
  });
  test('mask animation evaluated at time with immutable roundtrip', () {
    final opacity = KeyframeTrack(
      property: 'opacity',
      keys: [
        BezierKeyframe(time: 0, value: .2),
        BezierKeyframe(time: 1, value: .8),
      ],
    );
    final mask = ShapeMask(
      id: 'animated',
      shape: MaskShape.rectangle,
      animation: {'opacity': opacity},
    );
    expect(mask.coverageAt(.5, .5, time: .5), closeTo(.5, 1e-12));
    final copy = ShapeMask.fromJson(
      jsonDecode(jsonEncode(mask.toJson())) as Map<String, dynamic>,
    );
    expect(copy.toJson(), mask.toJson());
    expect(() => mask.animation.clear(), throwsUnsupportedError);
  });
  for (final combine in MaskCombine.values) {
    test('${combine.name} deterministic stack composition and JSON', () {
      final m = ShapeMask(id: 'a', shape: MaskShape.rectangle, opacity: .5),
          stack = MaskStack([
            MaskStackEntry(m),
            MaskStackEntry(m, combine: combine),
          ]);
      final expected = switch (combine) {
        MaskCombine.add => .75,
        MaskCombine.subtract => .25,
        MaskCombine.intersect => .25,
        MaskCombine.exclude => .5,
      };
      expect(stack.coverageAt(.5, .5), expected);
      expect(
        MaskStack.fromJson(
          jsonDecode(jsonEncode(stack.toJson())) as Map<String, dynamic>,
        ).toJson(),
        stack.toJson(),
      );
    });
  }
  test('point paths interpolate binding offsets and distinguish unobserved/occluded segments', () {
    final path = MotionTrackPath(
      samples: [
        MotionTrackSample(time: 0, position: MotionPoint(.25, .5)),
        MotionTrackSample(
          time: 1,
          position: MotionPoint(.75, .5),
          rotation: 90,
          scale: 2,
        ),
        MotionTrackSample(
          time: 2,
          position: MotionPoint(.8, .5),
          occluded: true,
        ),
      ],
    );
    final binding = path.evaluate(
      .5,
      target: MotionBindingTarget.sticker,
      offsetX: .1,
    );
    expect(binding.usable, isTrue);
    expect(binding.target, MotionBindingTarget.sticker);
    expect(binding.sample.position.x, closeTo(.606066017, 1e-8));
    expect(path.evaluate(1.5).usable, isFalse);
    expect(path.evaluate(3).extrapolated, isTrue);
    expect(path.evaluate(3).usable, isFalse);
    expect(path.performsModelInference, isFalse);
    final mask = ShapeMask(
      id: 'follow',
      shape: MaskShape.rectangle,
      width: .1,
      tracking: path,
    );
    expect(mask.coverageAt(.25, .5, time: 0), 1);
    expect(mask.coverageAt(.25, .5, time: 1.5), 0);
    expect(
      ShapeMask.fromJson(
        jsonDecode(jsonEncode(mask.toJson())) as Map<String, dynamic>,
      ).toJson(),
      mask.toJson(),
    );
  });
  test('planar corners roundtrip and low confidence refuses binding without invented inference', () {
    final corners = [
      MotionPoint(0, 0),
      MotionPoint(1, 0),
      MotionPoint(1, 1),
      MotionPoint(0, 1),
    ];
    final path = MotionTrackPath(
      kind: MotionTrackKind.planar,
      samples: [
        MotionTrackSample(
          time: 0,
          position: MotionPoint(.5, .5),
          corners: corners,
          confidence: .3,
        ),
      ],
    );
    expect(path.evaluate(0, target: MotionBindingTarget.text).usable, isFalse);
    expect(path.evaluate(0).sample.corners, hasLength(4));
    expect(
      MotionTrackPath.fromJson(
        jsonDecode(jsonEncode(path.toJson())) as Map<String, dynamic>,
      ).toJson(),
      path.toJson(),
    );
    expect(
      () => MotionTrackPath(
        kind: MotionTrackKind.planar,
        samples: [MotionTrackSample(time: 0, position: MotionPoint(0, 0))],
      ),
      throwsArgumentError,
    );
  });
  test('local CPU tracker measures actual supplied luminance motion, no model inference', () {
    LumaTrackingFrame frame(double t, int center) => LumaTrackingFrame(
      time: t,
      width: 9,
      height: 9,
      luma: [
        for (var y = 0; y < 9; y++)
          for (var x = 0; x < 9; x++) x == center && y == 4 ? 1 : 0,
      ],
    );
    final path = const LocalPatchTracker(searchRadius: 2)
        .track([frame(0, 3), frame(1, 4), frame(2, 5)], startX: 3, startY: 4);
    expect(path.provenance, TrackingProvenance.localPatch);
    expect(path.performsModelInference, isFalse);
    expect(path.samples.map((s) => s.position.x), [3 / 8, 4 / 8, 5 / 8]);
    expect(path.samples.every((s) => s.confidence == 1 && !s.occluded), isTrue);
    expect(
      const LocalPatchTracker(searchRadius: 2)
          .track([frame(0, 3), frame(1, 4)], startX: 3, startY: 4)
          .toJson(),
      MotionTrackPath(
        samples: path.samples.take(2).toList(),
        provenance: TrackingProvenance.localPatch,
      ).toJson(),
    );
  });
  test(
    'flat patch is honestly untrackable; invalid frames and geometry rejected',
    () {
      final flat = LumaTrackingFrame(
        time: 0,
        width: 5,
        height: 5,
        luma: List.filled(25, .5),
      );
      final path = const LocalPatchTracker().track(
        [flat],
        startX: 2,
        startY: 2,
      );
      expect(path.samples.single.confidence, 0);
      expect(path.samples.single.occluded, isTrue);
      expect(path.evaluate(0).usable, isFalse);
      expect(
        () => ShapeMask(id: 'm', shape: MaskShape.polygon),
        throwsArgumentError,
      );
      expect(
        () => ShapeMask(id: 'm', shape: MaskShape.circle, feather: -1),
        throwsArgumentError,
      );
      expect(
        () => MotionTrackSample(
          time: 0,
          position: MotionPoint(0, 0),
          confidence: 2,
        ),
        throwsArgumentError,
      );
      expect(
        () => const LocalPatchTracker().track([flat], startX: 0, startY: 0),
        throwsArgumentError,
      );
      expect(
        () => LumaTrackingFrame(time: 0, width: 3, height: 3, luma: [1]),
        throwsArgumentError,
      );
    },
  );
}
