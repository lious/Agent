/// Deterministic `atempo` factor splitting for pitch-preserving
/// speed changes. Web-safe: no dart:io.
library;

import 'retime_json.dart';
import 'speed_ramp_point.dart';

/// FFmpeg 7.1.5 historically documented `atempo` as `[0.5, 2.0]` per
/// stage (7.1.5 itself accepts up to 100). This compiler always
/// splits into factors inside `[minFactor, maxFactor]` so the graph
/// is portable and the product equals the requested rate to `1e-6`.
abstract final class AtempoChain {
  static const double minFactor = 0.5;
  static const double maxFactor = 2.0;

  /// Product-equality tolerance required by Increment 14.01.
  static const double productTolerance = 1e-6;

  /// Split a strictly positive playback [speed] into factors in
  /// `[0.5, 2.0]`. A rate of `1.0` yields an empty list (the caller
  /// emits `anull`).
  static List<double> split(double speed) {
    requireInRange(speed, 'speed', minSpeedRampRate, maxSpeedRampRate);
    if ((speed - 1.0).abs() < 1e-12) {
      return const <double>[];
    }

    final factors = <double>[];
    var remaining = speed;
    while (remaining > maxFactor + 1e-12) {
      factors.add(maxFactor);
      remaining /= maxFactor;
    }
    while (remaining < minFactor - 1e-12) {
      factors.add(minFactor);
      remaining /= minFactor;
    }
    if ((remaining - 1.0).abs() >= 1e-12) {
      factors.add(canonicalDouble(remaining, 'atempo.factor'));
    }
    if (factors.isEmpty) {
      return const <double>[];
    }

    // Nudge the last factor so the product matches [speed] closely,
    // staying inside the legal window.
    var prefix = 1.0;
    for (var i = 0; i < factors.length - 1; i++) {
      prefix *= factors[i];
    }
    if (prefix > 0) {
      final adjusted = canonicalDouble(speed / prefix, 'atempo.factor');
      if (adjusted >= minFactor - 1e-9 && adjusted <= maxFactor + 1e-9) {
        factors[factors.length - 1] = adjusted.clamp(minFactor, maxFactor);
      }
    }

    var product = 1.0;
    for (final factor in factors) {
      if (factor < minFactor - 1e-12 || factor > maxFactor + 1e-12) {
        throw ArgumentError.value(
          factor,
          'atempo.factor',
          'must be in $minFactor..$maxFactor',
        );
      }
      product *= factor;
    }
    if ((product - speed).abs() > productTolerance) {
      throw StateError(
        'atempo chain product $product does not equal speed $speed',
      );
    }
    return List<double>.unmodifiable(factors);
  }

  /// Compile a comma-separated FFmpeg `-af` fragment.
  ///
  /// `1.0` (within `1e-12`) becomes `anull`. Otherwise each factor is
  /// emitted as `atempo=<factor>` in split order.
  static String compile(double speed) {
    final factors = split(speed);
    if (factors.isEmpty) return 'anull';
    return [
      for (final factor in factors) 'atempo=${formatFilterNumber(factor)}',
    ].join(',');
  }
}
