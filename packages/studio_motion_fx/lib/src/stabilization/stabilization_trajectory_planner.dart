/// Deterministic video-stabilization trajectory and crop-budget planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'camera_motion_frame_sample.dart';
import 'stabilization_budget_alert_frame.dart';
import 'stabilization_enums.dart';
import 'stabilization_exceptions.dart';
import 'stabilization_json.dart';
import 'stabilization_plan_report.dart';
import 'stabilization_profile.dart';
import 'stabilization_tradeoff_point.dart';
import 'stabilized_frame_transform.dart';

/// Plans a per-frame compensation trajectory subject to a crop budget.
///
/// The planner is a pure function of its arguments: it never reads the
/// clock or uses a random source, rejects non-finite numbers, and
/// folds `-0.0` to `0.0`.
final class StabilizationTrajectoryPlanner {
  /// Creates a reusable planner. The instance is immutable and
  /// stateless; all inputs are passed to [plan].
  const StabilizationTrajectoryPlanner();

  /// Default frame aspect ratio (`16 / 9`).
  static const defaultAspectRatio = 16.0 / 9.0;

  /// Default crop-scale budgets sampled for the smoothness trade-off
  /// curve, strictly increasing from `1.02x` to `1.30x`.
  static const List<double> defaultTradeoffScaleBudgets = [
    1.02,
    1.05,
    1.10,
    1.15,
    1.20,
    1.25,
    1.30,
  ];

  /// Extra virtual crop allowance granted by edge-reflection fill.
  ///
  /// [StabilizationBorderFillStrategy.reflectEdge] can hide a thin
  /// uncovered strip by mirroring border pixels, so clamping starts
  /// only once the unclamped demand exceeds `maxCropScale` plus this
  /// allowance. Overflow alerts still fire against the raw
  /// `maxCropScale` budget so reports stay honest.
  static const reflectEdgeTolerance = 0.02;

  /// Number of bisection steps used to solve the per-frame clamp ratio.
  static const clampBisectionSteps = 48;

  /// Plans compensation for [samples] under [profile].
  ///
  /// [samples] must be non-empty, with strictly increasing
  /// non-negative [CameraMotionFrameSample.frameIndex] and finite
  /// numeric fields. Incremental motion is integrated into a camera
  /// path, window-smoothed (Gaussian or moving average, with
  /// reflected-index padding and normalized weights), then converted
  /// into per-frame compensation clamped to [profile.maxCropScale].
  StabilizationPlanReport plan({
    required List<CameraMotionFrameSample> samples,
    required StabilizationProfile profile,
    double aspectRatio = defaultAspectRatio,
    List<double>? tradeoffScaleBudgets,
  }) {
    final validated = _validateSamples(samples);
    final aspect = requirePositive(aspectRatio, 'aspectRatio');
    final budgets = _normalizeTradeoffBudgets(
      tradeoffScaleBudgets ?? defaultTradeoffScaleBudgets,
    );

    final rawPath = _integratePath(validated);
    final smoothPath = _smoothPath(rawPath, profile);
    final planned = _planCompensations(
      samples: validated,
      rawPath: rawPath,
      smoothPath: smoothPath,
      profile: profile,
      aspectRatio: aspect,
      cropBudget: profile.maxCropScale,
    );

    final curve = [
      for (final budget in budgets)
        _evaluateTradeoffPoint(
          rawPath: rawPath,
          smoothPath: smoothPath,
          profile: profile,
          aspectRatio: aspect,
          cropBudget: budget,
        ),
    ];

    return StabilizationPlanReport(
      profile: profile,
      frameCount: planned.frames.length,
      aspectRatio: aspect,
      frames: planned.frames,
      rawJitterRms: planned.rawJitterRms,
      stabilizedJitterRms: planned.stabilizedJitterRms,
      jitterRmsReductionPercent: planned.jitterRmsReductionPercent,
      requiredMinZoom: planned.requiredMinZoom,
      appliedGlobalZoom: planned.appliedGlobalZoom,
      budgetAlertFrames: planned.alerts,
      tradeoffCurve: curve,
    );
  }

