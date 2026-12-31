import 'package:studio_contracts/studio_contracts.dart';

import 'speed_curve.dart';
import 'time.dart';

const retimeInterpUnsupported = 'RETIME_INTERP_UNSUPPORTED';
const retimeDirectionUnsupported = 'RETIME_DIRECTION_UNSUPPORTED';
const retimeNonMonotone = 'RETIME_NON_MONOTONE';
const retimeEndpointMismatch = 'RETIME_ENDPOINT_MISMATCH';

/// A strictly increasing TimeMap knot. [u] is clip-local time; [v] is the
/// source offset relative to `sourceRange.start`.
final class RetimeKnot {
  RetimeKnot(this.u, this.v);
  final Q u, v;

  Map<String, Object> toJson() => {'u': u.toJson(), 'v': v.toJson()};
}

/// P1 speed map: linear rate or piecewise-linear TimeMap. This is not a
/// playback qualifier (V-003) and does not default to optical-flow
/// interpolation. Freeze, reverse, and smooth curves stay phase-2 and
/// cannot be masqueraded as a positive rate.
final class RetimeMap {
  RetimeMap._({
    required this.kind,
    required this.rate,
    required List<RetimeKnot> knots,
    required this.interpolation,
  }) : knots = List.unmodifiable(knots);


  /// Parse clip `timeMap` (linear or piecewise). Unknown kinds / missing
  /// renderable knots refuse with [RETIME_RENDER_NOT_IMPLEMENTED] or
  /// [TIME_MAP_MISMATCH] — never invent curve coefficients.
  factory RetimeMap.fromClipTimeMap(Map clip) {
    final tm = clip['timeMap'];
    if (tm is! Map) {
      throw const StudioException('TIME_MAP_MISMATCH');
    }
    final kind = tm['kind'];
    final range = clip['timelineRange'];
    if (range is! Map) {
      throw const StudioException('TIME_MAP_MISMATCH', 'timelineRange');
    }
    final duration = Q.fromJson(range['duration']);
    if (kind == 'linear') {
      final rate = Q.fromJson(tm['rate']);
      if (rate <= Q.of(0)) {
        throw const StudioException('TIME_MAP_MISMATCH');
      }
      return RetimeMap.linear(rate: rate, duration: duration);
    }
    if (kind == 'piecewise') {
      final knotsRaw = tm['knots'];
      if (knotsRaw is! List || knotsRaw.length < 2) {
        throw const StudioException('RETIME_RENDER_NOT_IMPLEMENTED', 'knots');
      }
      final knots = <RetimeKnot>[
        for (final k in knotsRaw)
          if (k is Map)
            RetimeKnot(Q.fromJson(k['u']), Q.fromJson(k['v'])),
      ];
      if (knots.length < 2) {
        throw const StudioException('RETIME_RENDER_NOT_IMPLEMENTED', 'knots');
      }
      final interpolation = tm['interpolation'] is String
          ? tm['interpolation'] as String
          : 'linear';
      return RetimeMap.piecewise(
        knots: knots,
        interpolation: interpolation,
      );
    }
    // Speed curves / reverse / freeze stay refused.
    throw const StudioException('RETIME_RENDER_NOT_IMPLEMENTED');
  }

  factory RetimeMap.linear({required Q rate, required Q duration}) {
    if (rate <= Q.of(0) || duration <= Q.of(0)) {
      throw const StudioException('INVALID_RANGE', 'retime');
    }
    final sourceDuration = rate * duration;
    return RetimeMap._(
      kind: 'linear',
      rate: rate,
      knots: [RetimeKnot(Q.of(0), Q.of(0)), RetimeKnot(duration, sourceDuration)],
      interpolation: 'linear',
    );
  }

  factory RetimeMap.piecewise({
    required List<RetimeKnot> knots,
    String interpolation = 'linear',
    int direction = 1,
    String? interpMode,
  }) {
    if (direction != 1) {
      throw const StudioException(retimeDirectionUnsupported, 'direction');
    }
    if (interpMode != null && interpMode != 'linear') {
      throw StudioException(retimeInterpUnsupported, interpMode);
    }
    if (interpolation != 'linear') {
      throw StudioException(retimeInterpUnsupported, interpolation);
    }
    if (knots.length < 2) {
      throw const StudioException(retimeEndpointMismatch, 'knots');
    }
    if (knots.first.u != Q.of(0) || knots.first.v != Q.of(0)) {
      throw const StudioException(retimeEndpointMismatch, 'start');
    }
    for (var i = 1; i < knots.length; i++) {
      if (knots[i].u <= knots[i - 1].u || knots[i].v <= knots[i - 1].v) {
        throw const StudioException(retimeNonMonotone);
      }
    }
    final duration = knots.last.u;
    final sourceDuration = knots.last.v;
    if (duration <= Q.of(0) || sourceDuration <= Q.of(0)) {
      throw const StudioException('INVALID_RANGE', 'retime');
    }
    return RetimeMap._(
      kind: 'piecewise',
      rate: sourceDuration / duration,
      knots: knots,
      interpolation: 'linear',
    );
  }

  final String kind, interpolation;
  final Q rate;
  final List<RetimeKnot> knots;

  Q get duration => knots.last.u;
  Q get sourceDuration => knots.last.v;

