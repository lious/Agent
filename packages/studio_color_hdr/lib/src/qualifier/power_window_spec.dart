import 'dart:math' as math;

import 'qualifier_codes.dart';
import 'qualifier_validate.dart';

/// Power Window shape family, stored under the JSON key `type`.
enum PowerWindowType {
  /// Circular / elliptical window.
  circle,

  /// Half-plane with a feathered linear ramp along the boundary normal.
  linearGradient,

  /// Closed polygon of at least three vertices.
  polygon,
}

/// Immutable normalized-image vertex used by [PowerWindowType.polygon].
final class PowerWindowVertex {
  factory PowerWindowVertex({required double x, required double y}) {
    requireFiniteNumber(x, 'x', code: powerWindowInvalid);
    requireFiniteNumber(y, 'y', code: powerWindowInvalid);
    return PowerWindowVertex._(x: x, y: y);
  }

  const PowerWindowVertex._({required this.x, required this.y});

  final double x;
  final double y;

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  factory PowerWindowVertex.fromJson(
    Map<String, dynamic> json, {
    String path = '',
  }) {
    final prefix = path.isEmpty ? '' : '$path.';
    return PowerWindowVertex(
      x: requireFinite(json['x'], '${prefix}x', code: powerWindowInvalid),
      y: requireFinite(json['y'], '${prefix}y', code: powerWindowInvalid),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PowerWindowVertex && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// Normalized `[0, 1] × [0, 1]` Power Window with feather, aspect, and
/// rotation. [evaluatePoint] is deterministic and returns a mask alpha
/// in `[0, 1]`.
///
/// Coordinate convention: +X is right, +Y is up in value (the same
/// numeric axes as the normalized frame). Rotation is counterclockwise
/// from +X, in degrees.
///
/// For [PowerWindowType.circle], [radius] is the unstretched Y radius;
/// [aspectRatio] (`width / height`, default `1`) widens the ellipse
/// along local X before [rotationDeg] is applied. Feather is measured
/// in the same stretched local units as [radius].
///
/// For [PowerWindowType.linearGradient], [rotationDeg] is the angle of
/// the **boundary normal pointing toward the decay side**. The boundary
/// passes through `([centerX], [centerY])`. On the keep side (signed
/// distance `<= 0`) the alpha is `1`; across [feather] along the
/// (aspect-scaled) normal it falls to `0`.
///
/// For [PowerWindowType.polygon], [vertices] are rest-pose positions.
/// They are first stretched by [aspectRatio] about the pivot and then
/// rotated by [rotationDeg]. Feather is an outward distance in
/// normalized image space.
///
/// Web-safe: no `dart:io`.
final class PowerWindowSpec {
  factory PowerWindowSpec({
    required PowerWindowType type,
    required double centerX,
    required double centerY,
    double radius = 0.25,
    double aspectRatio = 1,
    double rotationDeg = 0,
    double feather = 0,
    bool invert = false,
    List<PowerWindowVertex> vertices = const [],
  }) {
    requireFiniteNumber(centerX, 'centerX', code: powerWindowInvalid);
    requireFiniteNumber(centerY, 'centerY', code: powerWindowInvalid);
    requirePositive(aspectRatio, 'aspectRatio', code: powerWindowInvalid);
    requireFiniteNumber(rotationDeg, 'rotationDeg', code: powerWindowInvalid);
    requireNonNegative(feather, 'feather', code: powerWindowInvalid);
    final copied = List<PowerWindowVertex>.unmodifiable(vertices);
    switch (type) {
      case PowerWindowType.circle:
        requirePositive(radius, 'radius', code: powerWindowInvalid);
      case PowerWindowType.linearGradient:
        requireFiniteNumber(radius, 'radius', code: powerWindowInvalid);
      case PowerWindowType.polygon:
        if (copied.length < 3) {
          throwInvalid(powerWindowInvalid, 'vertices');
        }
    }
    return PowerWindowSpec._(
      type: type,
      centerX: centerX,
      centerY: centerY,
      radius: radius,
      aspectRatio: aspectRatio,
      rotationDeg: rotationDeg,
      feather: feather,
      invert: invert,
      vertices: copied,
    );
  }

  factory PowerWindowSpec.circle({
    required double centerX,
    required double centerY,
    required double radius,
    double aspectRatio = 1,
    double rotationDeg = 0,
    double feather = 0,
    bool invert = false,
  }) => PowerWindowSpec(
    type: PowerWindowType.circle,
    centerX: centerX,
    centerY: centerY,
    radius: radius,
    aspectRatio: aspectRatio,
    rotationDeg: rotationDeg,
    feather: feather,
    invert: invert,
  );

  factory PowerWindowSpec.linearGradient({
    required double centerX,
    required double centerY,
    double aspectRatio = 1,
    double rotationDeg = 0,
    double feather = 0,
    bool invert = false,
  }) => PowerWindowSpec(
    type: PowerWindowType.linearGradient,
    centerX: centerX,
    centerY: centerY,
    radius: 0,
    aspectRatio: aspectRatio,
    rotationDeg: rotationDeg,
    feather: feather,
    invert: invert,
  );

  factory PowerWindowSpec.polygon({
    required List<PowerWindowVertex> vertices,
    double? centerX,
    double? centerY,
    double aspectRatio = 1,
    double rotationDeg = 0,
    double feather = 0,
    bool invert = false,
  }) {
    if (vertices.length < 3) {
      throwInvalid(powerWindowInvalid, 'vertices');
    }
    final pivot = _polygonPivot(vertices, centerX, centerY);
    return PowerWindowSpec(
      type: PowerWindowType.polygon,
      centerX: pivot.$1,
      centerY: pivot.$2,
      radius: 0,
      aspectRatio: aspectRatio,
      rotationDeg: rotationDeg,
      feather: feather,
      invert: invert,
      vertices: vertices,
    );
  }

  const PowerWindowSpec._({
    required this.type,
    required this.centerX,
    required this.centerY,
    required this.radius,
    required this.aspectRatio,
    required this.rotationDeg,
    required this.feather,
    required this.invert,
    required this.vertices,
  });

  final PowerWindowType type;
  final double centerX;
  final double centerY;

  /// Unstretched Y radius for [PowerWindowType.circle]; ignored otherwise.
  final double radius;
  final double aspectRatio;
  final double rotationDeg;
  final double feather;
  final bool invert;

  /// Rest-pose polygon vertices. Empty for non-polygon types.
  final List<PowerWindowVertex> vertices;

  /// Mask alpha in `[0, 1]` at a normalized-image point. Non-finite
  /// coordinates throw.
  double evaluatePoint(double x, double y) {
    requireFiniteNumber(x, 'x', code: powerWindowInvalid);
    requireFiniteNumber(y, 'y', code: powerWindowInvalid);
    final raw = switch (type) {
      PowerWindowType.circle => _evaluateCircle(x, y),
      PowerWindowType.linearGradient => _evaluateLinear(x, y),
      PowerWindowType.polygon => _evaluatePolygon(x, y),
    };
    final alpha = invert ? 1.0 - raw : raw;
    return clampUnit(alpha);
  }

  double _evaluateCircle(double x, double y) {
    final local = _toLocal(x, y);
    final distance = math.sqrt(local.$1 * local.$1 + local.$2 * local.$2);
    return _featherFromDistance(distance - radius);
  }

  double _evaluateLinear(double x, double y) {
    final local = _toLocal(x, y);
    return _featherFromDistance(local.$1);
  }

  double _evaluatePolygon(double x, double y) {
    final world = _worldVertices();
    final inside = _pointInPolygon(x, y, world);
    final distance = _distanceToEdges(x, y, world);
    if (inside) return 1.0;
    return _featherFromDistance(distance);
  }

  /// Signed exterior distance: `<= 0` is fully inside / on the keep
  /// side; `>= feather` is fully outside.
  double _featherFromDistance(double signedExterior) {
    if (signedExterior <= 0.0) return 1.0;
    if (feather <= 0.0 || signedExterior >= feather) return 0.0;
    return clampUnit(1.0 - signedExterior / feather);
  }

  /// Translate to the pivot, rotate by `-rotationDeg`, then compress
  /// local X by [aspectRatio] so values `> 1` widen the shape.
  (double, double) _toLocal(double x, double y) {
    final dx = x - centerX;
    final dy = y - centerY;
    final radians = -rotationDeg * math.pi / 180.0;
    final cos = math.cos(radians);
    final sin = math.sin(radians);
    final rx = dx * cos - dy * sin;
    final ry = dx * sin + dy * cos;
    return (rx / aspectRatio, ry);
  }

  List<PowerWindowVertex> _worldVertices() {
    final radians = rotationDeg * math.pi / 180.0;
    final cos = math.cos(radians);
    final sin = math.sin(radians);
    return [
      for (final vertex in vertices)
        PowerWindowVertex._(
          x:
              centerX +
              (vertex.x - centerX) * aspectRatio * cos -
              (vertex.y - centerY) * sin,
          y:
              centerY +
              (vertex.x - centerX) * aspectRatio * sin +
              (vertex.y - centerY) * cos,
        ),
    ];
  }

  static (double, double) _polygonPivot(
    List<PowerWindowVertex> vertices,
    double? centerX,
    double? centerY,
  ) {
    if (centerX != null && centerY != null) {
      requireFiniteNumber(centerX, 'centerX', code: powerWindowInvalid);
      requireFiniteNumber(centerY, 'centerY', code: powerWindowInvalid);
      return (centerX, centerY);
    }
    if (centerX != null) {
      requireFiniteNumber(centerX, 'centerX', code: powerWindowInvalid);
    }
    if (centerY != null) {
      requireFiniteNumber(centerY, 'centerY', code: powerWindowInvalid);
    }
    var sumX = 0.0;
    var sumY = 0.0;
    for (final vertex in vertices) {
      sumX += vertex.x;
      sumY += vertex.y;
    }
    final count = vertices.length.toDouble();
    return (centerX ?? (sumX / count), centerY ?? (sumY / count));
  }

  static bool _pointInPolygon(
    double x,
    double y,
    List<PowerWindowVertex> poly,
  ) {
    var inside = false;
    var j = poly.length - 1;
    for (var i = 0; i < poly.length; i++) {
      final vi = poly[i];
      final vj = poly[j];
      final intersects =
          (vi.y > y) != (vj.y > y) &&
          x < (vj.x - vi.x) * (y - vi.y) / (vj.y - vi.y) + vi.x;
      if (intersects) inside = !inside;
      j = i;
    }
    return inside;
  }

  static double _distanceToEdges(
    double x,
    double y,
    List<PowerWindowVertex> poly,
  ) {
    var best = double.infinity;
    var j = poly.length - 1;
    for (var i = 0; i < poly.length; i++) {
      final d = _distanceToSegment(
        x,
        y,
        poly[j].x,
        poly[j].y,
        poly[i].x,
        poly[i].y,
      );
      if (d < best) best = d;
      j = i;
    }
    return best;
  }

  static double _distanceToSegment(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final dx = bx - ax;
    final dy = by - ay;
    final length2 = dx * dx + dy * dy;
    if (length2 <= 0.0) {
      return math.sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay));
    }
    var t = ((px - ax) * dx + (py - ay) * dy) / length2;
    t = t.clamp(0.0, 1.0);
    final qx = ax + t * dx;
    final qy = ay + t * dy;
    return math.sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy));
  }

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{
      'type': type.name,
      'centerX': centerX,
      'centerY': centerY,
      'aspectRatio': aspectRatio,
      'rotationDeg': rotationDeg,
      'feather': feather,
      'invert': invert,
    };
    if (type == PowerWindowType.circle) {
      json['radius'] = radius;
    }
    if (type == PowerWindowType.polygon) {
      json['vertices'] = [for (final vertex in vertices) vertex.toJson()];
    }
    return json;
  }

  factory PowerWindowSpec.fromJson(Map<String, dynamic> json) {
    final type = requireEnum(
      json['type'],
      'type',
      PowerWindowType.values,
      code: powerWindowInvalid,
    );
    final verticesJson = json['vertices'];
    final vertices = <PowerWindowVertex>[];
    if (verticesJson != null) {
      final list = requireList(
        verticesJson,
        'vertices',
        code: powerWindowInvalid,
      );
      for (var i = 0; i < list.length; i++) {
        final item = requireObject(
          list[i],
          'vertices[$i]',
          code: powerWindowInvalid,
        );
        vertices.add(PowerWindowVertex.fromJson(item, path: 'vertices[$i]'));
      }
    }
    return PowerWindowSpec(
      type: type,
      centerX: requireFinite(
        json['centerX'],
        'centerX',
        code: powerWindowInvalid,
      ),
      centerY: requireFinite(
        json['centerY'],
        'centerY',
        code: powerWindowInvalid,
      ),
      radius: json.containsKey('radius')
          ? requireFinite(json['radius'], 'radius', code: powerWindowInvalid)
          : (type == PowerWindowType.circle ? double.nan : 0),
      aspectRatio: json.containsKey('aspectRatio')
          ? requireFinite(
              json['aspectRatio'],
              'aspectRatio',
              code: powerWindowInvalid,
            )
          : 1,
      rotationDeg: json.containsKey('rotationDeg')
          ? requireFinite(
              json['rotationDeg'],
              'rotationDeg',
              code: powerWindowInvalid,
            )
          : 0,
      feather: json.containsKey('feather')
          ? requireFinite(json['feather'], 'feather', code: powerWindowInvalid)
          : 0,
      invert: json['invert'] == true,
      vertices: vertices,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PowerWindowSpec &&
      other.type == type &&
      other.centerX == centerX &&
      other.centerY == centerY &&
      other.radius == radius &&
      other.aspectRatio == aspectRatio &&
      other.rotationDeg == rotationDeg &&
      other.feather == feather &&
      other.invert == invert &&
      _verticesEqual(other.vertices, vertices);

  @override
  int get hashCode => Object.hash(
    type,
    centerX,
    centerY,
    radius,
    aspectRatio,
    rotationDeg,
    feather,
    invert,
    Object.hashAll(vertices),
  );

  static bool _verticesEqual(
    List<PowerWindowVertex> a,
    List<PowerWindowVertex> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