  /// Minimum zoom required to keep a rotated and translated unit
  /// frame fully covering the output canvas, for aspect ratio
  /// [aspectRatio].
  ///
  /// The result is exactly `1.0` when [compensateDx], [compensateDy]
  /// and [compensateRotationDeg] are all zero, and is otherwise
  /// `>= 1.0`. Translation is expressed in normalized frame-width /
  /// frame-height units.
  static double requiredZoomForCompensation({
    required double compensateDx,
    required double compensateDy,
    required double compensateRotationDeg,
    required double aspectRatio,
  }) {
    final tx = canonicalDouble(compensateDx, 'compensateDx');
    final ty = canonicalDouble(compensateDy, 'compensateDy');
    final rot = canonicalDouble(compensateRotationDeg, 'compensateRotationDeg');
    final aspect = requirePositive(aspectRatio, 'aspectRatio');
    return _requiredZoom(tx, ty, rot, aspect);
  }
}

class _Pose {
  const _Pose(this.x, this.y, this.rotDeg, this.logScale);

  final double x;
  final double y;
  final double rotDeg;
  final double logScale;

  _Pose operator +(_Pose other) => _Pose(
    x + other.x,
    y + other.y,
    rotDeg + other.rotDeg,
    logScale + other.logScale,
  );

  _Pose operator -(_Pose other) => _Pose(
    x - other.x,
    y - other.y,
    rotDeg - other.rotDeg,
    logScale - other.logScale,
  );

  _Pose operator *(double s) => _Pose(x * s, y * s, rotDeg * s, logScale * s);
}

class _PlannedCompensations {
  const _PlannedCompensations({
    required this.frames,
    required this.alerts,
    required this.rawJitterRms,
    required this.stabilizedJitterRms,
    required this.jitterRmsReductionPercent,
    required this.requiredMinZoom,
    required this.appliedGlobalZoom,
  });

  final List<StabilizedFrameTransform> frames;
  final List<StabilizationBudgetAlertFrame> alerts;
  final double rawJitterRms;
  final double stabilizedJitterRms;
  final double jitterRmsReductionPercent;
  final double requiredMinZoom;
  final double appliedGlobalZoom;
}

List<CameraMotionFrameSample> _validateSamples(
  List<CameraMotionFrameSample> samples,
) {
  if (samples.isEmpty) {
    throw const StabilizationException(
      StabilizationErrorCode.invalidTrajectory,
      'samples must be a non-empty trajectory',
    );
  }
  for (var i = 0; i < samples.length; i++) {
    if (i > 0 && samples[i].frameIndex <= samples[i - 1].frameIndex) {
      throw StabilizationException(
        StabilizationErrorCode.invalidTrajectory,
        'frameIndex must be strictly increasing, got '
        '${samples[i - 1].frameIndex} then ${samples[i].frameIndex}',
      );
    }
  }
  return List<CameraMotionFrameSample>.unmodifiable(samples);
}

List<double> _normalizeTradeoffBudgets(List<double> budgets) {
  if (budgets.isEmpty) {
    throw const StabilizationException(
      StabilizationErrorCode.invalidLayout,
      'tradeoffScaleBudgets must be a non-empty list',
    );
  }
  final normalized = <double>[];
  for (var i = 0; i < budgets.length; i++) {
    final value = requireRange(
      budgets[i],
      'tradeoffScaleBudgets[$i]',
      StabilizationProfile.minCropScale,
      StabilizationProfile.maxAllowedCropScale,
    );
    if (!normalized.contains(value)) {
      normalized.add(value);
    }
  }
  normalized.sort();
  return List<double>.unmodifiable(normalized);
}

List<_Pose> _integratePath(List<CameraMotionFrameSample> samples) {
  final path = <_Pose>[];
  var x = 0.0;
  var y = 0.0;
  var rot = 0.0;
  var logScale = 0.0;
  for (final sample in samples) {
    x = canonicalDouble(x + sample.dx, 'path.x');
    y = canonicalDouble(y + sample.dy, 'path.y');
    rot = canonicalDouble(rot + sample.rotationDeg, 'path.rotDeg');
    logScale = canonicalDouble(
      logScale + math.log(sample.scale),
      'path.logScale',
    );
    path.add(_Pose(x, y, rot, logScale));
  }
  return path;
}

