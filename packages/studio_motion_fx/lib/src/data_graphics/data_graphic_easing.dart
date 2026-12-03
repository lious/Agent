/// Deterministic easing curves for data-driven motion graphics.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_exceptions.dart';
import 'data_graphic_json.dart';

/// Easing curve that maps a unit progress `t ∈ [0, 1]` onto `[0, 1]`.
///
/// All five curves are monotone, pin the endpoints to exactly `0` and
/// `1`, fold `-0.0` to `0.0`, and reject non-finite inputs. Stable wire
/// keys are the enum names.
enum DataGraphicEasing {
  /// Identity: \( s(t) = t \).
  linear,

  /// Quadratic ease-in: \( s(t) = t^{2} \).
  easeIn,

  /// Quadratic ease-out: \( s(t) = 1 - (1 - t)^{2} \).
  easeOut,

  /// Piecewise quadratic ease-in-out:
  /// \( s(t) = 2t^{2} \) when \( t < \tfrac{1}{2} \), otherwise
  /// \( s(t) = 1 - 2(1 - t)^{2} \). The midpoint is exactly `0.5`.
  easeInOut,

  /// Hermite smoothstep: \( s(t) = 3t^{2} - 2t^{3} \).
  smoothstep;

  /// Stable wire key, identical to [name].
  String get wireKey => name;

  /// Parses a stable wire key. Unknown or empty values are rejected.
  static DataGraphicEasing parse(String raw, {String name = 'easing'}) {
    switch (raw) {
      case 'linear':
        return DataGraphicEasing.linear;
      case 'easeIn':
        return DataGraphicEasing.easeIn;
      case 'easeOut':
        return DataGraphicEasing.easeOut;
      case 'easeInOut':
        return DataGraphicEasing.easeInOut;
      case 'smoothstep':
        return DataGraphicEasing.smoothstep;
      default:
        throw DataGraphicException(
          DataGraphicErrorCode.invalidField,
          '$name must be one of linear, easeIn, easeOut, easeInOut, '
          'smoothstep; got "$raw"',
        );
    }
  }

  /// Transforms a unit progress into an eased unit progress.
  ///
  /// [t] is clamped into `[0, 1]` after a finite-number check.
  double transform(double t) {
    final u = clampRange(t, 't', 0.0, 1.0);
    switch (this) {
      case DataGraphicEasing.linear:
        return u;
      case DataGraphicEasing.easeIn:
        if (u == 0.0 || u == 1.0) {
          return u;
        }
        return canonicalDouble(u * u, 'easeIn');
      case DataGraphicEasing.easeOut:
        if (u == 0.0 || u == 1.0) {
          return u;
        }
        final inv = 1.0 - u;
        return canonicalDouble(1.0 - inv * inv, 'easeOut');
      case DataGraphicEasing.easeInOut:
        if (u == 0.0 || u == 1.0) {
          return u;
        }
        if (u == 0.5) {
          return 0.5;
        }
        if (u < 0.5) {
          return canonicalDouble(2.0 * u * u, 'easeInOut');
        }
        final inv = 1.0 - u;
        return canonicalDouble(1.0 - 2.0 * inv * inv, 'easeInOut');
      case DataGraphicEasing.smoothstep:
        if (u == 0.0 || u == 1.0) {
          return u;
        }
        return canonicalDouble((3.0 - 2.0 * u) * u * u, 'smoothstep');
    }
  }
}
