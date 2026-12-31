import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'time.dart';

/// Registered plugin studio.fx/speedCurve@1.0.0 (plan 2026-12-17 G3).
/// Clip-owned effect; does not extend TimeMap schema / user_version=9.
const speedCurveEffectType = 'studio.fx/speedCurve';
const speedCurvePluginVersion = '1.0.0';
const speedCurveRequiredFeature = 'studio.craft.speed-curve.v1';

/// Edit ops that need a constant linear rate refuse with this code on curve clips.
const speedCurveEditRequiresConstantRate =
    'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE';

const speedCurveMaxPoints = 64;
final speedCurveMinRate = Q.of(1, 4);
final speedCurveMaxRate = Q.of(4);

/// Fixed denominator for BigInt isqrt quantization of non-perfect-square
/// discriminants. Kept well below Q max (1e9) so follow-on arithmetic fits.
/// Never use `double.sqrt`.
const speedCurveSqrtPrecisionDenom = 1000000;

/// Integer square root (floor) via Newton iteration — pure BigInt, no double.
BigInt bigintIsqrt(BigInt n) {
  if (n.isNegative) {
    throw const StudioException('INVALID_RANGE', 'isqrt');
  }
  if (n < BigInt.two) return n;
  var x0 = n;
  var x1 = (n >> 1) + BigInt.one;
  while (x1 < x0) {
    x0 = x1;
    x1 = (x1 + n ~/ x1) >> 1;
  }
  return x0;
}

/// Deterministic Q square-root: `isqrt(n * P² / d) / P`, floor radicand.
/// Endpoints of perfect-square rationals reduce to exact values after gcd.
Q speedCurveSqrtQ(Q x) {
  if (x < Q.of(0)) {
    throw const StudioException('INVALID_RANGE', 'sqrt');
  }
  if (x == Q.of(0)) return Q.of(0);
  final P = BigInt.from(speedCurveSqrtPrecisionDenom);
  final radicand = (x.n * P * P) ~/ x.d;
  return Q(bigintIsqrt(radicand), P);
}

BigInt _divTiesToEven(BigInt num, BigInt den) {
  var d = den;
  var n = num;
  if (d.isNegative) {
    n = -n;
    d = -d;
  }
  var q = n ~/ d;
  var r = n.remainder(d);
  if (r.isNegative) {
    q -= BigInt.one;
    r += d;
  }
  if (r == BigInt.zero) return q;
  final cmp = (r * BigInt.two).compareTo(d);
  if (cmp > 0 || (cmp == 0 && q.isOdd)) return q + BigInt.one;
  return q;
}

/// Build a [Q] from an exact BigInt fraction. When the reduced denominator
/// exceeds Q's 1e9 cap (e.g. audio `du²` at 1/48000), quantize to the same
/// fixed-point denom used by [speedCurveSqrtQ] — pure BigInt, no double.
Q _qFromExact(BigInt num, BigInt den) {
  var n = num;
  var d = den;
  if (d == BigInt.zero) {
    throw const StudioException('TIME_DIVIDE_BY_ZERO');
  }
  if (d.isNegative) {
    n = -n;
    d = -d;
  }
  final g = n.gcd(d);
  n ~/= g;
  d ~/= g;
  if (n >= -(BigInt.one << 63) &&
      n <= maxI64 &&
      d <= BigInt.from(1000000000)) {
    return Q(n, d);
  }
  final P = BigInt.from(speedCurveSqrtPrecisionDenom);
  return Q(_divTiesToEven(n * P, d), P);
}

final class SpeedCurvePoint {
  const SpeedCurvePoint(this.u, this.rate);
  final Q u;
  final Q rate;

  Map<String, Object> toJson() => {'u': u.toJson(), 'rate': rate.toJson()};

  factory SpeedCurvePoint.fromJson(Map raw) => SpeedCurvePoint(
        Q.fromJson(Map<String, dynamic>.from(raw['u'] as Map)),
        Q.fromJson(Map<String, dynamic>.from(raw['rate'] as Map)),
      );
}

final class SpeedCurveMap {
  SpeedCurveMap._({
    required List<SpeedCurvePoint> points,
    required List<Q> sourceKnots,
  })  : points = List.unmodifiable(points),
        sourceKnots = List.unmodifiable(sourceKnots);