List<_Pose> _smoothPath(List<_Pose> raw, StabilizationProfile profile) {
  final n = raw.length;
  final radius = profile.smoothingRadiusFrames;
  final weights = _kernelWeights(radius, profile);
  final filtered = <_Pose>[];
  for (var i = 0; i < n; i++) {
    var sx = 0.0;
    var sy = 0.0;
    var sr = 0.0;
    var sl = 0.0;
    for (var k = -radius; k <= radius; k++) {
      final w = weights[k + radius];
      final sample = raw[_reflectedIndex(i + k, n)];
      sx += w * sample.x;
      sy += w * sample.y;
      sr += w * sample.rotDeg;
      sl += w * sample.logScale;
    }
    filtered.add(
      _Pose(
        canonicalDouble(sx, 'smooth.x'),
        canonicalDouble(sy, 'smooth.y'),
        canonicalDouble(sr, 'smooth.rotDeg'),
        canonicalDouble(sl, 'smooth.logScale'),
      ),
    );
  }

  final blended = <_Pose>[];
  for (var i = 0; i < n; i++) {
    final c = raw[i];
    final f = filtered[i];
    blended.add(
      _Pose(
        canonicalDouble(
          c.x + profile.translationWeight * (f.x - c.x),
          'blend.x',
        ),
        canonicalDouble(
          c.y + profile.translationWeight * (f.y - c.y),
          'blend.y',
        ),
        canonicalDouble(
          c.rotDeg + profile.rotationWeight * (f.rotDeg - c.rotDeg),
          'blend.rotDeg',
        ),
        canonicalDouble(
          c.logScale + profile.scaleWeight * (f.logScale - c.logScale),
          'blend.logScale',
        ),
      ),
    );
  }

  if (profile.kind != StabilizationPresetKind.lockedTripod ||
      StabilizationProfile.tripodLockStrength == 0.0) {
    return blended;
  }

  var ax = 0.0;
  var ay = 0.0;
  var ar = 0.0;
  var al = 0.0;
  for (final pose in blended) {
    ax += pose.x;
    ay += pose.y;
    ar += pose.rotDeg;
    al += pose.logScale;
  }
  final inv = 1.0 / n;
  final anchor = _Pose(ax * inv, ay * inv, ar * inv, al * inv);
  final lock = StabilizationProfile.tripodLockStrength;
  return [
    for (final pose in blended)
      _Pose(
        canonicalDouble(pose.x + lock * (anchor.x - pose.x), 'lock.x'),
        canonicalDouble(pose.y + lock * (anchor.y - pose.y), 'lock.y'),
        canonicalDouble(
          pose.rotDeg + lock * (anchor.rotDeg - pose.rotDeg),
          'lock.rotDeg',
        ),
        canonicalDouble(
          pose.logScale + lock * (anchor.logScale - pose.logScale),
          'lock.logScale',
        ),
      ),
  ];
}

List<double> _kernelWeights(int radius, StabilizationProfile profile) {
  final count = radius * 2 + 1;
  final weights = List<double>.filled(count, 0.0);
  var sum = 0.0;
  if (profile.filterKind == StabilizationFilterKind.movingAverage) {
    final w = 1.0 / count;
    for (var i = 0; i < count; i++) {
      weights[i] = w;
      sum += w;
    }
  } else {
    final sigma = profile.gaussianSigma;
    for (var k = -radius; k <= radius; k++) {
      final exponent = -0.5 * (k / sigma) * (k / sigma);
      final w = math.exp(exponent);
      weights[k + radius] = w;
      sum += w;
    }
  }
  if (sum <= 0.0 || !sum.isFinite) {
    throw const StabilizationException(
      StabilizationErrorCode.invalidField,
      'smoothing kernel weight sum must be a positive finite number',
    );
  }
  for (var i = 0; i < count; i++) {
    weights[i] = weights[i] / sum;
  }
  return weights;
}

