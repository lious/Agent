import 'dart:math' as math;

import 'json_values.dart';
import 'keyframes.dart';
import 'tracking.dart';

enum MaskShape { linear, rectangle, circle, ellipse, star, polygon }

enum MaskCombine { add, subtract, intersect, exclude }

/// Geometry and feather/expansion are normalized frame units; rotation degrees.
/// CPU point coverage is a deterministic reference, not a GPU raster backend.
final class ShapeMask {
  ShapeMask({
    required this.id,
    required this.shape,
    this.centerX = .5,
    this.centerY = .5,
    this.width = .5,
    this.height = .5,
    this.rotation = 0,
    this.feather = 0,
    this.invert = false,
    this.expansion = 0,
    this.opacity = 1,
    List<MotionPoint> polygon = const [],
    Map<String, KeyframeTrack> animation = const {},
    this.tracking,
  }) : polygon = List.unmodifiable(polygon),
       animation = Map.unmodifiable(animation) {
    if (id.isEmpty) throw ArgumentError('Empty mask id');
    for (final n in [
      centerX,
      centerY,
      width,
      height,
      rotation,
      feather,
      expansion,
      opacity,
    ]) {
      finite(n, 'mask value');
    }
    if (width <= 0 ||
        height <= 0 ||
        feather < 0 ||
        opacity < 0 ||
        opacity > 1 ||
        (shape == MaskShape.polygon && polygon.length < 3)) {
      throw ArgumentError('Invalid mask geometry');
    }
    const fields = {
      'centerX',
      'centerY',
      'width',
      'height',
      'rotation',
      'feather',
      'expansion',
      'opacity',
    };
    if (animation.keys.any((k) => !fields.contains(k))) {
      throw ArgumentError('Unknown animated mask field');
    }
  }
  final String id;
  final MaskShape shape;
  final double centerX,
      centerY,
      width,
      height,
      rotation,
      feather,
      expansion,
      opacity;
  final bool invert;