  factory SpeedCurveMap.fromPoints(List<SpeedCurvePoint> points) {
    _validatePoints(points);
    final sourceKnots = <Q>[Q.of(0)];
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final du = b.u - a.u;
      final dv = du * (a.rate + b.rate) / Q.of(2);
      sourceKnots.add(sourceKnots.last + dv);
    }
    return SpeedCurveMap._(points: points, sourceKnots: sourceKnots);
  }

  final List<SpeedCurvePoint> points;
  final List<Q> sourceKnots;

  Q get duration => points.last.u;
  Q get sourceDuration => sourceKnots.last;
  Q get averageRate => sourceDuration / duration;

  /// Clip-local timeline [u] → source offset [v]. Domain [0, duration].
  Q sourceAt(Q u) {
    if (u < Q.of(0) || u > duration) {
      throw const StudioException('INVALID_RANGE', 'sourceAt');
    }
    if (u == Q.of(0)) return Q.of(0);
    if (u == duration) return sourceDuration;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      if (u <= b.u) {
        if (u == a.u) return sourceKnots[i - 1];
        if (u == b.u) return sourceKnots[i];
        final du = u - a.u;
        final seg = b.u - a.u;
        final ds = b.rate - a.rate;
        if (ds == Q.of(0)) {
          // Constant-rate segment: exact linear, never forms du² (which can
          // overflow Q's denominator on small time bases such as 1/48000).
          return sourceKnots[i - 1] + du * a.rate;
        }
        // v = v_i + du*s_i + du²*ds/(2*seg) — combine in BigInt so audio
        // sample times (1/48000) never overflow Q's 1e9 denominator cap.
        final v0 = sourceKnots[i - 1];
        final linNum = du.n * a.rate.n;
        final linDen = du.d * a.rate.d;
        final quadNum = du.n * du.n * ds.n * seg.d;
        final quadDen = du.d * du.d * ds.d * BigInt.two * seg.n;
        final sumNum = v0.n * linDen * quadDen +
            linNum * v0.d * quadDen +
            quadNum * v0.d * linDen;
        final sumDen = v0.d * linDen * quadDen;
        return _qFromExact(sumNum, sumDen);
      }
    }
    return sourceDuration;
  }

  /// Inverse [v] → clip-local [u]. Uses BigInt isqrt on non-constant segments.
  Q invert(Q v) {
    if (v < Q.of(0) || v > sourceDuration) {
      throw const StudioException('INVALID_RANGE', 'invert');
    }
    if (v == Q.of(0)) return Q.of(0);
    if (v == sourceDuration) return duration;
    for (var i = 1; i < points.length; i++) {
      final v0 = sourceKnots[i - 1], v1 = sourceKnots[i];
      if (v <= v1) {
        if (v == v0) return points[i - 1].u;
        if (v == v1) return points[i].u;
        return _invertSegment(i, v);
      }
    }
    return duration;
  }

  Q _invertSegment(int i, Q v) {
    final a = points[i - 1], b = points[i];
    final u0 = a.u;
    final duMax = b.u - a.u;
    final s0 = a.rate, s1 = b.rate;
    final dv = v - sourceKnots[i - 1];
    final ds = s1 - s0;
    if (ds == Q.of(0)) {
      // Constant rate: δ = Δv / s0 (exact Q).
      return _clampU(u0 + dv / s0, u0, u0 + duMax);
    }
    // Disc = (Δu·s0)² + 2·Δu·Δs·Δv
    final disc = (duMax * s0) * (duMax * s0) + Q.of(2) * duMax * ds * dv;
    // Fixed-point: δ ≈ (-duMax·s0 ± sqrt(disc)) / ds, scaled by P.
    // Never builds intermediate Q with denom near 1e9 (avoids TIME_OVERFLOW).
    final P = BigInt.from(speedCurveSqrtPrecisionDenom);
    final rad = (disc.n * P * P) ~/ disc.d;
    final sqrtScaled = bigintIsqrt(rad); // ≈ sqrt(disc) * P
    final dus0 = duMax * s0;
    final dus0Scaled = _divTiesToEven(dus0.n * P, dus0.d); // ≈ duMax·s0 * P

    Q candidate(bool usePlus) {
      final top = usePlus
          ? (-dus0Scaled + sqrtScaled)
          : (-dus0Scaled - sqrtScaled);
      // δ * P = top / ds = top * ds.d / ds.n
      final scaled = _divTiesToEven(top * ds.d, ds.n);
      return Q(scaled, P);
    }

    final plus = candidate(true);
    final minus = candidate(false);
    Q? chosen;
    for (final c in [plus, minus]) {
      if (c >= Q.of(0) && c <= duMax) {
        chosen = c;
        break;
      }
    }
    chosen ??= plus;
    return _clampU(u0 + chosen, u0, u0 + duMax);
  }

  static Q _clampU(Q u, Q lo, Q hi) {
    if (u < lo) return lo;
    if (u > hi) return hi;
    return u;
  }

  /// Quantize the quadratic speed curve into piecewise-constant frame segments
  /// `(srcStartFrame, srcEndFrame, destStartFrame, destEndFrame)` suitable for
  /// `wsolaTimeScalePiecewiseStereoPcm`.
  ///
  /// Matches [RetimeMap.toFrameSegments] return record shape.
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
    double maxTimingErrorSeconds = 0.002,
  }) {
    if (destFrames <= 0 || srcFrames <= 0 || sampleRate <= 0) {
      return const [];
    }
    // Step 2: Any >=2-point constant-rate curve collapses to a single segment.
    if (points.every((p) => p.rate == points.first.rate)) {
      return [
        (
          srcStartFrame: 0,
          srcEndFrame: srcFrames,
          destStartFrame: 0,
          destEndFrame: destFrames,
        ),
      ];
    }
    // Collapse redundant intermediate constant-rate control points.
    final effPoints = <SpeedCurvePoint>[points.first];
    for (var i = 1; i < points.length - 1; i++) {
      if (points[i - 1].rate == points[i].rate &&
          points[i].rate == points[i + 1].rate) {
        continue;
      }
      effPoints.add(points[i]);
    }
    effPoints.add(points.last);

    // Step 3: Window constants synchronized with wsola_time_scale.dart:55-57.
    final nominalFrames = (sampleRate * 0.040).round();
    var minFrames = (sampleRate * 0.020).round();
    if (minFrames < 2) minFrames = 2;
    if (minFrames.isOdd) minFrames += 1;

    // Step 4: Control-point destination frame boundaries (monotonic).
    final ctrlDest = List<int>.filled(effPoints.length, 0);
    ctrlDest[0] = 0;
    ctrlDest[effPoints.length - 1] = destFrames;
    for (var i = 1; i < effPoints.length - 1; i++) {
      ctrlDest[i] = sampleIndex(
        effPoints[i].u,
        sampleRate,
        Rounding.tiesToEven,
      ).toInt().clamp(ctrlDest[i - 1], destFrames);
    }

    // Step 5: Per-interval adaptive subdivision with slow-rate source window
    // floor and exact quadratic timing-error upper bound.
    final rawDest = <int>[0];
    for (var i = 0; i < effPoints.length - 1; i++) {
      final d0 = ctrlDest[i];
      final d1 = ctrlDest[i + 1];
      final intervalLen = d1 - d0;
      if (intervalLen <= 0) continue;

      final r0 =
          effPoints[i].rate.n.toDouble() / effPoints[i].rate.d.toDouble();
      final r1 =
          effPoints[i + 1].rate.n.toDouble() /
          effPoints[i + 1].rate.d.toDouble();
      final minRate = math.min(r0, r1);
      final effectiveMinFrames =
          minRate < 1.0 ? (minFrames / minRate).ceil() : minFrames;
      final ds = (r1 - r0).abs();

      if (ds > 0.0 && intervalLen > effectiveMinFrames) {
        final errFrames = maxTimingErrorSeconds > 0.0
            ? math
                  .sqrt(
                    8.0 *
                        maxTimingErrorSeconds *
                        sampleRate *
                        intervalLen /
                        ds,
                  )
                  .floor()
            : effectiveMinFrames;
        final step = math.max(
          effectiveMinFrames,
          math.min(nominalFrames, errFrames),
        );
        final rawN = (intervalLen + step - 1) ~/ step;
        final maxN = math.max(1, intervalLen ~/ effectiveMinFrames);
        final n = math.min(rawN, maxN);
        for (var j = 1; j < n; j++) {
          rawDest.add(d0 + ((2 * j * intervalLen + n) ~/ (2 * n)));
        }
      }
      rawDest.add(d1);
    }

    // Step 6: Deduplicate adjacent destination boundaries.
    final destB = <int>[0];
    for (final d in rawDest) {
      if (d > destB.last) {
        destB.add(d);
      }
    }
    if (destB.last < destFrames) {
      destB.add(destFrames);
    }

    // Step 7: Monotonic source frame boundaries on the exact curve.
    final kCount = destB.length - 1;
    final srcB = List<int>.filled(kCount + 1, 0);
    srcB[0] = 0;
    srcB[kCount] = srcFrames;
    for (var k = 1; k < kCount; k++) {
      var u = Q.of(destB[k], sampleRate);
      if (u > duration) u = duration;
      srcB[k] = sampleIndex(
        sourceAt(u),
        sampleRate,
        Rounding.tiesToEven,
      ).toInt().clamp(srcB[k - 1], srcFrames);
    }

    final segs =
        <
          ({
            int srcStartFrame,
            int srcEndFrame,
            int destStartFrame,
            int destEndFrame,
          })
        >[
          for (var k = 0; k < kCount; k++)
            (
              srcStartFrame: srcB[k],
              srcEndFrame: srcB[k + 1],
              destStartFrame: destB[k],
              destEndFrame: destB[k + 1],
            ),
        ];

    // Step 8: Post-pass dual-window merge so that whenever the clip itself has
    // both srcFrames >= minFrames and destFrames >= minFrames, no micro-segment
    // silently degrades to linear resampling in WSOLA.
    if (srcFrames >= minFrames && destFrames >= minFrames) {
      while (segs.length > 1) {
        var badIdx = -1;
        for (var i = 0; i < segs.length; i++) {
          final s = segs[i];
          if ((s.srcEndFrame - s.srcStartFrame) < minFrames ||
              (s.destEndFrame - s.destStartFrame) < minFrames) {
            badIdx = i;
            break;
          }
        }
        if (badIdx < 0) break;

        final bool mergeWithLeft;
        if (badIdx == 0) {
          mergeWithLeft = false;
        } else if (badIdx == segs.length - 1) {
          mergeWithLeft = true;
        } else {
          final leftLen =
              segs[badIdx - 1].destEndFrame - segs[badIdx - 1].destStartFrame;
          final rightLen =
              segs[badIdx + 1].destEndFrame - segs[badIdx + 1].destStartFrame;
          mergeWithLeft = leftLen <= rightLen;
        }

        if (mergeWithLeft) {
          final left = segs[badIdx - 1];
          final cur = segs[badIdx];
          segs[badIdx - 1] = (
            srcStartFrame: left.srcStartFrame,
            srcEndFrame: cur.srcEndFrame,
            destStartFrame: left.destStartFrame,
            destEndFrame: cur.destEndFrame,
          );
          segs.removeAt(badIdx);
        } else {
          final cur = segs[badIdx];
          final right = segs[badIdx + 1];
          segs[badIdx] = (
            srcStartFrame: cur.srcStartFrame,
            srcEndFrame: right.srcEndFrame,
            destStartFrame: cur.destStartFrame,
            destEndFrame: right.destEndFrame,
          );
          segs.removeAt(badIdx + 1);
        }
      }
    }

    return segs;
  }

  static void _validatePoints(List<SpeedCurvePoint> points) {
    if (points.length < 2 || points.length > speedCurveMaxPoints) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (points.first.u != Q.of(0)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      if (p.rate <= Q.of(0) ||
          p.rate < speedCurveMinRate ||
          p.rate > speedCurveMaxRate) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (i > 0 && p.u <= points[i - 1].u) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
  }
}