  /// Source offset [v] for clip-local time [u]. Uses exact Q arithmetic,
  /// never a frame index.
  Q sourceAt(Q u) {
    if (u < Q.of(0) || u > duration) {
      throw const StudioException('INVALID_RANGE', 'sourceAt');
    }
    if (kind == 'linear') return rate * u;
    for (var i = 1; i < knots.length; i++) {
      final a = knots[i - 1], b = knots[i];
      if (u <= b.u) {
        if (u == a.u) return a.v;
        if (u == b.u) return b.v;
        return a.v + (u - a.u) * (b.v - a.v) / (b.u - a.u);
      }
    }
    return knots.last.v;
  }

  /// Inverse map [v] → clip-local [u] by segment bisection on v.
  /// Caption source anchors must use this, not [FrameRate.frameIndex].
  Q invert(Q v) {
    if (v < Q.of(0) || v > sourceDuration) {
      throw const StudioException('INVALID_RANGE', 'invert');
    }
    if (kind == 'linear') return v / rate;
    for (var i = 1; i < knots.length; i++) {
      final a = knots[i - 1], b = knots[i];
      if (v <= b.v) {
        if (v == a.v) return a.u;
        if (v == b.v) return b.u;
        return a.u + (v - a.v) * (b.u - a.u) / (b.v - a.v);
      }
    }
    return knots.last.u;
  }

  /// Split at clip-local [at], inserting the same mapping point on both
  /// sides. The right map restarts at (0,0) with source offsets relative
  /// to the new sourceRange.start.
  (RetimeMap, RetimeMap) split(Q at) {
    if (at <= Q.of(0) || at >= duration) {
      throw const StudioException('INVALID_RANGE', 'split');
    }
    final mid = sourceAt(at);
    final leftKnots = <RetimeKnot>[];
    for (final k in knots) {
      if (k.u < at) leftKnots.add(k);
      if (k.u == at) break;
    }
    leftKnots.add(RetimeKnot(at, mid));
    final rightKnots = <RetimeKnot>[RetimeKnot(Q.of(0), Q.of(0))];
    for (final k in knots) {
      if (k.u > at) {
        rightKnots.add(RetimeKnot(k.u - at, k.v - mid));
      }
    }
    if (rightKnots.last.u != duration - at) {
      rightKnots.add(RetimeKnot(duration - at, sourceDuration - mid));
    }
    return (
      RetimeMap.piecewise(knots: leftKnots),
      RetimeMap.piecewise(knots: rightKnots),
    );
  }

  /// Quantize [knots] into contiguous integer stereo-frame segments covering
  /// `[0, destFrames)` and monotonically spanning `[0, srcFrames]` using exact
  /// rational [Q] + [sampleIndex] (`Rounding.tiesToEven`).
  ///
  /// Serves as the single source of truth shared by `studio_media` and
  /// `studio_editor_ui` for piecewise WSOLA pitch-preserving time-scaling.
  List<
    ({
      int srcStartFrame,
      int srcEndFrame,
      int destStartFrame,
      int destEndFrame,
    })
  >
  toFrameSegments({
    required int srcFrames,
    required int destFrames,
    required int sampleRate,
  }) {
    if (destFrames <= 0 || srcFrames <= 0 || knots.length < 2) {
      return const [];
    }
    final m = knots.length - 1;
    final destB = List<int>.filled(m + 1, 0);
    final srcB = List<int>.filled(m + 1, 0);
    destB[0] = 0;
    destB[m] = destFrames;
    srcB[0] = 0;
    srcB[m] = srcFrames;
    for (var k = 1; k < m; k++) {
      destB[k] = sampleIndex(
        knots[k].u,
        sampleRate,
        Rounding.tiesToEven,
      ).toInt().clamp(destB[k - 1], destFrames);
      srcB[k] = sampleIndex(
        knots[k].v,
        sampleRate,
        Rounding.tiesToEven,
      ).toInt().clamp(srcB[k - 1], srcFrames);
    }
    return [
      for (var k = 0; k < m; k++)
        (
          srcStartFrame: srcB[k],
          srcEndFrame: srcB[k + 1],
          destStartFrame: destB[k],
          destEndFrame: destB[k + 1],
        ),
    ];
  }

  Map<String, Object?> toJson() => kind == 'linear'
      ? {'kind': 'linear', 'rate': rate.toJson()}
      : {
          'kind': 'piecewise',
          'interpolation': interpolation,
          'knots': [for (final k in knots) k.toJson()],
        };
}


/// Clip-local timeline offset → source offset via the same math surface
/// video and program audio must share (design 3.11 item 10 + G3 speed curve).
///
/// When [project] is provided and the clip has an admitted speedCurve effect,
/// uses [SpeedCurveMap.sourceAt] (clamped). Otherwise:
/// Linear keeps `rate * timelineLocal` without domain clamping so dissolve /
/// luma wipe can sample a clip slightly outside its half-open timeline range.
/// Piecewise clamps into the knot domain then uses [RetimeMap.sourceAt].
Q clipSourceOffsetAt(
  Map clip,
  Q timelineLocal, {
  Map<String, dynamic>? project,
}) {
  if (project != null) {
    final curve = speedCurveMapForClip(project, clip);
    if (curve != null) {
      var u = timelineLocal;
      if (u < Q.of(0)) u = Q.of(0);
      if (u > curve.duration) u = curve.duration;
      return curve.sourceAt(u);
    }
  }
  final map = RetimeMap.fromClipTimeMap(clip);
  if (map.kind == 'linear') {
    return map.rate * timelineLocal;
  }
  var u = timelineLocal;
  if (u < Q.of(0)) u = Q.of(0);
  if (u > map.duration) u = map.duration;
  return map.sourceAt(u);
}
