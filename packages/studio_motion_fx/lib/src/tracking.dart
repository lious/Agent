import 'dart:math' as math;

import 'json_values.dart';

enum MotionTrackKind { point, planar }

enum TrackingProvenance { manual, localPatch, localVision }

enum MotionBindingTarget { mask, sticker, text }

final class MotionPoint {
  MotionPoint(this.x, this.y) {
    finite(x, 'x');
    finite(y, 'y');
  }
  final double x, y;
  List<double> toJson() => [x, y];
  factory MotionPoint.fromJson(Object? j) {
    final l = j as List;
    if (l.length != 2) throw const FormatException('Invalid point');
    return MotionPoint(number(l[0]), number(l[1]));
  }
}

/// Coordinates are normalized frame coordinates. Planar samples supply four
/// observed corners; interpolation is a contract, not a homography solver.
final class MotionTrackSample {
  MotionTrackSample({
    required this.time,
    required this.position,
    this.rotation = 0,
    this.scale = 1,
    this.confidence = 1,
    this.occluded = false,
    List<MotionPoint> corners = const [],
  }) : corners = List.unmodifiable(corners) {
    finite(time, 'time');
    finite(rotation, 'rotation');
    finite(scale, 'scale');
    finite(confidence, 'confidence');
    if (time < 0 ||
        scale <= 0 ||
        confidence < 0 ||
        confidence > 1 ||
        (corners.isNotEmpty && corners.length != 4)) {
      throw ArgumentError('Invalid tracking sample');
    }
  }
  final double time, rotation, scale, confidence;
  final MotionPoint position;
  final bool occluded;
  final List<MotionPoint> corners;
  Map<String, dynamic> toJson() => {
    'time': time,
    'position': position.toJson(),
    'rotation': rotation,
    'scale': scale,
    'confidence': confidence,
    'occluded': occluded,
    'corners': corners.map((p) => p.toJson()).toList(),
  };
  factory MotionTrackSample.fromJson(Map<String, dynamic> j) =>
      MotionTrackSample(
        time: number(j['time']),
        position: MotionPoint.fromJson(j['position']),
        rotation: number(j['rotation']),
        scale: number(j['scale']),
        confidence: number(j['confidence']),
        occluded: j['occluded'] as bool,
        corners: (j['corners'] as List).map(MotionPoint.fromJson).toList(),
      );
}

final class MotionBindingResult {
  const MotionBindingResult({
    required this.sample,
    required this.usable,
    required this.extrapolated,
    required this.target,
  });
  final MotionTrackSample sample;
  final bool usable, extrapolated;
  final MotionBindingTarget target;
}