bool isSpeedCurveEffect(Map effect) =>
    effect['type'] == speedCurveEffectType;

List<Map> speedCurveEffects(Map<String, dynamic> d) => [
      for (final e in d['effects'] as List)
        if (isSpeedCurveEffect(e as Map)) e,
    ];

bool hasSpeedCurveEffects(Map<String, dynamic> d) =>
    (d['effects'] as List).any((e) => isSpeedCurveEffect(e as Map));

bool clipHasSpeedCurveEffect(Map<String, dynamic> d, String clipId) =>
    (d['effects'] as List).any(
      (e) =>
          isSpeedCurveEffect(e as Map) &&
          e['enabled'] != false &&
          e['owner'] is Map &&
          e['owner']['kind'] == 'clip' &&
          e['owner']['id'] == clipId,
    );

void requireClosedSpeedCurveParameters(Map parameters) {
  if (parameters.length != 1 || !parameters.containsKey('points')) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final raw = parameters['points'];
  if (raw is! List) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  // Construction validates window / monotone / count.
  SpeedCurveMap.fromPoints([
    for (final p in raw) SpeedCurvePoint.fromJson(Map<String, dynamic>.from(p as Map)),
  ]);
}

bool isAdmittedClipSpeedCurve(Map<String, dynamic> d, Map effect) {
  if (!isSpeedCurveEffect(effect)) return false;
  if (effect['pluginVersion'] != speedCurvePluginVersion) return false;
  if (effect['owner'] is! Map || effect['owner']['kind'] != 'clip') {
    return false;
  }
  if ((effect['extensions'] as Map).isNotEmpty) return false;
  if ((effect['keyframes'] as List).isNotEmpty) return false;
  if (effect['enabled'] == false) return false;
  return true;
}