int _reflectedIndex(int index, int length) {
  if (length <= 1) {
    return 0;
  }
  final period = 2 * (length - 1);
  var wrapped = index % period;
  if (wrapped < 0) {
    wrapped += period;
  }
  if (wrapped >= length) {
    wrapped = period - wrapped;
  }
  return wrapped;
}

_PlannedCompensations _planCompensations({
  required List<CameraMotionFrameSample> samples,
  required List<_Pose> rawPath,
  required List<_Pose> smoothPath,
  required StabilizationProfile profile,
  required double aspectRatio,
  required double cropBudget,
}) {
  final n = samples.length;
  final residual = <_Pose>[];
  final frames = <StabilizedFrameTransform>[];
  final alerts = <StabilizationBudgetAlertFrame>[];
  var requiredMinZoom = 1.0;

  for (var i = 0; i < n; i++) {
    final delta = smoothPath[i] - rawPath[i];
    final unclampedTx = canonicalDouble(delta.x, 'delta.x');
    final unclampedTy = canonicalDouble(delta.y, 'delta.y');
    final unclampedRot = canonicalDouble(delta.rotDeg, 'delta.rotDeg');
    final unclampedZoom = _requiredZoom(
      unclampedTx,
      unclampedTy,
      unclampedRot,
      aspectRatio,
    );
    if (unclampedZoom > requiredMinZoom) {
      requiredMinZoom = unclampedZoom;
    }

    final overflowed = unclampedZoom > cropBudget;
    final clampCeiling = _clampCeiling(cropBudget, profile.borderFillStrategy);
    final ratio = overflowed || unclampedZoom > clampCeiling
        ? _solveClampRatio(
            unclampedTx,
            unclampedTy,
            unclampedRot,
            aspectRatio,
            clampCeiling,
          )
        : 1.0;
    final tx = canonicalDouble(unclampedTx * ratio, 'compensateDx');
    final ty = canonicalDouble(unclampedTy * ratio, 'compensateDy');
    final rot = canonicalDouble(unclampedRot * ratio, 'compensateRotationDeg');
    final appliedRequired = _requiredZoom(tx, ty, rot, aspectRatio);
    final appliedZoom = _minMax(appliedRequired, 1.0, cropBudget);
    final pathScale = canonicalDouble(math.exp(delta.logScale), 'pathScale');
    final compensateScale = requirePositive(
      appliedZoom * pathScale,
      'compensateScale',
    );
    final wasClamped = ratio < 1.0 || overflowed;

    if (overflowed) {
      final overflowRatio = canonicalDouble(
        unclampedZoom / cropBudget,
        'overflowRatio',
      );
      alerts.add(
        StabilizationBudgetAlertFrame(
          frameIndex: samples[i].frameIndex,
          unclampedRequiredZoom: unclampedZoom,
          maxCropScale: cropBudget,
          overflowRatio: overflowRatio < 1.0 ? 1.0 : overflowRatio,
          messageEn:
              'Frame ${samples[i].frameIndex} requires '
              '${unclampedZoom.toStringAsFixed(4)}x zoom, which exceeds the '
              '${cropBudget.toStringAsFixed(4)}x crop budget.',
          messageZh:
              '第 ${samples[i].frameIndex} 帧所需缩放 ${unclampedZoom.toStringAsFixed(4)}x '
              '已超过裁切预算 ${cropBudget.toStringAsFixed(4)}x。',
        ),
      );
    }

    residual.add(rawPath[i] + (delta * ratio));
    frames.add(
      StabilizedFrameTransform(
        frameIndex: samples[i].frameIndex,
        compensateDx: tx,
        compensateDy: ty,
        compensateRotationDeg: rot,
        compensateScale: compensateScale,
        requiredZoomForFrame: appliedRequired < 1.0 ? 1.0 : appliedRequired,
        appliedZoom: appliedZoom,
        rollingShutterSkew: _rollingShutterSkew(
          path: rawPath,
          index: i,
          profile: profile,
        ),
        wasBudgetClamped: wasClamped,
        clampRatio: ratio,
        borderFillStrategy: profile.borderFillStrategy,
      ),
    );
  }

  final rawJitter = _jitterRms(rawPath);
  final stabJitter = _jitterRms(residual);
  final reduction = _reductionPercent(rawJitter, stabJitter);
  final appliedGlobalZoom = _minMax(requiredMinZoom, 1.0, cropBudget);

  return _PlannedCompensations(
    frames: frames,
    alerts: alerts,
    rawJitterRms: rawJitter,
    stabilizedJitterRms: stabJitter,
    jitterRmsReductionPercent: reduction,
    requiredMinZoom: requiredMinZoom < 1.0 ? 1.0 : requiredMinZoom,
    appliedGlobalZoom: appliedGlobalZoom,
  );
}