final class MotionTrackPath {
  MotionTrackPath({
    required List<MotionTrackSample> samples,
    this.kind = MotionTrackKind.point,
    this.provenance = TrackingProvenance.manual,
  }) : samples = List.unmodifiable(samples) {
    if (samples.isEmpty) throw ArgumentError('Empty path');
    for (var i = 0; i < samples.length; i++) {
      if (i > 0 && samples[i].time <= samples[i - 1].time) {
        throw ArgumentError('Unsorted samples');
      }
      if (kind == MotionTrackKind.planar && samples[i].corners.length != 4) {
        throw ArgumentError('Planar sample needs four observed corners');
      }
    }
  }
  final List<MotionTrackSample> samples;
  final MotionTrackKind kind;
  final TrackingProvenance provenance;
  bool get performsModelInference => false;
  MotionBindingResult evaluate(
    double time, {
    MotionBindingTarget target = MotionBindingTarget.mask,
    double offsetX = 0,
    double offsetY = 0,
    double minimumConfidence = .5,
  }) {
    finite(time, 'time');
    finite(offsetX, 'offsetX');
    finite(offsetY, 'offsetY');
    finite(minimumConfidence, 'minimumConfidence');
    if (minimumConfidence < 0 || minimumConfidence > 1) {
      throw ArgumentError('Invalid confidence threshold');
    }
    var a = samples.first, b = a;
    if (time >= samples.last.time) {
      a = samples.last;
      b = a;
    } else if (time > samples.first.time) {
      for (var i = 0; i < samples.length - 1; i++) {
        if (time == samples[i].time) {
          a = samples[i];
          b = a;
          break;
        }
        if (time < samples[i + 1].time) {
          a = samples[i];
          b = samples[i + 1];
          break;
        }
      }
    }
    final u = a.time == b.time
        ? 0.0
        : ((time - a.time) / (b.time - a.time)).clamp(0.0, 1.0);
    double mix(double x, double y) => x + (y - x) * u;
    final rotation = mix(a.rotation, b.rotation),
        scale = mix(a.scale, b.scale),
        rad = rotation * math.pi / 180;
    MotionPoint offset(MotionPoint p) => MotionPoint(
      p.x + (offsetX * math.cos(rad) - offsetY * math.sin(rad)) * scale,
      p.y + (offsetX * math.sin(rad) + offsetY * math.cos(rad)) * scale,
    );
    final confidence = math.min(a.confidence, b.confidence),
        occluded = a.occluded || b.occluded;
    final sample = MotionTrackSample(
      time: math.max(0, time),
      position: offset(
        MotionPoint(
          mix(a.position.x, b.position.x),
          mix(a.position.y, b.position.y),
        ),
      ),
      rotation: rotation,
      scale: scale,
      confidence: confidence,
      occluded: occluded,
      corners: kind == MotionTrackKind.planar
          ? [
              for (var i = 0; i < 4; i++)
                MotionPoint(
                  mix(a.corners[i].x, b.corners[i].x),
                  mix(a.corners[i].y, b.corners[i].y),
                ),
            ]
          : [],
    );
    final extrapolated = time < samples.first.time || time > samples.last.time;
    return MotionBindingResult(
      sample: sample,
      usable: !occluded && confidence >= minimumConfidence && !extrapolated,
      extrapolated: extrapolated,
      target: target,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'kind': kind.name,
    'provenance': provenance.name,
    'samples': samples.map((s) => s.toJson()).toList(),
  };
  factory MotionTrackPath.fromJson(Map<String, dynamic> j) {
    version(j);
    return MotionTrackPath(
      samples: (j['samples'] as List)
          .map((s) => MotionTrackSample.fromJson(object(s)))
          .toList(),
      kind: MotionTrackKind.values.byName(j['kind'] as String),
      provenance: TrackingProvenance.values.byName(j['provenance'] as String),
    );
  }
}

/// Already decoded luminance, supplied by caller. No synthetic observations.
final class LumaTrackingFrame {
  LumaTrackingFrame({
    required this.time,
    required this.width,
    required this.height,
    required List<double> luma,
  }) : luma = List.unmodifiable(luma) {
    finite(time, 'time');
    if (time < 0 ||
        width < 3 ||
        height < 3 ||
        luma.length != width * height ||
        luma.any((v) => !v.isFinite || v < 0 || v > 1)) {
      throw ArgumentError('Invalid luminance frame');
    }
  }
  final double time;
  final int width, height;
  final List<double> luma;
}

/// Bounded local exhaustive SSD patch matching. Not optical flow, segmentation,
/// video decoding or AI. Confidence uses texture-normalized SSD, NOT calibrated target accuracy.
final class LocalPatchTracker {
  const LocalPatchTracker({this.searchRadius = 4, this.patchRadius = 1});
  final int searchRadius, patchRadius;
  MotionTrackPath track(
    List<LumaTrackingFrame> frames, {
    required int startX,
    required int startY,
  }) {
    if (frames.isEmpty ||
        searchRadius < 0 ||
        searchRadius > 64 ||
        patchRadius < 1 ||
        patchRadius > 16) {
      throw ArgumentError('Invalid tracker bounds');
    }
    final first = frames.first,
        w = first.width,
        h = first.height,
        r = patchRadius;
    bool inside(int x, int y) => x >= r && y >= r && x < w - r && y < h - r;
    if (!inside(startX, startY)) throw ArgumentError('Patch outside frame');
    final patch = [
      for (var dy = -r; dy <= r; dy++)
        for (var dx = -r; dx <= r; dx++)
          first.luma[(startY + dy) * w + startX + dx],
    ];
    final mean = patch.reduce((a, b) => a + b) / patch.length;
    final textureEnergy =
        patch.fold<double>(0, (sum, v) => sum + (v - mean) * (v - mean)) /
        patch.length;
    final textured = textureEnergy > 1e-8;
    var x = startX, y = startY;
    final samples = <MotionTrackSample>[];
    for (var k = 0; k < frames.length; k++) {
      final frame = frames[k];
      if (frame.width != w ||
          frame.height != h ||
          (k > 0 && frame.time <= frames[k - 1].time)) {
        throw ArgumentError('Frame layout/times changed');
      }
      var error = double.infinity, bestX = x, bestY = y;
      if (k == 0) {
        error = 0;
      } else {
        for (
          var cy = math.max(r, y - searchRadius);
          cy <= math.min(h - r - 1, y + searchRadius);
          cy++
        ) {
          for (
            var cx = math.max(r, x - searchRadius);
            cx <= math.min(w - r - 1, x + searchRadius);
            cx++
          ) {
            var sum = 0.0;
            for (var dy = -r; dy <= r; dy++) {
              for (var dx = -r; dx <= r; dx++) {
                final d =
                    first.luma[(startY + dy) * w + startX + dx] -
                    frame.luma[(cy + dy) * w + cx + dx];
                sum += d * d;
              }
            }
            sum /= (2 * r + 1) * (2 * r + 1);
            if (sum < error ||
                (sum == error &&
                    (cx - x) * (cx - x) + (cy - y) * (cy - y) <
                        (bestX - x) * (bestX - x) +
                            (bestY - y) * (bestY - y))) {
              error = sum;
              bestX = cx;
              bestY = cy;
            }
          }
        }
      }
      x = bestX;
      y = bestY;
      final confidence = textured
          ? (1 - error / textureEnergy).clamp(0.0, 1.0)
          : 0.0;
      samples.add(
        MotionTrackSample(
          time: frame.time,
          position: MotionPoint(x / (w - 1), y / (h - 1)),
          confidence: confidence,
          occluded: confidence < .5,
        ),
      );
    }
    return MotionTrackPath(
      samples: samples,
      provenance: TrackingProvenance.localPatch,
    );
  }
}