SpeedCurveMap? speedCurveMapForClip(Map<String, dynamic> d, Map clip) {
  final id = clip['id'];
  if (id is! String) return null;
  final matches = [
    for (final e in d['effects'] as List)
      if (isAdmittedClipSpeedCurve(d, e as Map) && e['owner']['id'] == id) e,
  ];
  if (matches.isEmpty) return null;
  if (matches.length > 1) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final p = Map<String, dynamic>.from(matches.single['parameters'] as Map);
  requireClosedSpeedCurveParameters(p);
  return SpeedCurveMap.fromPoints([
    for (final raw in p['points'] as List)
      SpeedCurvePoint.fromJson(Map<String, dynamic>.from(raw as Map)),
  ]);
}

/// Profile gate for admitted speed-curve effects (local admission + fingerprint).
void requireSpeedCurveProfile(Map<String, dynamic> d) {
  final effects = speedCurveEffects(d);
  if (effects.isEmpty) return;
  final clips = <String, Map>{};
  for (final s in d['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        clips[c['id'] as String] = c as Map;
      }
    }
  }
  final seenOwners = <String>{};
  for (final effect in effects) {
    if (!isAdmittedClipSpeedCurve(d, effect)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final ownerId = effect['owner']['id'] as String;
    if (!seenOwners.add(ownerId)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final clip = clips[ownerId];
    if (clip == null) {
      throw const StudioException('REF_NOT_FOUND');
    }
    final tm = clip['timeMap'];
    if (tm is! Map || tm['kind'] != 'linear') {
      // Curve + piecewise (or unknown) refuse.
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final p = Map<String, dynamic>.from(effect['parameters'] as Map);
    requireClosedSpeedCurveParameters(p);
    final map = SpeedCurveMap.fromPoints([
      for (final raw in p['points'] as List)
        SpeedCurvePoint.fromJson(Map<String, dynamic>.from(raw as Map)),
    ]);
    final trDur = Q.fromJson(clip['timelineRange']['duration']);
    final srDur = Q.fromJson(clip['sourceRange']['duration']);
    if (map.duration != trDur) {
      throw const StudioException('TIME_MAP_MISMATCH');
    }
    if (map.sourceDuration != srDur) {
      throw const StudioException('TIME_MAP_MISMATCH');
    }
    final rate = Q.fromJson(Map<String, dynamic>.from(tm['rate'] as Map));
    if (rate != map.averageRate || rate * trDur != srDur) {
      throw const StudioException('TIME_MAP_MISMATCH');
    }
    // Mutual exclusion with dissolve / luma wipe / push on this clip.
    for (final t in d['transitions'] as List? ?? const []) {
      final tr = t as Map;
      if (tr['leftClipId'] == ownerId || tr['rightClipId'] == ownerId) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    for (final other in d['effects'] as List) {
      final e = other as Map;
      if (identical(e, effect)) continue;
      final type = e['type'];
      if (type != 'studio.fx/lumaWipe' &&
          type != 'studio.fx/pushTransition' &&
          type != 'studio.fx/slideTransition' &&
          type != 'studio.fx/wipeTransition' &&
          type != 'studio.fx/dipToColorTransition' &&
          type != 'studio.fx/irisWipeTransition' &&
          type != 'studio.fx/clockWipeTransition' &&
          type != 'studio.fx/zoomTransition') {
        continue;
      }
      final op = e['parameters'] as Map?;
      if (op == null) continue;
      if (op['leftClipId'] == ownerId || op['rightClipId'] == ownerId) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
  }
}

/// G3: keep studio.craft.speed-curve.v1 in requiredFeatures iff a speedCurve
/// effect remains (clip deletion / ripple / lift may drop the owning clip).
void syncSpeedCurveRequiredFeature(Map<String, dynamic> d) {
  if (d['requiredFeatures'] is! List || d['effects'] is! List) return;
  final has = hasSpeedCurveEffects(d);
  final features = List<dynamic>.from(d['requiredFeatures'] as List);
  final listed = features.contains(speedCurveRequiredFeature);
  if (has && !listed) {
    d['requiredFeatures'] = [...features, speedCurveRequiredFeature];
  } else if (!has && listed) {
    d['requiredFeatures'] = [
      for (final f in features)
        if (f != speedCurveRequiredFeature) f,
    ];
  }
}
