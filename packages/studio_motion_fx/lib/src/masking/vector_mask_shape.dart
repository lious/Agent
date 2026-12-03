import 'dart:math' as math;

import '../json_values.dart';
import '../tracking.dart';
import 'normalized_box.dart';

/// Supported vector-mask geometries, all in normalized `[0, 1]` frame space.
enum VectorMaskKind { rectangle, ellipse, cubicBezierPath }

/// Deterministic cubic-Bezier tessellation density used for bounds and
/// inside/outside tests. This is a geometry contract, not an adaptive
/// GPU renderer or a claim of exact algebraic curve intersection.
const int kCubicBezierSamplesPerSegment = 64;

/// Closed-path node with absolute (not delta) cubic handles.
///
/// Segment `i` interpolates from `knots[i].anchor` to
/// `knots[(i + 1) % n].anchor` using `knots[i].handleOut` and
/// `knots[(i + 1) % n].handleIn` as the two cubic control points.
final class BezierKnot {
  BezierKnot({
    required this.anchor,
    required this.handleIn,
    required this.handleOut,
  });

  factory BezierKnot.corner(double x, double y) {
    final p = MotionPoint(x, y);
    return BezierKnot(anchor: p, handleIn: p, handleOut: p);
  }

  final MotionPoint anchor, handleIn, handleOut;

  BezierKnot mapped(MotionPoint Function(MotionPoint p) transform) =>
      BezierKnot(
        anchor: transform(anchor),
        handleIn: transform(handleIn),
        handleOut: transform(handleOut),
      );

  BezierKnot clampedToUnitFrame() => mapped(
    (p) => MotionPoint(
      p.x.clamp(0.0, 1.0).toDouble(),
      p.y.clamp(0.0, 1.0).toDouble(),
    ),
  );

  bool get isClampedToUnitFrame {
    bool inside(MotionPoint p) => p.x >= 0 && p.x <= 1 && p.y >= 0 && p.y <= 1;
    return inside(anchor) && inside(handleIn) && inside(handleOut);
  }

  Map<String, dynamic> toJson() => {
    'anchor': anchor.toJson(),
    'handleIn': handleIn.toJson(),
    'handleOut': handleOut.toJson(),
  };