  /// Polygon vertices in local coordinates relative to center, typically ±.5.
  final List<MotionPoint> polygon;
  final Map<String, KeyframeTrack> animation;
  final MotionTrackPath? tracking;
  double coverageAt(double x, double y, {double time = 0}) {
    finite(x, 'x');
    finite(y, 'y');
    finite(time, 'time');
    double value(String name, double fallback) => animation.containsKey(name)
        ? const KeyframeEvaluator().evaluate(animation[name]!, time)
        : fallback;
    var cx = value('centerX', centerX),
        cy = value('centerY', centerY),
        angle = value('rotation', rotation);
    var w = value('width', width), h = value('height', height);
    if (w <= 0 || h <= 0) {
      throw StateError('Animated mask has non-positive dimensions');
    }
    final path = tracking;
    if (path != null) {
      final binding = path.evaluate(time);
      if (!binding.usable) return 0;
      // Center .5/.5 is the binding origin; explicit center shifts are offsets.
      cx += binding.sample.position.x - .5;
      cy += binding.sample.position.y - .5;
      angle += binding.sample.rotation;
      w *= binding.sample.scale;
      h *= binding.sample.scale;
    }
    final rad = -angle * math.pi / 180, dx = x - cx, dy = y - cy;
    final px = dx * math.cos(rad) - dy * math.sin(rad),
        py = dx * math.sin(rad) + dy * math.cos(rad);
    double polygonDistance(List<MotionPoint> vertices) {
      var inside = false, distance = double.infinity;
      for (var i = 0, j = vertices.length - 1; i < vertices.length; j = i++) {
        final a = vertices[i], b = vertices[j];
        if ((a.y > py) != (b.y > py) &&
            px < (b.x - a.x) * (py - a.y) / (b.y - a.y) + a.x) {
          inside = !inside;
        }
        final vx = b.x - a.x, vy = b.y - a.y, len = vx * vx + vy * vy;
        final t = len == 0 ? 0.0 : ((px - a.x) * vx + (py - a.y) * vy) / len;
        final q = t.clamp(0.0, 1.0),
            ex = px - a.x - q * vx,
            ey = py - a.y - q * vy;
        distance = math.min(distance, math.sqrt(ex * ex + ey * ey));
      }
      return inside ? -distance : distance;
    }

    final double distance;
    switch (shape) {
      case MaskShape.linear:
        distance = px;
      case MaskShape.rectangle:
        final qx = px.abs() - w / 2, qy = py.abs() - h / 2;
        distance =
            math.sqrt(
              math.pow(math.max(qx, 0), 2) + math.pow(math.max(qy, 0), 2),
            ) +
            math.min(math.max(qx, qy), 0);
      case MaskShape.circle:
        distance = math.sqrt(px * px + py * py) - math.min(w, h) / 2;
      case MaskShape.ellipse:
        distance =
            (math.sqrt(math.pow(px / (w / 2), 2) + math.pow(py / (h / 2), 2)) -
                1) *
            math.min(w, h) /
            2;
      case MaskShape.star:
        distance = polygonDistance([
          for (var i = 0; i < 10; i++)
            MotionPoint(
              math.cos(-math.pi / 2 + i * math.pi / 5) *
                  w /
                  2 *
                  (i.isEven ? 1 : .45),
              math.sin(-math.pi / 2 + i * math.pi / 5) *
                  h /
                  2 *
                  (i.isEven ? 1 : .45),
            ),
        ]);
      case MaskShape.polygon:
        distance = polygonDistance([
          for (final p in polygon) MotionPoint(p.x * w, p.y * h),
        ]);
    }
    final d = distance - value('expansion', expansion),
        f = value('feather', feather);
    if (f < 0) throw StateError('Animated feather is negative');
    final u = f == 0 ? (d <= 0 ? 1.0 : 0.0) : (.5 - d / f).clamp(0.0, 1.0);
    final alpha = f == 0 ? u : u * u * (3 - 2 * u);
    return (invert ? 1 - alpha : alpha) *
        value('opacity', opacity).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'id': id,
    'shape': shape.name,
    'centerX': centerX,
    'centerY': centerY,
    'width': width,
    'height': height,
    'rotation': rotation,
    'feather': feather,
    'invert': invert,
    'expansion': expansion,
    'opacity': opacity,
    'polygon': polygon.map((p) => p.toJson()).toList(),
    'animation': animation.map((k, v) => MapEntry(k, v.toJson())),
    'tracking': tracking?.toJson(),
  };
  factory ShapeMask.fromJson(Map<String, dynamic> j) {
    version(j);
    return ShapeMask(
      id: j['id'] as String,
      shape: MaskShape.values.byName(j['shape'] as String),
      centerX: number(j['centerX']),
      centerY: number(j['centerY']),
      width: number(j['width']),
      height: number(j['height']),
      rotation: number(j['rotation']),
      feather: number(j['feather']),
      invert: j['invert'] as bool,
      expansion: number(j['expansion']),
      opacity: number(j['opacity']),
      polygon: (j['polygon'] as List).map(MotionPoint.fromJson).toList(),
      animation: object(j['animation'])
          .map((k, v) => MapEntry(k, KeyframeTrack.fromJson(object(v)))),
      tracking: j['tracking'] == null
          ? null
          : MotionTrackPath.fromJson(object(j['tracking'])),
    );
  }
}

final class MaskStackEntry {
  const MaskStackEntry(this.mask, {this.combine = MaskCombine.add});
  final ShapeMask mask;
  final MaskCombine combine;
}

final class MaskStack {
  MaskStack(List<MaskStackEntry> entries)
    : entries = List.unmodifiable(entries);
  final List<MaskStackEntry> entries;
  double coverageAt(double x, double y, {double time = 0}) {
    var result = 0.0;
    for (final entry in entries) {
      final alpha = entry.mask.coverageAt(x, y, time: time);
      result = switch (entry.combine) {
        MaskCombine.add => result + alpha * (1 - result),
        MaskCombine.subtract => result * (1 - alpha),
        MaskCombine.intersect => result * alpha,
        MaskCombine.exclude => result * (1 - alpha) + alpha * (1 - result),
      };
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'entries': [
      for (final e in entries)
        {'combine': e.combine.name, 'mask': e.mask.toJson()},
    ],
  };
  factory MaskStack.fromJson(Map<String, dynamic> j) {
    version(j);
    return MaskStack(
      (j['entries'] as List).map((e) {
        final m = object(e);
        return MaskStackEntry(
          ShapeMask.fromJson(object(m['mask'])),
          combine: MaskCombine.values.byName(m['combine'] as String),
        );
      }).toList(),
    );
  }
}
