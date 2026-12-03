import '../json_values.dart';
import '../local_vision_tracker.dart';
import '../tracking.dart';
import 'normalized_box.dart';
import 'vector_mask_shape.dart';
import 'vector_mask_stack.dart';

/// One subject-track sample used to drive a vector mask.
///
/// Times are integer milliseconds and stay monotone in a planner. Positions
/// and scales are normalized frame units. Unavailable samples are ignored
/// during interpolation (the surrounding available samples are held or
/// linearly interpolated instead).
final class MaskTrackKeyframe {
  MaskTrackKeyframe({
    required this.timeMs,
    required this.centerX,
    required this.centerY,
    this.scaleX = 1,
    this.scaleY = 1,
    this.rotationDeg = 0,
    this.available = true,
  }) {
    if (timeMs < 0) throw ArgumentError('timeMs must be >= 0');
    finite(centerX, 'centerX');
    finite(centerY, 'centerY');
    finite(scaleX, 'scaleX');
    finite(scaleY, 'scaleY');
    finite(rotationDeg, 'rotationDeg');
    if (scaleX <= 0 || scaleY <= 0) {
      throw ArgumentError('scaleX and scaleY must be > 0');
    }
  }

  factory MaskTrackKeyframe.fromMotionTrackSample(
    MotionTrackSample sample, {
    double minimumConfidence = 0.5,
  }) {
    finite(minimumConfidence, 'minimumConfidence');
    if (minimumConfidence < 0 || minimumConfidence > 1) {
      throw ArgumentError('minimumConfidence must be in [0.0, 1.0]');
    }
    return MaskTrackKeyframe(
      timeMs: (sample.time * 1000).round(),
      centerX: sample.position.x,
      centerY: sample.position.y,
      scaleX: sample.scale,
      scaleY: sample.scale,
      rotationDeg: sample.rotation,
      available: !sample.occluded && sample.confidence >= minimumConfidence,
    );
  }

  final int timeMs;
  final double centerX, centerY, scaleX, scaleY, rotationDeg;
  final bool available;

  Map<String, dynamic> toJson() => {
    'timeMs': timeMs,
    'centerX': centerX,
    'centerY': centerY,
    'scaleX': scaleX,
    'scaleY': scaleY,
    'rotationDeg': rotationDeg,
    'available': available,
  };

  factory MaskTrackKeyframe.fromJson(Map<String, dynamic> json) =>
      MaskTrackKeyframe(
        timeMs: _requireInt(json['timeMs'], 'timeMs'),
        centerX: number(json['centerX']),
        centerY: number(json['centerY']),
        scaleX: json['scaleX'] == null ? 1 : number(json['scaleX']),
        scaleY: json['scaleY'] == null ? 1 : number(json['scaleY']),
        rotationDeg: json['rotationDeg'] == null
            ? 0
            : number(json['rotationDeg']),
        available: json['available'] as bool? ?? true,
      );

  @override
  bool operator ==(Object other) =>
      other is MaskTrackKeyframe &&
      timeMs == other.timeMs &&
      centerX == other.centerX &&
      centerY == other.centerY &&
      scaleX == other.scaleX &&
      scaleY == other.scaleY &&
      rotationDeg == other.rotationDeg &&
      available == other.available;

  @override
  int get hashCode => Object.hash(
    timeMs,
    centerX,
    centerY,
    scaleX,
    scaleY,
    rotationDeg,
    available,
  );
}

/// Deterministic snapshot of a mask bound to a subject track at one time.
final class EvaluatedTrackedMask {
  EvaluatedTrackedMask({
    required this.timeMs,
    required this.available,
    required this.extrapolated,
    required this.clampedToFrame,
    required this.centerX,
    required this.centerY,
    required this.scaleX,
    required this.scaleY,
    required this.rotationDeg,
    this.shape,
    this.stack,
  }) : boundingBox = _boxOf(shape, stack) {
    if (timeMs < 0) throw ArgumentError('timeMs must be >= 0');
    for (final entry in {
      'centerX': centerX,
      'centerY': centerY,
      'scaleX': scaleX,
      'scaleY': scaleY,
      'rotationDeg': rotationDeg,
    }.entries) {
      finite(entry.value, entry.key);
    }
    if ((shape == null) == (stack == null)) {
      throw ArgumentError('Provide exactly one of shape or stack');
    }
  }

  final int timeMs;
  final bool available, extrapolated, clampedToFrame;
  final double centerX, centerY, scaleX, scaleY, rotationDeg;
  final VectorMaskShape? shape;
  final VectorMaskStack? stack;
  final NormalizedBox boundingBox;

  double sampleAlpha(double x, double y) {
    if (!available) return 0;
    return shape?.sampleAlpha(x, y) ?? stack!.sampleAlpha(x, y);
  }

