/// Camera path interpolation modes and their analytic weights / derivatives.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'camera_exceptions.dart';
import 'camera_json.dart';

/// Interpolation applied on the half-open interval that starts at a
/// [CameraRig3DKeyframe] and ends at the next keyframe.
///
/// Stable wire keys are the enum names: `linear`, `easeInOut`,
/// `smoothstep`. Parsing is strict (unknown keys are rejected).
enum CameraInterpolationMode {
  /// Constant-speed lerp: \( s(u) = u \), \( s'(u) = 1 \).
  linear,

  /// Cosine ease-in-out: \( s(u) = \tfrac{1}{2}(1 - \cos(\pi u)) \),
  /// \( s'(u) = \tfrac{\pi}{2}\sin(\pi u) \).
  ///
  /// Endpoint derivatives are exactly `0`. The midpoint derivative is
  /// \( \pi/2 \approx 1.5708 \), which is strictly greater than the
  /// linear unit slope.
  easeInOut,

  /// Hermite smoothstep: \( s(u) = 3u^{2} - 2u^{3} \),
  /// \( s'(u) = 6u(1 - u) \).
  ///
  /// Endpoint derivatives are exactly `0`. The midpoint derivative is
  /// `1.5`, which is strictly greater than the linear unit slope.
  smoothstep;

  /// Stable wire key, identical to [name].
  String get wireKey => name;

  /// Parses a stable wire key. Unknown or empty values are rejected.
  static CameraInterpolationMode parse(
    String raw, {
    String name = 'interpolation',
  }) {
    switch (raw) {
      case 'linear':
        return CameraInterpolationMode.linear;
      case 'easeInOut':
        return CameraInterpolationMode.easeInOut;
      case 'smoothstep':
        return CameraInterpolationMode.smoothstep;
      default:
        throw CameraFxException(
          CameraFxErrorCode.invalidField,
          '$name must be one of linear, easeInOut, smoothstep; got "$raw"',
        );
    }
  }

  /// Interpolation weight \( s(u) \) for a parameter in `[0, 1]`.
  ///
  /// [u] is clamped into `[0, 1]` after a finite-number check. The
  /// result is finite and has `-0.0` folded to `0.0`.
  double weight(double u) {
    final t = _unit(u);
    switch (this) {
      case CameraInterpolationMode.linear:
        return t;
      case CameraInterpolationMode.easeInOut:
        if (t == 0.0) {
          return 0.0;
        }
        if (t == 1.0) {
          return 1.0;
        }
        // cos(π/2) is not exactly 0 in IEEE-754; the midpoint of a
        // symmetric ease-in-out must be exactly 1/2.
        if (t == 0.5) {
          return 0.5;
        }
        return canonicalDouble(0.5 * (1.0 - math.cos(math.pi * t)), 'weight');
      case CameraInterpolationMode.smoothstep:
        if (t == 0.0) {
          return 0.0;
        }
        if (t == 1.0) {
          return 1.0;
        }
        return canonicalDouble((3.0 - 2.0 * t) * t * t, 'weight');
    }
  }

  /// Analytic derivative \( \mathrm{d}s/\mathrm{d}u \) at [u] in `[0, 1]`.
  ///
  /// Endpoint derivatives of [easeInOut] and [smoothstep] are exactly
  /// `0.0`. [linear] is constantly `1.0`.
  double weightDerivative(double u) {
    final t = _unit(u);
    switch (this) {
      case CameraInterpolationMode.linear:
        return 1.0;
      case CameraInterpolationMode.easeInOut:
        // sin(π) is not exactly 0 in IEEE-754, so pin the endpoints.
        if (t == 0.0 || t == 1.0) {
          return 0.0;
        }
        return canonicalDouble(0.5 * math.pi * math.sin(math.pi * t), 'ds/du');
      case CameraInterpolationMode.smoothstep:
        if (t == 0.0 || t == 1.0) {
          return 0.0;
        }
        return canonicalDouble(6.0 * t * (1.0 - t), 'ds/du');
    }
  }

  /// Interpolates [a] toward [b] by this mode's weight at [u].
  double interpolate(double a, double b, double u) {
    return canonicalDouble(a + (b - a) * weight(u), 'interpolated');
  }

  /// Time derivative of [interpolate], in units per second.
  ///
  /// [durationMs] is the length of the keyframe interval in
  /// milliseconds and must be strictly positive. A non-positive
  /// duration yields `0.0` (no division by zero).
  double velocityPerSecond(double a, double b, double u, double durationMs) {
    final duration = canonicalDouble(durationMs, 'durationMs');
    if (duration <= 0.0) {
      return 0.0;
    }
    return canonicalDouble(
      (b - a) * weightDerivative(u) * (1000.0 / duration),
      'velocity',
    );
  }
}

double _unit(double u) {
  final finite = canonicalDouble(u, 'u');
  if (finite <= 0.0) {
    return 0.0;
  }
  if (finite >= 1.0) {
    return 1.0;
  }
  return finite;
}
