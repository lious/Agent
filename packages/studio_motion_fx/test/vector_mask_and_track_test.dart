import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

Map<String, dynamic> roundTrip(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

VectorMaskShape rect({
  String id = 'rect',
  double x = 0.25,
  double y = 0.25,
  double width = 0.5,
  double height = 0.5,
  double rotationDeg = 0,
  double cornerRadius = 0,
  double feather = 0,
  double expansion = 0,
  double opacity = 1,
  bool invert = false,
}) => VectorMaskShape.rectangle(
  id: id,
  x: x,
  y: y,
  width: width,
  height: height,
  rotationDeg: rotationDeg,
  cornerRadius: cornerRadius,
  feather: feather,
  expansion: expansion,
  opacity: opacity,
  invert: invert,
);

VectorMaskShape oval({
  String id = 'ellipse',
  double centerX = 0.5,
  double centerY = 0.5,
  double radiusX = 0.25,
  double radiusY = 0.2,
  double rotationDeg = 0,
  double feather = 0,
  double expansion = 0,
  double opacity = 1,
  bool invert = false,
}) => VectorMaskShape.ellipse(
  id: id,
  centerX: centerX,
  centerY: centerY,
  radiusX: radiusX,
  radiusY: radiusY,
  rotationDeg: rotationDeg,
  feather: feather,
  expansion: expansion,
  opacity: opacity,
  invert: invert,
);

VectorMaskShape diamondPath({
  String id = 'bezier',
  double feather = 0,
  double expansion = 0,
  double opacity = 1,
  bool invert = false,
}) => VectorMaskShape.cubicBezierPath(
  id: id,
  knots: [
    BezierKnot.corner(0.5, 0.2),
    BezierKnot.corner(0.8, 0.5),
    BezierKnot.corner(0.5, 0.8),
    BezierKnot.corner(0.2, 0.5),
  ],
  feather: feather,
  expansion: expansion,
  opacity: opacity,
  invert: invert,
);

void expectJsonRoundTrip(
  dynamic original,
  dynamic Function(Map<String, dynamic>) parse,
) {
  final copy = parse(roundTrip(original.toJson() as Map<String, dynamic>));
  expect(copy, original);
  expect(copy.toJson(), original.toJson());
}

void main() {
  group('VectorMaskShape rectangle', () {
    test(
      'constructs from top-left and from center, then rejects invalid params',
      () {
        final fromCenter = VectorMaskShape.rectangleFromCenter(
          id: 'c',
          centerX: 0.5,
          centerY: 0.5,
          width: 0.4,
          height: 0.2,
        );
        expect(fromCenter.x, closeTo(0.3, 1e-12));
        expect(fromCenter.y, closeTo(0.4, 1e-12));
        expect(fromCenter.centerX, closeTo(0.5, 1e-12));
        expect(fromCenter.kind, VectorMaskKind.rectangle);

        expect(() => rect(id: ''), throwsArgumentError);
        expect(() => rect(width: 0), throwsArgumentError);
        expect(() => rect(height: -0.1), throwsArgumentError);
        expect(() => rect(opacity: -0.01), throwsArgumentError);
        expect(() => rect(opacity: 1.01), throwsArgumentError);
        expect(() => rect(feather: -1), throwsArgumentError);
        expect(() => rect(cornerRadius: -0.1), throwsArgumentError);
        expect(
          () => VectorMaskShape.rectangle(
            id: 'nan',
            x: double.nan,
            y: 0.2,
            width: 0.2,
            height: 0.2,
          ),
          throwsArgumentError,
        );
        expect(
          () => VectorMaskShape.rectangle(
            id: 'inf',
            x: 0.2,
            y: 0.2,
            width: 0.2,
            height: double.infinity,
          ),
          throwsArgumentError,
        );
      },
    );

    test('containsPoint and sampleAlpha honor geometry, feather, expansion, opacity and invert', () {
      final mask = rect();
      expect(mask.containsPoint(0.5, 0.5), isTrue);
      expect(mask.containsPoint(0.25, 0.5), isTrue);
      expect(mask.containsPoint(0.24, 0.5), isFalse);
      expect(mask.containsPoint(0.76, 0.5), isFalse);
      expect(mask.sampleAlpha(0.5, 0.5), 1);
      expect(mask.sampleAlpha(0.1, 0.1), 0);

      final faded = rect(opacity: 0.4);
      expect(faded.sampleAlpha(0.5, 0.5), closeTo(0.4, 1e-12));
      expect(faded.containsPoint(0.5, 0.5, threshold: 0.5), isFalse);

      final inverted = rect(invert: true);
      expect(inverted.sampleAlpha(0.5, 0.5), 0);
      expect(inverted.sampleAlpha(0.05, 0.05), 1);
      expect(inverted.containsPoint(0.05, 0.05), isTrue);
      expect(inverted.computeBoundingBox(), NormalizedBox.fullFrame);

      final expanded = rect(expansion: 0.1);
      expect(expanded.containsPoint(0.16, 0.5), isTrue);
      expect(expanded.containsPoint(0.14, 0.5), isFalse);
      expect(expanded.computeBoundingBox().x, closeTo(0.15, 1e-12));

      final soft = rect(feather: 0.1);
      expect(soft.sampleAlpha(0.25, 0.5), closeTo(0.5, 1e-12));
      expect(soft.sampleAlpha(0.20, 0.5), closeTo(0.0, 1e-12));
      expect(soft.sampleAlpha(0.30, 0.5), closeTo(1.0, 1e-12));
      expect(soft.computeBoundingBox().x, closeTo(0.20, 1e-12));
      expect(soft.computeBoundingBox().right, closeTo(0.80, 1e-12));

      expect(rect(opacity: 0).computeBoundingBox(), NormalizedBox.empty);
    });

    test('rotated and rounded rectangles stay deterministic', () {
      final rotated = rect(rotationDeg: 45);
      expect(rotated.containsPoint(0.5, 0.5), isTrue);
      // The unrotated inner corner falls outside the square after a 45°
      // turn, while a point further along the x-axis is now covered.
      expect(rotated.containsPoint(0.26, 0.26), isFalse);
      expect(rotated.containsPoint(0.5, 0.5 - 0.30), isTrue);
      final box = rotated.computeBoundingBox();
      expect(box.x, lessThan(0.25));
      expect(box.right, greaterThan(0.75));
      expect(box.x, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(1));

      final rounded = rect(cornerRadius: 0.2);
      // Sharp-corner point of the original rectangle falls outside
      // once corners are rounded.
      expect(rect().containsPoint(0.26, 0.26), isTrue);
      expect(rounded.containsPoint(0.26, 0.26), isFalse);
      expect(rounded.containsPoint(0.5, 0.5), isTrue);
    });

    test('clamps geometry and reported bounds into the unit frame', () {
      final escaped = VectorMaskShape.rectangle(
        id: 'escaped',
        x: -0.2,
        y: 0.2,
        width: 0.5,
        height: 0.5,
      );
      expect(escaped.clampedToFrame, isFalse);
      final clamped = escaped.clampedToUnitFrame();
      expect(clamped.clampedToFrame, isTrue);
      expect(clamped.x, 0);
      expect(clamped.width, closeTo(0.3, 1e-12));
      expect(clamped.y, 0.2);
      expect(clamped.computeBoundingBox().x, greaterThanOrEqualTo(0));
      expect(clamped.computeBoundingBox().right, lessThanOrEqualTo(1));

      final outside = VectorMaskShape.rectangle(
        id: 'outside',
        x: 1.2,
        y: 0.2,
        width: 0.3,
        height: 0.3,
      ).clampedToUnitFrame();
      expect(outside.clampedToFrame, isTrue);
      expect(outside.x, greaterThanOrEqualTo(0));
      expect(outside.x + outside.width, lessThanOrEqualTo(1 + 1e-12));
      expect(outside.width, greaterThan(0));
      expect(outside.height, greaterThan(0));

      final alreadyInside = rect().clampedToUnitFrame();
      expect(alreadyInside.clampedToFrame, isFalse);
      expect(alreadyInside.x, 0.25);
    });

    test('normalized JSON round-trips', () {
      expectJsonRoundTrip(
        rect(rotationDeg: 15, cornerRadius: 0.05, feather: 0.02, invert: true),
        VectorMaskShape.fromJson,
      );
    });
  });

  group('VectorMaskShape ellipse', () {
    test('validates radii and samples axis-aligned plus rotated coverage', () {
      expect(() => oval(radiusX: 0), throwsArgumentError);
      expect(() => oval(radiusY: -0.1), throwsArgumentError);
      expect(
        () => VectorMaskShape.ellipse(
          id: 'inf',
          centerX: 0.5,
          centerY: 0.5,
          radiusX: 0.2,
          radiusY: double.negativeInfinity,
        ),
        throwsArgumentError,
      );

      final mask = oval();
      expect(mask.containsPoint(0.5, 0.5), isTrue);
      expect(mask.containsPoint(0.5 + 0.24, 0.5), isTrue);
      expect(mask.containsPoint(0.5 + 0.26, 0.5), isFalse);
      expect(mask.containsPoint(0.5, 0.5 + 0.21), isFalse);
      expect(mask.sampleAlpha(0.5, 0.5), 1);

      final soft = oval(feather: 0.1);
      expect(soft.sampleAlpha(0.75, 0.5), closeTo(0.5, 1e-9));
      expect(soft.computeBoundingBox().x, closeTo(0.20, 1e-12));

      final inverted = oval(invert: true, opacity: 0.5);
      expect(inverted.sampleAlpha(0.5, 0.5), 0);
      expect(inverted.sampleAlpha(0.01, 0.01), closeTo(0.5, 1e-12));
      expect(inverted.computeBoundingBox(), NormalizedBox.fullFrame);

      final rotated = oval(rotationDeg: 90);
      // After a 90° rotation the larger radius now runs vertically.
      expect(rotated.containsPoint(0.5, 0.5 + 0.24), isTrue);
      expect(rotated.containsPoint(0.5 + 0.24, 0.5), isFalse);
    });

    test('clamps a center that leaves the frame and JSON round-trips', () {
      final escaped = VectorMaskShape.ellipse(
        id: 'e',
        centerX: 0.95,
        centerY: 0.5,
        radiusX: 0.2,
        radiusY: 0.1,
      );
      final clamped = escaped.clampedToUnitFrame();
      expect(clamped.clampedToFrame, isTrue);
      expect(clamped.centerX, 0.95);
      expect(clamped.radiusX, closeTo(0.05, 1e-12));
      expect(clamped.centerX + clamped.radiusX, lessThanOrEqualTo(1 + 1e-12));

      final offFrame = VectorMaskShape.ellipse(
        id: 'off',
        centerX: 1.4,
        centerY: -0.2,
        radiusX: 0.2,
        radiusY: 0.2,
      ).clampedToUnitFrame();
      expect(offFrame.centerX, 1);
      expect(offFrame.centerY, 0);
      expect(offFrame.radiusX, greaterThan(0));
      expect(offFrame.radiusY, greaterThan(0));

      expectJsonRoundTrip(
        oval(rotationDeg: 30, expansion: 0.05, opacity: 0.8),
        VectorMaskShape.fromJson,
      );
    });
  });

  group('VectorMaskShape cubicBezierPath', () {
    test('requires at least three knots and hits a closed diamond', () {
      expect(
        () => VectorMaskShape.cubicBezierPath(
          id: 'short',
          knots: [BezierKnot.corner(0.2, 0.2), BezierKnot.corner(0.8, 0.2)],
        ),
        throwsArgumentError,
      );

      final mask = diamondPath();
      expect(mask.kind, VectorMaskKind.cubicBezierPath);
      expect(mask.knots, hasLength(4));
      expect(mask.containsPoint(0.5, 0.5), isTrue);
      expect(mask.containsPoint(0.5, 0.21), isTrue);
      expect(mask.containsPoint(0.5, 0.19), isFalse);
      expect(mask.containsPoint(0.05, 0.05), isFalse);
      expect(mask.sampleAlpha(0.5, 0.5), 1);
      expect(mask.computeBoundingBox().x, closeTo(0.2, 1e-12));
      expect(mask.computeBoundingBox().right, closeTo(0.8, 1e-12));
    });

    test('curved handles, feather, invert and unit-frame clamp work', () {
      final curved = VectorMaskShape.cubicBezierPath(
        id: 'curve',
        knots: [
          BezierKnot(
            anchor: MotionPoint(0.2, 0.5),
            handleIn: MotionPoint(0.2, 0.3),
            handleOut: MotionPoint(0.2, 0.7),
          ),
          BezierKnot(
            anchor: MotionPoint(0.5, 0.8),
            handleIn: MotionPoint(0.3, 0.8),
            handleOut: MotionPoint(0.7, 0.8),
          ),
          BezierKnot(
            anchor: MotionPoint(0.8, 0.5),
            handleIn: MotionPoint(0.8, 0.7),
            handleOut: MotionPoint(0.8, 0.3),
          ),
          BezierKnot(
            anchor: MotionPoint(0.5, 0.2),
            handleIn: MotionPoint(0.7, 0.2),
            handleOut: MotionPoint(0.3, 0.2),
          ),
        ],
        feather: 0.04,
      );
      expect(curved.containsPoint(0.5, 0.5), isTrue);
      expect(curved.sampleAlpha(0.5, 0.5), greaterThan(0.5));
      expect(curved.computeBoundingBox().x, greaterThanOrEqualTo(0));
      expect(curved.computeBoundingBox().right, lessThanOrEqualTo(1));

      final inverted = diamondPath(invert: true);
      expect(inverted.sampleAlpha(0.5, 0.5), 0);
      expect(inverted.sampleAlpha(0.01, 0.01), 1);
      expect(inverted.computeBoundingBox(), NormalizedBox.fullFrame);

      final escaped = VectorMaskShape.cubicBezierPath(
        id: 'escaped',
        knots: [
          BezierKnot.corner(-0.1, 0.2),
          BezierKnot.corner(0.5, -0.1),
          BezierKnot.corner(1.1, 0.5),
        ],
      );
      final clamped = escaped.clampedToUnitFrame();
      expect(clamped.clampedToFrame, isTrue);
      for (final knot in clamped.knots) {
        for (final p in [knot.anchor, knot.handleIn, knot.handleOut]) {
          expect(p.x, inInclusiveRange(0, 1));
          expect(p.y, inInclusiveRange(0, 1));
        }
      }

      expectJsonRoundTrip(
        diamondPath(expansion: -0.02, opacity: 0.9),
        VectorMaskShape.fromJson,
      );
    });
  });

  group('VectorMaskStack boolean ops', () {
    test('add unions coverage and bounding boxes', () {
      final left = rect(id: 'left', x: 0.1, y: 0.3, width: 0.4, height: 0.4);
      final right = rect(id: 'right', x: 0.5, y: 0.3, width: 0.4, height: 0.4);
      final stack = VectorMaskStack([
        VectorMaskLayer(shape: left),
        VectorMaskLayer(shape: right, op: MaskBooleanOp.add),
      ]);
      expect(stack.sampleAlpha(0.2, 0.5), 1);
      expect(stack.sampleAlpha(0.7, 0.5), 1);
      expect(stack.sampleAlpha(0.5, 0.5), 1);
      expect(stack.containsPoint(0.05, 0.5), isFalse);
      expect(stack.computeBoundingBox().x, closeTo(0.1, 1e-12));
      expect(stack.computeBoundingBox().right, closeTo(0.9, 1e-12));

      // Documented add: clamp(acc + layer, 0, 1) saturates overlapping 1+1.
      final overlap = VectorMaskStack([
        VectorMaskLayer(shape: rect(id: 'a', opacity: 0.6)),
        VectorMaskLayer(
          shape: rect(id: 'b', opacity: 0.6),
          op: MaskBooleanOp.add,
        ),
      ]);
      expect(overlap.sampleAlpha(0.5, 0.5), closeTo(1.0, 1e-12));
    });

    test('subtract punches a hole and keeps a conservative envelope', () {
      final base = rect(id: 'base');
      final hole = VectorMaskShape.rectangleFromCenter(
        id: 'hole',
        centerX: 0.5,
        centerY: 0.5,
        width: 0.2,
        height: 0.2,
      );
      final stack = VectorMaskStack([
        VectorMaskLayer(shape: base),
        VectorMaskLayer(shape: hole, op: MaskBooleanOp.subtract),
      ]);
      expect(stack.sampleAlpha(0.5, 0.5), 0);
      expect(stack.containsPoint(0.5, 0.5), isFalse);
      expect(stack.sampleAlpha(0.30, 0.5), 1);
      expect(stack.computeBoundingBox(), base.computeBoundingBox());
    });

    test('intersect keeps only the overlap and disabled layers are skipped', () {
      final a = rect(id: 'a', x: 0.1, y: 0.1, width: 0.5, height: 0.5);
      final b = rect(id: 'b', x: 0.4, y: 0.4, width: 0.5, height: 0.5);
      final stack = VectorMaskStack([
        VectorMaskLayer(shape: a),
        VectorMaskLayer(shape: b, op: MaskBooleanOp.intersect),
      ]);
      expect(stack.containsPoint(0.45, 0.45), isTrue);
      expect(stack.containsPoint(0.2, 0.2), isFalse);
      expect(stack.containsPoint(0.8, 0.8), isFalse);
      expect(stack.computeBoundingBox().x, closeTo(0.4, 1e-12));
      expect(stack.computeBoundingBox().y, closeTo(0.4, 1e-12));
      expect(stack.computeBoundingBox().right, closeTo(0.6, 1e-12));
      expect(stack.computeBoundingBox().bottom, closeTo(0.6, 1e-12));

      final skipped = VectorMaskStack([
        VectorMaskLayer(shape: a),
        VectorMaskLayer(shape: b, op: MaskBooleanOp.intersect, enabled: false),
      ]);
      expect(skipped.containsPoint(0.2, 0.2), isTrue);
      expect(skipped.computeBoundingBox(), a.computeBoundingBox());

      final empty = VectorMaskStack(const []);
      expect(empty.sampleAlpha(0.5, 0.5), 0);
      expect(empty.containsPoint(0.5, 0.5), isFalse);
      expect(empty.computeBoundingBox(), NormalizedBox.empty);

      // First-layer subtract/intersect against a zero accumulator stays empty.
      final firstSubtract = VectorMaskStack([
        VectorMaskLayer(shape: a, op: MaskBooleanOp.subtract),
      ]);
      expect(firstSubtract.sampleAlpha(0.2, 0.2), 0);
    });

    test('normalized JSON round-trips a mixed stack', () {
      final stack = VectorMaskStack([
        VectorMaskLayer(shape: rect(id: 'a', invert: false)),
        VectorMaskLayer(
          shape: oval(id: 'b'),
          op: MaskBooleanOp.subtract,
        ),
        VectorMaskLayer(
          shape: diamondPath(id: 'c', opacity: 0.8),
          op: MaskBooleanOp.intersect,
          enabled: false,
        ),
      ]);
      expectJsonRoundTrip(stack, VectorMaskStack.fromJson);
    });
  });

  group('TrackedMaskPlanner', () {
    List<MaskTrackKeyframe> horizontalTrack() => [
      MaskTrackKeyframe(
        timeMs: 0,
        centerX: 0.30,
        centerY: 0.50,
        scaleX: 1,
        scaleY: 1,
      ),
      MaskTrackKeyframe(
        timeMs: 1000,
        centerX: 0.70,
        centerY: 0.50,
        scaleX: 1.5,
        scaleY: 1.5,
      ),
    ];

    VectorMaskShape subjectRect() => VectorMaskShape.rectangleFromCenter(
      id: 'subject',
      centerX: 0.30,
      centerY: 0.50,
      width: 0.20,
      height: 0.20,
    );

    test(
      'linearly interpolates translation and scale, and holds endpoints',
      () {
        final planner = TrackedMaskPlanner.forShape(
          shape: subjectRect(),
          keyframes: horizontalTrack(),
        );
        expect(planner.referenceTimeMs, 0);

        final mid = planner.evaluate(500);
        expect(mid.available, isTrue);
        expect(mid.extrapolated, isFalse);
        expect(mid.centerX, closeTo(0.50, 1e-12));
        expect(mid.centerY, closeTo(0.50, 1e-12));
        expect(mid.scaleX, closeTo(1.25, 1e-12));
        expect(mid.shape!.centerX, closeTo(0.50, 1e-12));
        expect(mid.shape!.width, closeTo(0.20 * 1.25, 1e-12));
        expect(mid.containsPoint(0.50, 0.50), isTrue);
        // Original location is no longer covered once the subject has moved.
        expect(mid.containsPoint(0.30, 0.50), isFalse);

        final before = planner.evaluate(0);
        expect(before.extrapolated, isFalse);
        expect(before.centerX, closeTo(0.30, 1e-12));
        expect(before.shape!.width, closeTo(0.20, 1e-12));

        final held = planner.evaluate(1500);
        expect(held.extrapolated, isTrue);
        expect(held.centerX, closeTo(0.70, 1e-12));
        expect(held.scaleX, closeTo(1.5, 1e-12));
        expect(held.shape!.centerX, closeTo(0.70, 1e-12));
        expect(held.shape!.width, closeTo(0.30, 1e-12));
      },
    );

    test(
      'skips unavailable keyframes and reports no coverage when none remain',
      () {
        final planner = TrackedMaskPlanner.forShape(
          shape: subjectRect(),
          keyframes: [
            MaskTrackKeyframe(timeMs: 0, centerX: 0.30, centerY: 0.50),
            MaskTrackKeyframe(
              timeMs: 400,
              centerX: 0.90,
              centerY: 0.90,
              available: false,
            ),
            MaskTrackKeyframe(timeMs: 800, centerX: 0.50, centerY: 0.50),
          ],
        );
        final mid = planner.evaluate(400);
        expect(mid.available, isTrue);
        // 400ms sits halfway between the two available samples, not at the
        // skipped (0.90, 0.90) observation.
        expect(mid.centerX, closeTo(0.40, 1e-12));
        expect(mid.centerY, closeTo(0.50, 1e-12));

        final dead = TrackedMaskPlanner.forShape(
          shape: subjectRect(),
          keyframes: [
            MaskTrackKeyframe(
              timeMs: 0,
              centerX: 0.3,
              centerY: 0.5,
              available: false,
            ),
          ],
        );
        final missed = dead.evaluate(0);
        expect(missed.available, isFalse);
        expect(missed.sampleAlpha(0.30, 0.50), 0);
        expect(missed.containsPoint(0.30, 0.50), isFalse);
      },
    );

    test(
      'follows ellipse and Bezier geometry, then clamps out-of-frame results',
      () {
        final ellipse = VectorMaskShape.ellipse(
          id: 'e',
          centerX: 0.30,
          centerY: 0.50,
          radiusX: 0.10,
          radiusY: 0.08,
        );
        final ellipsePlan = TrackedMaskPlanner.forShape(
          shape: ellipse,
          keyframes: horizontalTrack(),
        );
        final eMid = ellipsePlan.evaluate(1000);
        expect(eMid.shape!.centerX, closeTo(0.70, 1e-12));
        expect(eMid.shape!.radiusX, closeTo(0.15, 1e-12));
        expect(eMid.containsPoint(0.70, 0.50), isTrue);
        expect(eMid.containsPoint(0.30, 0.50), isFalse);

        final bezier = VectorMaskShape.cubicBezierPath(
          id: 'p',
          knots: [
            BezierKnot.corner(0.20, 0.40),
            BezierKnot.corner(0.40, 0.40),
            BezierKnot.corner(0.40, 0.60),
            BezierKnot.corner(0.20, 0.60),
          ],
        );
        final bezierPlan = TrackedMaskPlanner.forShape(
          shape: bezier,
          keyframes: [
            MaskTrackKeyframe(timeMs: 0, centerX: 0.30, centerY: 0.50),
            MaskTrackKeyframe(timeMs: 1000, centerX: 0.60, centerY: 0.50),
          ],
        );
        final bEnd = bezierPlan.evaluate(1000);
        expect(bEnd.containsPoint(0.60, 0.50), isTrue);
        expect(bEnd.containsPoint(0.30, 0.50), isFalse);
        for (final knot in bEnd.shape!.knots) {
          expect(knot.anchor.x, inInclusiveRange(0, 1));
          expect(knot.anchor.y, inInclusiveRange(0, 1));
        }
        // A square from x=0.20..0.40 translated by +0.30 lands at 0.50..0.70.
        expect(
          bEnd.shape!.knots.map((k) => k.anchor.x).reduce(math.min),
          closeTo(0.50, 1e-12),
        );

        final clampPlan = TrackedMaskPlanner.forShape(
          shape: VectorMaskShape.rectangleFromCenter(
            id: 'edge',
            centerX: 0.80,
            centerY: 0.50,
            width: 0.30,
            height: 0.20,
          ),
          keyframes: [
            MaskTrackKeyframe(timeMs: 0, centerX: 0.80, centerY: 0.50),
            MaskTrackKeyframe(timeMs: 1000, centerX: 1.10, centerY: 0.50),
          ],
        );
        final clamped = clampPlan.evaluate(1000);
        expect(clamped.clampedToFrame, isTrue);
        expect(clamped.shape!.clampedToFrame, isTrue);
        expect(clamped.shape!.x, greaterThanOrEqualTo(0));
        expect(
          clamped.shape!.x + clamped.shape!.width,
          lessThanOrEqualTo(1 + 1e-12),
        );
        expect(clamped.shape!.width, greaterThan(0));
        expect(clamped.boundingBox.right, lessThanOrEqualTo(1 + 1e-12));
        expect(clamped.boundingBox.isEmpty, isFalse);
      },
    );

    test(
      'binds a MotionTrackPath and a VisionTrackResult, then round-trips JSON',
      () {
        final path = MotionTrackPath(
          samples: [
            MotionTrackSample(
              time: 0,
              position: MotionPoint(0.30, 0.40),
              scale: 1,
              rotation: 0,
            ),
            MotionTrackSample(
              time: 0.5,
              position: MotionPoint(0.50, 0.40),
              scale: 1.2,
              rotation: 10,
            ),
          ],
          provenance: TrackingProvenance.localVision,
        );
        final fromPath = TrackedMaskPlanner.fromMotionTrackPath(
          shape: VectorMaskShape.rectangleFromCenter(
            id: 'bound',
            centerX: 0.30,
            centerY: 0.40,
            width: 0.16,
            height: 0.16,
          ),
          path: path,
        );
        final snapped = fromPath.evaluate(250);
        expect(snapped.centerX, closeTo(0.40, 1e-12));
        expect(snapped.scaleX, closeTo(1.1, 1e-12));
        expect(snapped.rotationDeg, closeTo(5, 1e-12));
        expect(snapped.containsPoint(0.40, 0.40), isTrue);

        final vision = VisionTrackResult(
          available: true,
          status: VisionTrackStatus.available,
          runnerId: 'studio.local_vision.test',
          modelId: 'test-detector',
          performsModelInference: true,
          frames: [
            VisionTrackFrame(
              timeMs: 0,
              box: VisionDetectionBox(0.20, 0.30, 0.20, 0.20),
              confidence: 0.9,
            ),
            VisionTrackFrame(
              timeMs: 1000,
              box: VisionDetectionBox(0.50, 0.30, 0.20, 0.20),
              confidence: 0.9,
            ),
          ],
        );
        final fromVision = TrackedMaskPlanner.fromVisionTrackResult(
          shape: VectorMaskShape.rectangleFromCenter(
            id: 'vision',
            centerX: 0.30,
            centerY: 0.40,
            width: 0.20,
            height: 0.20,
          ),
          result: vision,
        );
        final vEnd = fromVision.evaluate(1000);
        expect(vEnd.centerX, closeTo(0.60, 1e-12));
        expect(vEnd.centerY, closeTo(0.40, 1e-12));
        expect(vEnd.containsPoint(0.60, 0.40), isTrue);
        expect(vEnd.containsPoint(0.30, 0.40), isFalse);

        final stacked = TrackedMaskPlanner.forStack(
          stack: VectorMaskStack([
            VectorMaskLayer(shape: subjectRect()),
            VectorMaskLayer(
              shape: oval(
                id: 'cut',
                centerX: 0.30,
                centerY: 0.50,
                radiusX: 0.05,
                radiusY: 0.05,
              ),
              op: MaskBooleanOp.subtract,
            ),
          ]),
          keyframes: horizontalTrack(),
        );
        final sMid = stacked.evaluate(500);
        expect(sMid.stack, isNotNull);
        expect(sMid.containsPoint(0.50, 0.50), isFalse);
        expect(sMid.sampleAlpha(0.50 + 0.08, 0.50), greaterThan(0.5));

        expectJsonRoundTrip(fromPath, TrackedMaskPlanner.fromJson);
        expectJsonRoundTrip(stacked, TrackedMaskPlanner.fromJson);
        expectJsonRoundTrip(snapped, EvaluatedTrackedMask.fromJson);
        expectJsonRoundTrip(sMid, EvaluatedTrackedMask.fromJson);
        expect(stacked.evaluateTimeline().map((s) => s.timeMs).toList(), [
          0,
          1000,
        ]);
      },
    );

    test('rejects unsorted keyframes, missing refs and mixed sources', () {
      expect(
        () => TrackedMaskPlanner.forShape(
          shape: subjectRect(),
          keyframes: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => TrackedMaskPlanner.forShape(
          shape: subjectRect(),
          keyframes: [
            MaskTrackKeyframe(timeMs: 10, centerX: 0.2, centerY: 0.2),
            MaskTrackKeyframe(timeMs: 10, centerX: 0.3, centerY: 0.3),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => TrackedMaskPlanner.forShape(
          shape: subjectRect(),
          keyframes: horizontalTrack(),
          referenceTimeMs: 999,
        ),
        throwsArgumentError,
      );
      expect(
        () => MaskTrackKeyframe(timeMs: -1, centerX: 0.5, centerY: 0.5),
        throwsArgumentError,
      );
      expect(
        () =>
            MaskTrackKeyframe(timeMs: 0, centerX: 0.5, centerY: 0.5, scaleX: 0),
        throwsArgumentError,
      );
    });
  });
}