StabilizationTradeoffPoint _evaluateTradeoffPoint({
  required List<_Pose> rawPath,
  required List<_Pose> smoothPath,
  required StabilizationProfile profile,
  required double aspectRatio,
  required double cropBudget,
}) {
  final n = rawPath.length;
  final residual = <_Pose>[];
  var clampedCount = 0;
  var requiredMinZoom = 1.0;
  final clampCeiling = _clampCeiling(cropBudget, profile.borderFillStrategy);
  for (var i = 0; i < n; i++) {
    final delta = smoothPath[i] - rawPath[i];
    final unclampedZoom = _requiredZoom(
      delta.x,
      delta.y,
      delta.rotDeg,
      aspectRatio,
    );
    if (unclampedZoom > requiredMinZoom) {
      requiredMinZoom = unclampedZoom;
    }
    final overflowed = unclampedZoom > cropBudget;
    final ratio = overflowed || unclampedZoom > clampCeiling
        ? _solveClampRatio(
            delta.x,
            delta.y,
            delta.rotDeg,
            aspectRatio,
            clampCeiling,
          )
        : 1.0;
    if (ratio < 1.0 || overflowed) {
      clampedCount++;
    }
    residual.add(rawPath[i] + (delta * ratio));
  }
  final rawJitter = _jitterRms(rawPath);
  final stabJitter = _jitterRms(residual);
  return StabilizationTradeoffPoint(
    maxCropScale: cropBudget,
    jitterRmsReductionPercent: _reductionPercent(rawJitter, stabJitter),
    clampedFrameCount: clampedCount,
    effectiveRequiredZoom: _minMax(requiredMinZoom, 1.0, cropBudget),
  );
}

double _clampCeiling(
  double cropBudget,
  StabilizationBorderFillStrategy strategy,
) {
  if (strategy != StabilizationBorderFillStrategy.reflectEdge) {
    return cropBudget;
  }
  final relaxed =
      cropBudget + StabilizationTrajectoryPlanner.reflectEdgeTolerance;
  return relaxed > StabilizationProfile.maxAllowedCropScale
      ? StabilizationProfile.maxAllowedCropScale
      : relaxed;
}

double _requiredZoom(
  double tx,
  double ty,
  double rotationDeg,
  double aspectRatio,
) {
  if (tx == 0.0 && ty == 0.0 && rotationDeg == 0.0) {
    return 1.0;
  }
  final theta = rotationDeg * math.pi / 180.0;
  final cosT = math.cos(theta);
  final sinT = math.sin(theta);
  final halfW = aspectRatio / 2.0;
  final halfH = 0.5;
  final txIso = tx * aspectRatio;
  final tyIso = ty;
  var zoom = 1.0;
  for (final ox in <double>[-halfW, halfW]) {
    for (final oy in <double>[-halfH, halfH]) {
      final px = ox - txIso;
      final py = oy - tyIso;
      final sx = px * cosT + py * sinT;
      final sy = -px * sinT + py * cosT;
      final zx = sx.abs() / halfW;
      final zy = sy.abs() / halfH;
      if (zx > zoom) {
        zoom = zx;
      }
      if (zy > zoom) {
        zoom = zy;
      }
    }
  }
  if (!zoom.isFinite) {
    throw const StabilizationException(
      StabilizationErrorCode.invalidField,
      'requiredZoomForFrame must be a finite number',
    );
  }
  return zoom < 1.0 ? 1.0 : canonicalDouble(zoom, 'requiredZoomForFrame');
}