  bool containsPoint(double x, double y, {double threshold = 0.5}) {
    if (!available) return false;
    return shape?.containsPoint(x, y, threshold: threshold) ??
        stack!.containsPoint(x, y, threshold: threshold);
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'timeMs': timeMs,
    'available': available,
    'extrapolated': extrapolated,
    'clampedToFrame': clampedToFrame,
    'centerX': centerX,
    'centerY': centerY,
    'scaleX': scaleX,
    'scaleY': scaleY,
    'rotationDeg': rotationDeg,
    'boundingBox': boundingBox.toJson(),
    if (shape != null) 'shape': shape!.toJson(),
    if (stack != null) 'stack': stack!.toJson(),
  };

  factory EvaluatedTrackedMask.fromJson(Map<String, dynamic> json) {
    version(json);
    return EvaluatedTrackedMask(
      timeMs: _requireInt(json['timeMs'], 'timeMs'),
      available: json['available'] as bool,
      extrapolated: json['extrapolated'] as bool,
      clampedToFrame: json['clampedToFrame'] as bool,
      centerX: number(json['centerX']),
      centerY: number(json['centerY']),
      scaleX: number(json['scaleX']),
      scaleY: number(json['scaleY']),
      rotationDeg: number(json['rotationDeg']),
      shape: json['shape'] == null
          ? null
          : VectorMaskShape.fromJson(object(json['shape'])),
      stack: json['stack'] == null
          ? null
          : VectorMaskStack.fromJson(object(json['stack'])),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EvaluatedTrackedMask &&
      timeMs == other.timeMs &&
      available == other.available &&
      extrapolated == other.extrapolated &&
      clampedToFrame == other.clampedToFrame &&
      centerX == other.centerX &&
      centerY == other.centerY &&
      scaleX == other.scaleX &&
      scaleY == other.scaleY &&
      rotationDeg == other.rotationDeg &&
      shape == other.shape &&
      stack == other.stack;

  @override
  int get hashCode => Object.hash(
    timeMs,
    available,
    extrapolated,
    clampedToFrame,
    centerX,
    centerY,
    scaleX,
    scaleY,
    rotationDeg,
    shape,
    stack,
  );

  static NormalizedBox _boxOf(VectorMaskShape? shape, VectorMaskStack? stack) {
    if (shape != null) return shape.computeBoundingBox();
    if (stack != null) return stack.computeBoundingBox();
    return NormalizedBox.empty;
  }
}

/// Binds a [VectorMaskShape] or [VectorMaskStack] to a subject-track
/// keyframe sequence and evaluates a translated / scaled / rotated copy
/// at any time.
///
/// Interpolation is piecewise linear in `center`, `scale` and `rotationDeg`
/// between neighboring *available* keyframes. Times before the first
/// available sample or after the last available sample hold that endpoint
/// (and are marked [EvaluatedTrackedMask.extrapolated]). Unavailable
/// samples are skipped, never invented.
///
/// The authored mask is treated as matching the reference keyframe
/// (the first available sample, or an explicit [referenceTimeMs] that
/// must equal a keyframe time). At time `t`:
///
/// ```
/// dx, dy = center(t) - center(ref)
/// sx, sy = scale(t) / scale(ref)
/// drot   = rotation(t) - rotation(ref)
/// p'     = center(t) + R(drot) * ((p - center(ref)) * (sx, sy))
/// ```
///
/// The resulting geometry is then run through [VectorMaskShape.clampedToUnitFrame]
/// (or the stack equivalent) so the final effective bounds never leave
/// `[0, 1] × [0, 1]` or become negative in width/height.
final class TrackedMaskPlanner {
  TrackedMaskPlanner._({
    required this.shape,
    required this.stack,
    required List<MaskTrackKeyframe> keyframes,
    required this.referenceTimeMs,
  }) : keyframes = List.unmodifiable(keyframes) {
    if ((shape == null) == (stack == null)) {
      throw ArgumentError('Provide exactly one of shape or stack');
    }
    if (keyframes.isEmpty) {
      throw ArgumentError('Tracked mask requires at least one keyframe');
    }
    for (var i = 0; i < keyframes.length; i++) {
      if (i > 0 && keyframes[i].timeMs <= keyframes[i - 1].timeMs) {
        throw ArgumentError('Keyframes must be strictly increasing in timeMs');
      }
    }
    if (!keyframes.any((k) => k.timeMs == referenceTimeMs)) {
      throw ArgumentError(
        'referenceTimeMs must match an existing keyframe time',
      );
    }
  }

  factory TrackedMaskPlanner.forShape({
    required VectorMaskShape shape,
    required List<MaskTrackKeyframe> keyframes,
    int? referenceTimeMs,
  }) => TrackedMaskPlanner._(
    shape: shape,
    stack: null,
    keyframes: keyframes,
    referenceTimeMs: _resolveReferenceTime(keyframes, referenceTimeMs),
  );

  factory TrackedMaskPlanner.forStack({
    required VectorMaskStack stack,
    required List<MaskTrackKeyframe> keyframes,
    int? referenceTimeMs,
  }) => TrackedMaskPlanner._(
    shape: null,
    stack: stack,
    keyframes: keyframes,
    referenceTimeMs: _resolveReferenceTime(keyframes, referenceTimeMs),
  );

  factory TrackedMaskPlanner.fromMotionTrackPath({
    VectorMaskShape? shape,
    VectorMaskStack? stack,
    required MotionTrackPath path,
    int? referenceTimeMs,
    double minimumConfidence = 0.5,
  }) {
    final keys = [
      for (final sample in path.samples)
        MaskTrackKeyframe.fromMotionTrackSample(
          sample,
          minimumConfidence: minimumConfidence,
        ),
    ];
    if (shape != null) {
      return TrackedMaskPlanner.forShape(
        shape: shape,
        keyframes: keys,
        referenceTimeMs: referenceTimeMs,
      );
    }
    if (stack != null) {
      return TrackedMaskPlanner.forStack(
        stack: stack,
        keyframes: keys,
        referenceTimeMs: referenceTimeMs,
      );
    }
    throw ArgumentError('Provide exactly one of shape or stack');
  }

  factory TrackedMaskPlanner.fromVisionTrackResult({
    VectorMaskShape? shape,
    VectorMaskStack? stack,
    required VisionTrackResult result,
    int? referenceTimeMs,
    double minimumConfidence = 0.5,
  }) {
    final path = result.tryToMotionTrackPath();
    if (path == null) {
      throw ArgumentError(
        'VisionTrackResult has no boxed frames to bind to a tracked mask',
      );
    }
    return TrackedMaskPlanner.fromMotionTrackPath(
      shape: shape,
      stack: stack,
      path: path,
      referenceTimeMs: referenceTimeMs,
      minimumConfidence: minimumConfidence,
    );
  }

  final VectorMaskShape? shape;
  final VectorMaskStack? stack;
  final List<MaskTrackKeyframe> keyframes;
  final int referenceTimeMs;

  MaskTrackKeyframe get referenceKeyframe =>
      keyframes.firstWhere((k) => k.timeMs == referenceTimeMs);

  /// Evaluate the bound mask at [timeMs]. Finite times before 0 are rejected.
  EvaluatedTrackedMask evaluate(int timeMs) {
    if (timeMs < 0) throw ArgumentError('timeMs must be >= 0');
    final pose = _interpolate(timeMs);
    if (!pose.available) {
      return EvaluatedTrackedMask(
        timeMs: timeMs,
        available: false,
        extrapolated: pose.extrapolated,
        clampedToFrame: shape?.clampedToFrame ?? stack?.clampedToFrame ?? false,
        centerX: pose.centerX,
        centerY: pose.centerY,
        scaleX: pose.scaleX,
        scaleY: pose.scaleY,
        rotationDeg: pose.rotationDeg,
        shape: shape,
        stack: stack,
      );
    }
    final ref = referenceKeyframe;
    final sx = pose.scaleX / ref.scaleX;
    final sy = pose.scaleY / ref.scaleY;
    final drot = pose.rotationDeg - ref.rotationDeg;
    if (shape != null) {
      final moved = shape!
          .transformed(
            originX: ref.centerX,
            originY: ref.centerY,
            newCenterX: pose.centerX,
            newCenterY: pose.centerY,
            scaleX: sx,
            scaleY: sy,
            rotationDeg: drot,
          )
          .clampedToUnitFrame();
      return EvaluatedTrackedMask(
        timeMs: timeMs,
        available: true,
        extrapolated: pose.extrapolated,
        clampedToFrame: moved.clampedToFrame,
        centerX: pose.centerX,
        centerY: pose.centerY,
        scaleX: pose.scaleX,
        scaleY: pose.scaleY,
        rotationDeg: pose.rotationDeg,
        shape: moved,
      );
    }
    final moved = stack!
        .transformed(
          originX: ref.centerX,
          originY: ref.centerY,
          newCenterX: pose.centerX,
          newCenterY: pose.centerY,
          scaleX: sx,
          scaleY: sy,
          rotationDeg: drot,
        )
        .clampedToUnitFrame();
    return EvaluatedTrackedMask(
      timeMs: timeMs,
      available: true,
      extrapolated: pose.extrapolated,
      clampedToFrame: moved.clampedToFrame,
      centerX: pose.centerX,
      centerY: pose.centerY,
      scaleX: pose.scaleX,
      scaleY: pose.scaleY,
      rotationDeg: pose.rotationDeg,
      stack: moved,
    );
  }

  /// Snapshots at every keyframe time, in order.
  List<EvaluatedTrackedMask> evaluateTimeline() => [
    for (final key in keyframes) evaluate(key.timeMs),
  ];

  Map<String, dynamic> toJson() => {
    'version': 1,
    'referenceTimeMs': referenceTimeMs,
    'keyframes': [for (final k in keyframes) k.toJson()],
    if (shape != null) 'shape': shape!.toJson(),
    if (stack != null) 'stack': stack!.toJson(),
  };

  factory TrackedMaskPlanner.fromJson(Map<String, dynamic> json) {
    version(json);
    final keys = (json['keyframes'] as List)
        .map((e) => MaskTrackKeyframe.fromJson(object(e)))
        .toList();
    final reference = json['referenceTimeMs'] == null
        ? null
        : _requireInt(json['referenceTimeMs'], 'referenceTimeMs');
    if (json['shape'] != null) {
      return TrackedMaskPlanner.forShape(
        shape: VectorMaskShape.fromJson(object(json['shape'])),
        keyframes: keys,
        referenceTimeMs: reference,
      );
    }
    if (json['stack'] != null) {
      return TrackedMaskPlanner.forStack(
        stack: VectorMaskStack.fromJson(object(json['stack'])),
        keyframes: keys,
        referenceTimeMs: reference,
      );
    }
    throw const FormatException('Tracked mask JSON needs shape or stack');
  }

  @override
  bool operator ==(Object other) {
    if (other is! TrackedMaskPlanner ||
        referenceTimeMs != other.referenceTimeMs ||
        shape != other.shape ||
        stack != other.stack ||
        keyframes.length != other.keyframes.length) {
      return false;
    }
    for (var i = 0; i < keyframes.length; i++) {
      if (keyframes[i] != other.keyframes[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(shape, stack, referenceTimeMs, Object.hashAll(keyframes));

  _Pose _interpolate(int timeMs) {
    final usable = [
      for (final k in keyframes)
        if (k.available) k,
    ];
    if (usable.isEmpty) {
      final first = keyframes.first;
      return _Pose(
        centerX: first.centerX,
        centerY: first.centerY,
        scaleX: first.scaleX,
        scaleY: first.scaleY,
        rotationDeg: first.rotationDeg,
        available: false,
        extrapolated: true,
      );
    }
    if (timeMs <= usable.first.timeMs) {
      final a = usable.first;
      return _Pose.fromKey(a, extrapolated: timeMs < a.timeMs);
    }
    if (timeMs >= usable.last.timeMs) {
      final a = usable.last;
      return _Pose.fromKey(a, extrapolated: timeMs > a.timeMs);
    }
    MaskTrackKeyframe a = usable.first, b = usable.last;
    for (var i = 0; i < usable.length - 1; i++) {
      if (timeMs == usable[i].timeMs) {
        return _Pose.fromKey(usable[i], extrapolated: false);
      }
      if (timeMs < usable[i + 1].timeMs) {
        a = usable[i];
        b = usable[i + 1];
        break;
      }
    }
    if (timeMs == b.timeMs) return _Pose.fromKey(b, extrapolated: false);
    final u = (timeMs - a.timeMs) / (b.timeMs - a.timeMs);
    return _Pose(
      centerX: _lerp(a.centerX, b.centerX, u),
      centerY: _lerp(a.centerY, b.centerY, u),
      scaleX: _lerp(a.scaleX, b.scaleX, u),
      scaleY: _lerp(a.scaleY, b.scaleY, u),
      rotationDeg: _lerp(a.rotationDeg, b.rotationDeg, u),
      available: true,
      extrapolated: false,
    );
  }
}

final class _Pose {
  const _Pose({
    required this.centerX,
    required this.centerY,
    required this.scaleX,
    required this.scaleY,
    required this.rotationDeg,
    required this.available,
    required this.extrapolated,
  });

  factory _Pose.fromKey(MaskTrackKeyframe key, {required bool extrapolated}) =>
      _Pose(
        centerX: key.centerX,
        centerY: key.centerY,
        scaleX: key.scaleX,
        scaleY: key.scaleY,
        rotationDeg: key.rotationDeg,
        available: key.available,
        extrapolated: extrapolated,
      );

  final double centerX, centerY, scaleX, scaleY, rotationDeg;
  final bool available, extrapolated;
}

int _resolveReferenceTime(
  List<MaskTrackKeyframe> keyframes,
  int? referenceTimeMs,
) {
  if (keyframes.isEmpty) {
    throw ArgumentError('Tracked mask requires at least one keyframe');
  }
  if (referenceTimeMs != null) return referenceTimeMs;
  for (final key in keyframes) {
    if (key.available) return key.timeMs;
  }
  return keyframes.first.timeMs;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

int _requireInt(Object? value, String name) {
  if (value is int) return value;
  if (value is num && value.toInt() == value) return value.toInt();
  throw FormatException('Expected integer $name');
}