  factory BezierKnot.fromJson(Object? json) {
    final map = object(json);
    return BezierKnot(
      anchor: MotionPoint.fromJson(map['anchor']),
      handleIn: MotionPoint.fromJson(map['handleIn']),
      handleOut: MotionPoint.fromJson(map['handleOut']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BezierKnot &&
      other.anchor.x == anchor.x &&
      other.anchor.y == anchor.y &&
      other.handleIn.x == handleIn.x &&
      other.handleIn.y == handleIn.y &&
      other.handleOut.x == handleOut.x &&
      other.handleOut.y == handleOut.y;

  @override
  int get hashCode => Object.hash(
    anchor.x,
    anchor.y,
    handleIn.x,
    handleIn.y,
    handleOut.x,
    handleOut.y,
  );
}

/// Vector mask in normalized frame units with feather, expansion, opacity
/// and invert. CPU coverage is a deterministic reference, not a GPU raster
/// backend or a general-purpose AI matte.
///
/// Signed-distance coverage matches the existing [ShapeMask] convention:
/// at the geometric edge `sampleAlpha` is `0.5 * opacity` when `feather > 0`,
/// and the soft support extends `feather / 2` on each side of the expanded
/// edge. `expansion` is subtracted from the signed distance (positive values
/// grow the mask). Invert is applied after the feather transition and
/// before the opacity scale: `(invert ? 1 - coverage : coverage) * opacity`.
final class VectorMaskShape {
  VectorMaskShape._({
    required this.id,
    required this.kind,
    required this.feather,
    required this.expansion,
    required this.opacity,
    required this.invert,
    required this.clampedToFrame,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.rotationDeg,
    required this.cornerRadius,
    required this.centerX,
    required this.centerY,
    required this.radiusX,
    required this.radiusY,
    required List<BezierKnot> knots,
  }) : knots = List.unmodifiable(knots),
       _polyline = _polylineFor(kind, knots) {
    if (id.isEmpty) throw ArgumentError('Empty mask id');
    for (final entry in {
      'feather': feather,
      'expansion': expansion,
      'opacity': opacity,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'rotationDeg': rotationDeg,
      'cornerRadius': cornerRadius,
      'centerX': centerX,
      'centerY': centerY,
      'radiusX': radiusX,
      'radiusY': radiusY,
    }.entries) {
      finite(entry.value, entry.key);
    }
    if (feather < 0) throw ArgumentError('feather must be >= 0');
    if (opacity < 0 || opacity > 1) {
      throw ArgumentError('opacity must be in [0.0, 1.0]');
    }
    switch (kind) {
      case VectorMaskKind.rectangle:
        if (width <= 0 || height <= 0) {
          throw ArgumentError('Rectangle width and height must be > 0');
        }
        if (cornerRadius < 0) {
          throw ArgumentError('cornerRadius must be >= 0');
        }
      case VectorMaskKind.ellipse:
        if (radiusX <= 0 || radiusY <= 0) {
          throw ArgumentError('Ellipse radii must be > 0');
        }
      case VectorMaskKind.cubicBezierPath:
        if (knots.length < 3) {
          throw ArgumentError(
            'A closed cubic Bezier path requires at least 3 knots',
          );
        }
    }
  }

  /// Axis-aligned or rotated rectangle stored as top-left `(x, y)` plus
  /// `(width, height)` in normalized frame units. Optional [rotationDeg]
  /// is applied around the rectangle center; [cornerRadius] is a normalized
  /// rounding amount clamped to `min(width, height) / 2` at evaluation.
  factory VectorMaskShape.rectangle({
    required String id,
    required double x,
    required double y,
    required double width,
    required double height,
    double rotationDeg = 0,
    double cornerRadius = 0,
    double feather = 0,
    double expansion = 0,
    double opacity = 1,
    bool invert = false,
    bool clampedToFrame = false,
  }) => VectorMaskShape._(
    id: id,
    kind: VectorMaskKind.rectangle,
    feather: feather,
    expansion: expansion,
    opacity: opacity,
    invert: invert,
    clampedToFrame: clampedToFrame,
    x: x,
    y: y,
    width: width,
    height: height,
    rotationDeg: rotationDeg,
    cornerRadius: cornerRadius,
    centerX: x + width / 2,
    centerY: y + height / 2,
    radiusX: 0,
    radiusY: 0,
    knots: const [],
  );

  /// Convenience constructor from a center plus size.
  factory VectorMaskShape.rectangleFromCenter({
    required String id,
    required double centerX,
    required double centerY,
    required double width,
    required double height,
    double rotationDeg = 0,
    double cornerRadius = 0,
    double feather = 0,
    double expansion = 0,
    double opacity = 1,
    bool invert = false,
    bool clampedToFrame = false,
  }) => VectorMaskShape.rectangle(
    id: id,
    x: centerX - width / 2,
    y: centerY - height / 2,
    width: width,
    height: height,
    rotationDeg: rotationDeg,
    cornerRadius: cornerRadius,
    feather: feather,
    expansion: expansion,
    opacity: opacity,
    invert: invert,
    clampedToFrame: clampedToFrame,
  );

  factory VectorMaskShape.ellipse({
    required String id,
    required double centerX,
    required double centerY,
    required double radiusX,
    required double radiusY,
    double rotationDeg = 0,
    double feather = 0,
    double expansion = 0,
    double opacity = 1,
    bool invert = false,
    bool clampedToFrame = false,
  }) => VectorMaskShape._(
    id: id,
    kind: VectorMaskKind.ellipse,
    feather: feather,
    expansion: expansion,
    opacity: opacity,
    invert: invert,
    clampedToFrame: clampedToFrame,
    x: centerX - radiusX,
    y: centerY - radiusY,
    width: radiusX * 2,
    height: radiusY * 2,
    rotationDeg: rotationDeg,
    cornerRadius: 0,
    centerX: centerX,
    centerY: centerY,
    radiusX: radiusX,
    radiusY: radiusY,
    knots: const [],
  );

  factory VectorMaskShape.cubicBezierPath({
    required String id,
    required List<BezierKnot> knots,
    double feather = 0,
    double expansion = 0,
    double opacity = 1,
    bool invert = false,
    bool clampedToFrame = false,
  }) {
    final boxed = _anchorBox(knots);
    return VectorMaskShape._(
      id: id,
      kind: VectorMaskKind.cubicBezierPath,
      feather: feather,
      expansion: expansion,
      opacity: opacity,
      invert: invert,
      clampedToFrame: clampedToFrame,
      x: boxed.x,
      y: boxed.y,
      width: boxed.width,
      height: boxed.height,
      rotationDeg: 0,
      cornerRadius: 0,
      centerX: boxed.centerX,
      centerY: boxed.centerY,
      radiusX: 0,
      radiusY: 0,
      knots: knots,
    );
  }

  final String id;
  final VectorMaskKind kind;
  final double feather, expansion, opacity;
  final bool invert;

  /// True when this instance was produced by an explicit unit-frame clamp
  /// (or deserialized as such). Raw constructors leave the flag false even
  /// when authored geometry temporarily leaves the unit square; evaluation
  /// still reports a clamped bounding box.
  final bool clampedToFrame;

  /// Rectangle top-left, or the conservative AABB origin for other kinds.
  final double x, y, width, height;

  /// Rotation in degrees around [centerX], [centerY]. Used by rectangle
  /// and ellipse; Bezier paths store rotation in their transformed knots.
  final double rotationDeg;

  /// Rectangle corner radius in normalized frame units.
  final double cornerRadius;

  /// Shape center: rectangle midpoint, ellipse center, or Bezier AABB center.
  final double centerX, centerY;

  /// Ellipse radii; zero for other kinds.
  final double radiusX, radiusY;

  /// Closed cubic path; empty for rectangle and ellipse.
  final List<BezierKnot> knots;

  /// Deterministic polyline used for Bezier bounds and hit tests.
  final List<MotionPoint> _polyline;

  /// Signed distance from `(px, py)` to the expanded geometric edge.
  /// Negative is inside; this does not include feather, opacity or invert.
  double signedDistance(double px, double py) {
    finite(px, 'x');
    finite(py, 'y');
    return _rawSignedDistance(px, py) - expansion;
  }

  bool containsPoint(double px, double py, {double threshold = 0.5}) {
    finite(threshold, 'threshold');
    if (threshold < 0 || threshold > 1) {
      throw ArgumentError('threshold must be in [0.0, 1.0]');
    }
    return sampleAlpha(px, py) >= threshold;
  }

  /// Soft coverage in `[0.0, 1.0]` including expansion, feather, opacity
  /// and invert. Query points may lie outside the unit frame.
  double sampleAlpha(double px, double py) {
    final distance = signedDistance(px, py);
    final coverage = _featherCoverage(distance, feather);
    final signed = invert ? 1 - coverage : coverage;
    return (signed * opacity).clamp(0.0, 1.0).toDouble();
  }

  /// Effective non-zero coverage AABB, always clamped to the unit frame.
  ///
  /// The soft-feather support extends `feather / 2` beyond the expanded
  /// edge. Inverted or fully opaque-outside shapes report [NormalizedBox.fullFrame]
  /// (unless [opacity] is 0, which yields [NormalizedBox.empty]).
  NormalizedBox computeBoundingBox() {
    if (opacity == 0) return NormalizedBox.empty;
    if (invert) return NormalizedBox.fullFrame;
    return _geometryBox().inflate(expansion + feather / 2);
  }

  /// Clamp authored geometry into `[0, 1] × [0, 1]`.
  ///
  /// Never returns negative width/height or radii. A shape that would
  /// collapse outside the frame is replaced by a tiny in-frame remainder
  /// and reported with [clampedToFrame] set. The original [id] and
  /// photometric parameters are preserved.
  VectorMaskShape clampedToUnitFrame() {
    switch (kind) {
      case VectorMaskKind.rectangle:
        final clamped = _clampRect(x, y, width, height);
        final changed =
            clamped.$1 != x ||
            clamped.$2 != y ||
            clamped.$3 != width ||
            clamped.$4 != height;
        return VectorMaskShape.rectangle(
          id: id,
          x: clamped.$1,
          y: clamped.$2,
          width: clamped.$3,
          height: clamped.$4,
          rotationDeg: rotationDeg,
          cornerRadius: cornerRadius,
          feather: feather,
          expansion: expansion,
          opacity: opacity,
          invert: invert,
          clampedToFrame: clampedToFrame || changed,
        );
      case VectorMaskKind.ellipse:
        final clamped = _clampEllipse(centerX, centerY, radiusX, radiusY);
        final changed =
            clamped.$1 != centerX ||
            clamped.$2 != centerY ||
            clamped.$3 != radiusX ||
            clamped.$4 != radiusY;
        return VectorMaskShape.ellipse(
          id: id,
          centerX: clamped.$1,
          centerY: clamped.$2,
          radiusX: clamped.$3,
          radiusY: clamped.$4,
          rotationDeg: rotationDeg,
          feather: feather,
          expansion: expansion,
          opacity: opacity,
          invert: invert,
          clampedToFrame: clampedToFrame || changed,
        );
      case VectorMaskKind.cubicBezierPath:
        final clampedKnots = [for (final k in knots) k.clampedToUnitFrame()];
        final changed = [
          for (var i = 0; i < knots.length; i++) knots[i] != clampedKnots[i],
        ].any((v) => v);
        return VectorMaskShape.cubicBezierPath(
          id: id,
          knots: clampedKnots,
          feather: feather,
          expansion: expansion,
          opacity: opacity,
          invert: invert,
          clampedToFrame: clampedToFrame || changed,
        );
    }
  }

  /// Apply a reference-relative translate / scale / rotate used by
  /// [TrackedMaskPlanner]. Scale is applied in frame axes around
  /// [originX], [originY], then rotation, then translation to [newCenterX],
  /// [newCenterY]. Radii and rectangle size stay positive.
  VectorMaskShape transformed({
    required double originX,
    required double originY,
    required double newCenterX,
    required double newCenterY,
    required double scaleX,
    required double scaleY,
    double rotationDeg = 0,
  }) {
    finite(originX, 'originX');
    finite(originY, 'originY');
    finite(newCenterX, 'newCenterX');
    finite(newCenterY, 'newCenterY');
    finite(scaleX, 'scaleX');
    finite(scaleY, 'scaleY');
    finite(rotationDeg, 'rotationDeg');
    if (scaleX <= 0 || scaleY <= 0) {
      throw ArgumentError('scaleX and scaleY must be > 0');
    }
    MotionPoint mapPoint(MotionPoint p) {
      final dx = (p.x - originX) * scaleX;
      final dy = (p.y - originY) * scaleY;
      final mapped = _rotate(dx, dy, rotationDeg);
      return MotionPoint(newCenterX + mapped.$1, newCenterY + mapped.$2);
    }

    switch (kind) {
      case VectorMaskKind.rectangle:
        final c = mapPoint(MotionPoint(centerX, centerY));
        return VectorMaskShape.rectangleFromCenter(
          id: id,
          centerX: c.x,
          centerY: c.y,
          width: width * scaleX,
          height: height * scaleY,
          rotationDeg: this.rotationDeg + rotationDeg,
          cornerRadius: cornerRadius * math.min(scaleX, scaleY),
          feather: feather * math.min(scaleX, scaleY),
          expansion: expansion * math.min(scaleX, scaleY),
          opacity: opacity,
          invert: invert,
        );
      case VectorMaskKind.ellipse:
        final c = mapPoint(MotionPoint(centerX, centerY));
        return VectorMaskShape.ellipse(
          id: id,
          centerX: c.x,
          centerY: c.y,
          radiusX: radiusX * scaleX,
          radiusY: radiusY * scaleY,
          rotationDeg: this.rotationDeg + rotationDeg,
          feather: feather * math.min(scaleX, scaleY),
          expansion: expansion * math.min(scaleX, scaleY),
          opacity: opacity,
          invert: invert,
        );
      case VectorMaskKind.cubicBezierPath:
        return VectorMaskShape.cubicBezierPath(
          id: id,
          knots: [for (final k in knots) k.mapped(mapPoint)],
          feather: feather * math.min(scaleX, scaleY),
          expansion: expansion * math.min(scaleX, scaleY),
          opacity: opacity,
          invert: invert,
        );
    }
  }

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{
      'version': 1,
      'id': id,
      'kind': kind.name,
      'feather': feather,
      'expansion': expansion,
      'opacity': opacity,
      'invert': invert,
      'clampedToFrame': clampedToFrame,
    };
    switch (kind) {
      case VectorMaskKind.rectangle:
        json.addAll({
          'x': x,
          'y': y,
          'width': width,
          'height': height,
          'rotationDeg': rotationDeg,
          'cornerRadius': cornerRadius,
        });
      case VectorMaskKind.ellipse:
        json.addAll({
          'centerX': centerX,
          'centerY': centerY,
          'radiusX': radiusX,
          'radiusY': radiusY,
          'rotationDeg': rotationDeg,
        });
      case VectorMaskKind.cubicBezierPath:
        json['knots'] = [for (final k in knots) k.toJson()];
    }
    return json;
  }

  factory VectorMaskShape.fromJson(Map<String, dynamic> json) {
    version(json);
    final kind = VectorMaskKind.values.byName(json['kind'] as String);
    final id = json['id'] as String;
    final feather = number(json['feather']);
    final expansion = number(json['expansion']);
    final opacity = number(json['opacity']);
    final invert = json['invert'] as bool;
    final clamped = json['clampedToFrame'] as bool? ?? false;
    return switch (kind) {
      VectorMaskKind.rectangle => VectorMaskShape.rectangle(
        id: id,
        x: number(json['x']),
        y: number(json['y']),
        width: number(json['width']),
        height: number(json['height']),
        rotationDeg: json['rotationDeg'] == null
            ? 0
            : number(json['rotationDeg']),
        cornerRadius: json['cornerRadius'] == null
            ? 0
            : number(json['cornerRadius']),
        feather: feather,
        expansion: expansion,
        opacity: opacity,
        invert: invert,
        clampedToFrame: clamped,
      ),
      VectorMaskKind.ellipse => VectorMaskShape.ellipse(
        id: id,
        centerX: number(json['centerX']),
        centerY: number(json['centerY']),
        radiusX: number(json['radiusX']),
        radiusY: number(json['radiusY']),
        rotationDeg: json['rotationDeg'] == null
            ? 0
            : number(json['rotationDeg']),
        feather: feather,
        expansion: expansion,
        opacity: opacity,
        invert: invert,
        clampedToFrame: clamped,
      ),
      VectorMaskKind.cubicBezierPath => VectorMaskShape.cubicBezierPath(
        id: id,
        knots: (json['knots'] as List).map(BezierKnot.fromJson).toList(),
        feather: feather,
        expansion: expansion,
        opacity: opacity,
        invert: invert,
        clampedToFrame: clamped,
      ),
    };
  }

  @override
  bool operator ==(Object other) {
    if (other is! VectorMaskShape) return false;
    if (id != other.id ||
        kind != other.kind ||
        feather != other.feather ||
        expansion != other.expansion ||
        opacity != other.opacity ||
        invert != other.invert ||
        clampedToFrame != other.clampedToFrame ||
        rotationDeg != other.rotationDeg) {
      return false;
    }
    return switch (kind) {
      VectorMaskKind.rectangle =>
        x == other.x &&
            y == other.y &&
            width == other.width &&
            height == other.height &&
            cornerRadius == other.cornerRadius,
      VectorMaskKind.ellipse =>
        centerX == other.centerX &&
            centerY == other.centerY &&
            radiusX == other.radiusX &&
            radiusY == other.radiusY,
      VectorMaskKind.cubicBezierPath => _listEquals(knots, other.knots),
    };
  }

  @override
  int get hashCode => switch (kind) {
    VectorMaskKind.rectangle => Object.hash(
      id,
      kind,
      feather,
      expansion,
      opacity,
      invert,
      clampedToFrame,
      x,
      y,
      width,
      height,
      rotationDeg,
      cornerRadius,
    ),
    VectorMaskKind.ellipse => Object.hash(
      id,
      kind,
      feather,
      expansion,
      opacity,
      invert,
      clampedToFrame,
      centerX,
      centerY,
      radiusX,
      radiusY,
      rotationDeg,
    ),
    VectorMaskKind.cubicBezierPath => Object.hash(
      id,
      kind,
      feather,
      expansion,
      opacity,
      invert,
      clampedToFrame,
      Object.hashAll(knots),
    ),
  };

  double _rawSignedDistance(double px, double py) {
    switch (kind) {
      case VectorMaskKind.rectangle:
        final local = _rotate(px - centerX, py - centerY, -rotationDeg);
        return _roundedBoxDistance(
          local.$1,
          local.$2,
          width / 2,
          height / 2,
          cornerRadius,
        );
      case VectorMaskKind.ellipse:
        final local = _rotate(px - centerX, py - centerY, -rotationDeg);
        return _ellipseDistance(local.$1, local.$2, radiusX, radiusY);
      case VectorMaskKind.cubicBezierPath:
        return _polylineDistance(px, py, _polyline);
    }
  }

  NormalizedBox _geometryBox() {
    switch (kind) {
      case VectorMaskKind.rectangle:
        return _orientedRectBox(centerX, centerY, width, height, rotationDeg);
      case VectorMaskKind.ellipse:
        return _orientedEllipseBox(
          centerX,
          centerY,
          radiusX,
          radiusY,
          rotationDeg,
        );
      case VectorMaskKind.cubicBezierPath:
        return _pointsBox([
          ..._polyline,
          for (final k in knots) ...[k.anchor, k.handleIn, k.handleOut],
        ]);
    }
  }
}

double _featherCoverage(double distance, double feather) {
  if (feather == 0) return distance <= 0 ? 1.0 : 0.0;
  final u = (0.5 - distance / feather).clamp(0.0, 1.0).toDouble();
  return u * u * (3 - 2 * u);
}

(double, double) _rotate(double x, double y, double degrees) {
  if (degrees == 0) return (x, y);
  final rad = degrees * math.pi / 180;
  final c = math.cos(rad), s = math.sin(rad);
  return (x * c - y * s, x * s + y * c);
}

double _roundedBoxDistance(
  double px,
  double py,
  double hx,
  double hy,
  double radius,
) {
  final r = radius.clamp(0.0, math.min(hx, hy)).toDouble();
  final qx = px.abs() - hx + r;
  final qy = py.abs() - hy + r;
  final ox = math.max(qx, 0.0);
  final oy = math.max(qy, 0.0);
  return math.sqrt(ox * ox + oy * oy) + math.min(math.max(qx, qy), 0.0) - r;
}

/// First-order ellipse signed-distance approximation, consistent with the
/// existing [ShapeMask] ellipse coverage contract.
double _ellipseDistance(double px, double py, double rx, double ry) {
  final nx = px / rx, ny = py / ry;
  final k = math.sqrt(nx * nx + ny * ny);
  if (k == 0) return -math.min(rx, ry);
  return (k - 1) * math.min(rx, ry);
}

double _polylineDistance(double px, double py, List<MotionPoint> vertices) {
  if (vertices.length < 3) return double.infinity;
  var inside = false, distance = double.infinity;
  for (var i = 0, j = vertices.length - 1; i < vertices.length; j = i++) {
    final a = vertices[i], b = vertices[j];
    if ((a.y > py) != (b.y > py) &&
        px < (b.x - a.x) * (py - a.y) / (b.y - a.y) + a.x) {
      inside = !inside;
    }
    final vx = b.x - a.x, vy = b.y - a.y, len = vx * vx + vy * vy;
    final t = len == 0 ? 0.0 : ((px - a.x) * vx + (py - a.y) * vy) / len;
    final q = t.clamp(0.0, 1.0).toDouble();
    final ex = px - a.x - q * vx, ey = py - a.y - q * vy;
    distance = math.min(distance, math.sqrt(ex * ex + ey * ey));
  }
  return inside ? -distance : distance;
}

List<MotionPoint> _polylineFor(VectorMaskKind kind, List<BezierKnot> knots) {
  if (kind != VectorMaskKind.cubicBezierPath) return const [];
  final samples = <MotionPoint>[];
  for (var i = 0; i < knots.length; i++) {
    final a = knots[i];
    final b = knots[(i + 1) % knots.length];
    for (var s = 0; s < kCubicBezierSamplesPerSegment; s++) {
      final t = s / kCubicBezierSamplesPerSegment;
      samples.add(_cubicPoint(a.anchor, a.handleOut, b.handleIn, b.anchor, t));
    }
  }
  return List.unmodifiable(samples);
}

MotionPoint _cubicPoint(
  MotionPoint p0,
  MotionPoint p1,
  MotionPoint p2,
  MotionPoint p3,
  double t,
) {
  final u = 1 - t;
  final uu = u * u, tt = t * t;
  final a = uu * u, b = 3 * uu * t, c = 3 * u * tt, d = tt * t;
  return MotionPoint(
    a * p0.x + b * p1.x + c * p2.x + d * p3.x,
    a * p0.y + b * p1.y + c * p2.y + d * p3.y,
  );
}

NormalizedBox _anchorBox(List<BezierKnot> knots) {
  if (knots.isEmpty) return NormalizedBox.empty;
  return _pointsBox([
    for (final k in knots) ...[k.anchor, k.handleIn, k.handleOut],
  ]);
}

NormalizedBox _pointsBox(List<MotionPoint> points) {
  if (points.isEmpty) return NormalizedBox.empty;
  var left = points.first.x, top = points.first.y;
  var right = left, bottom = top;
  for (final p in points) {
    if (p.x < left) left = p.x;
    if (p.y < top) top = p.y;
    if (p.x > right) right = p.x;
    if (p.y > bottom) bottom = p.y;
  }
  return NormalizedBox.fromLTRB(left, top, right, bottom);
}

NormalizedBox _orientedRectBox(
  double cx,
  double cy,
  double width,
  double height,
  double rotationDeg,
) {
  final hx = width / 2, hy = height / 2;
  final corners = [
    _rotate(-hx, -hy, rotationDeg),
    _rotate(hx, -hy, rotationDeg),
    _rotate(hx, hy, rotationDeg),
    _rotate(-hx, hy, rotationDeg),
  ];
  var left = cx + corners.first.$1, top = cy + corners.first.$2;
  var right = left, bottom = top;
  for (final c in corners) {
    final px = cx + c.$1, py = cy + c.$2;
    if (px < left) left = px;
    if (py < top) top = py;
    if (px > right) right = px;
    if (py > bottom) bottom = py;
  }
  return NormalizedBox.fromLTRB(left, top, right, bottom);
}

NormalizedBox _orientedEllipseBox(
  double cx,
  double cy,
  double rx,
  double ry,
  double rotationDeg,
) {
  final rad = rotationDeg * math.pi / 180;
  final c = math.cos(rad), s = math.sin(rad);
  final extentX = math.sqrt(rx * rx * c * c + ry * ry * s * s);
  final extentY = math.sqrt(rx * rx * s * s + ry * ry * c * c);
  return NormalizedBox.fromLTRB(
    cx - extentX,
    cy - extentY,
    cx + extentX,
    cy + extentY,
  );
}

(double, double, double, double) _clampRect(
  double x,
  double y,
  double width,
  double height,
) {
  var left = x, top = y, w = width, h = height;
  if (w < 0) {
    left += w;
    w = -w;
  }
  if (h < 0) {
    top += h;
    h = -h;
  }
  var right = left + w, bottom = top + h;
  var cLeft = left.clamp(0.0, 1.0).toDouble();
  var cTop = top.clamp(0.0, 1.0).toDouble();
  var cRight = right.clamp(0.0, 1.0).toDouble();
  var cBottom = bottom.clamp(0.0, 1.0).toDouble();
  var cw = cRight - cLeft, ch = cBottom - cTop;
  const eps = 1e-9;
  if (cw <= 0) {
    if (right <= 0) {
      cLeft = 0;
      cRight = eps;
    } else {
      cLeft = 1 - eps;
      cRight = 1;
    }
    cw = eps;
  }
  if (ch <= 0) {
    if (bottom <= 0) {
      cTop = 0;
      cBottom = eps;
    } else {
      cTop = 1 - eps;
      cBottom = 1;
    }
    ch = eps;
  }
  return (cLeft, cTop, cw, ch);
}

(double, double, double, double) _clampEllipse(
  double cx,
  double cy,
  double rx,
  double ry,
) {
  const eps = 1e-9;
  final ncx = cx.clamp(0.0, 1.0).toDouble();
  final ncy = cy.clamp(0.0, 1.0).toDouble();
  var nrx = math.min(rx, math.min(ncx, 1 - ncx));
  var nry = math.min(ry, math.min(ncy, 1 - ncy));
  if (nrx <= 0) nrx = eps;
  if (nry <= 0) nry = eps;
  return (ncx, ncy, nrx, nry);
}

bool _listEquals(List<BezierKnot> a, List<BezierKnot> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