double _solveClampRatio(
  double tx,
  double ty,
  double rotationDeg,
  double aspectRatio,
  double cropBudget,
) {
  final unclamped = _requiredZoom(tx, ty, rotationDeg, aspectRatio);
  if (unclamped <= cropBudget) {
    return 1.0;
  }
  var lo = 0.0;
  var hi = 1.0;
  for (
    var step = 0;
    step < StabilizationTrajectoryPlanner.clampBisectionSteps;
    step++
  ) {
    final mid = (lo + hi) / 2.0;
    final zoom = _requiredZoom(
      tx * mid,
      ty * mid,
      rotationDeg * mid,
      aspectRatio,
    );
    if (zoom <= cropBudget) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  // `lo` is the greatest mid that satisfied zoom <= cropBudget. Nudge
  // downward if residual rounding still sits just above the budget.
  var ratio = lo;
  var zoom = _requiredZoom(
    tx * ratio,
    ty * ratio,
    rotationDeg * ratio,
    aspectRatio,
  );
  var guard = 0;
  while (zoom > cropBudget && ratio > 0.0 && guard < 24) {
    ratio = ratio * 0.999;
    if (ratio < 1e-18) {
      ratio = 0.0;
    }
    zoom = _requiredZoom(
      tx * ratio,
      ty * ratio,
      rotationDeg * ratio,
      aspectRatio,
    );
    guard++;
  }
  return canonicalDouble(ratio, 'clampRatio');
}

double _rollingShutterSkew({
  required List<_Pose> path,
  required int index,
  required StabilizationProfile profile,
}) {
  if (!profile.rollingShutterCompensation) {
    return 0.0;
  }
  final current = path[index];
  final previous = index == 0
      ? const _Pose(0.0, 0.0, 0.0, 0.0)
      : path[index - 1];
  final vx = current.x - previous.x;
  final vy = current.y - previous.y;
  final vRotRad = (current.rotDeg - previous.rotDeg) * math.pi / 180.0;
  final vLog = current.logScale - previous.logScale;
  final raw =
      profile.rollingShutterReadoutRatio * (vx + 0.25 * vy + vRotRad + vLog);
  return canonicalDouble(raw, 'rollingShutterSkew');
}

double _jitterRms(List<_Pose> path) {
  if (path.length < 3) {
    return 0.0;
  }
  var energy = 0.0;
  var count = 0;
  for (var i = 1; i < path.length - 1; i++) {
    final prev = path[i - 1];
    final curr = path[i];
    final next = path[i + 1];
    final d2x = next.x - 2.0 * curr.x + prev.x;
    final d2y = next.y - 2.0 * curr.y + prev.y;
    final d2rot =
        (next.rotDeg - 2.0 * curr.rotDeg + prev.rotDeg) * math.pi / 180.0;
    final d2log = next.logScale - 2.0 * curr.logScale + prev.logScale;
    energy += d2x * d2x + d2y * d2y + d2rot * d2rot + d2log * d2log;
    count++;
  }
  if (count == 0 || energy <= 0.0) {
    return 0.0;
  }
  return canonicalDouble(math.sqrt(energy / count), 'jitterRms');
}

double _reductionPercent(double raw, double stabilized) {
  if (raw <= 0.0) {
    return 0.0;
  }
  final percent = (raw - stabilized) / raw * 100.0;
  if (percent <= 0.0) {
    return 0.0;
  }
  if (percent >= 100.0) {
    return 100.0;
  }
  return canonicalDouble(percent, 'jitterRmsReductionPercent');
}

double _minMax(double value, double min, double max) {
  final finite = canonicalDouble(value, 'range');
  if (finite < min) {
    return min;
  }
  if (finite > max) {
    return max;
  }
  return finite;
}
