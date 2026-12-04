/// Self-contained portable `atempo` factor splitting and filter
/// compilation for dub / VO timing conform.
/// Web-safe: no dart:io.
///
/// FFmpeg 7.1.5 documents `atempo` `tempo` as 0.5..100, but a
/// single stage is still compiled in the historical 0.5..2.0
/// portable window (same rule as prior Studio speed-ramp work).
/// Factors outside that window become a product of in-range stages
/// whose product matches the requested rate to
/// [dubConformAtempoProductTolerance].
library;

import 'dub_conform_units.dart';

/// Deterministic `atempo` chain helper. Does not import nle_ops.
abstract final class DubConformAtempo {
  static const double stageMin = dubConformAtempoStageMin;
  static const double stageMax = dubConformAtempoStageMax;
  static const double minRate = dubConformRateAbsMin;
  static const double maxRate = dubConformRateAbsMax;
  static const double productTolerance = dubConformAtempoProductTolerance;

  /// Split a strictly positive tempo [rate] into factors in
  /// `[0.5, 2.0]`. A rate of `1.0` (within `1e-12`) yields an empty
  /// list (the caller emits `anull`).
  static List<double> split(
    double rate, {
    int maxChainLength = dubConformDefaultMaxChainLength,
  }) {
    requireInRange(rate, 'rate', minRate, maxRate);
    if (maxChainLength < dubConformChainLengthMin ||
        maxChainLength > dubConformChainLengthMax) {
      throw ArgumentError.value(
        maxChainLength,
        'maxChainLength',
        'must be in $dubConformChainLengthMin..$dubConformChainLengthMax',
      );
    }
    if ((rate - 1.0).abs() < 1e-12) {
      return const <double>[];
    }

    final factors = <double>[];
    var remaining = rate;
    while (remaining > stageMax + 1e-12) {
      factors.add(stageMax);
      remaining /= stageMax;
    }
    while (remaining < stageMin - 1e-12) {
      factors.add(stageMin);
      remaining /= stageMin;
    }
    if ((remaining - 1.0).abs() >= 1e-12) {
      factors.add(canonicalizeDubConformDouble(remaining));
    }
    if (factors.isEmpty) {
      return const <double>[];
    }

    // Nudge the last factor so the product matches [rate] closely,
    // staying inside the portable window.
    var prefix = 1.0;
    for (var i = 0; i < factors.length - 1; i++) {
      prefix *= factors[i];
    }
    if (prefix > 0) {
      final adjusted = canonicalizeDubConformDouble(rate / prefix);
      if (adjusted >= stageMin - 1e-9 && adjusted <= stageMax + 1e-9) {
        factors[factors.length - 1] = canonicalizeDubConformDouble(
          clampDoubleTo(adjusted, stageMin, stageMax),
        );
      }
    }

    var productValue = 1.0;
    for (final factor in factors) {
      if (factor < stageMin - 1e-12 || factor > stageMax + 1e-12) {
        throw ArgumentError.value(
          factor,
          'atempo.factor',
          'must be in $stageMin..$stageMax',
        );
      }
      productValue *= factor;
    }
    if ((productValue - rate).abs() > productTolerance) {
      throw StateError(
        'atempo chain product $productValue does not equal rate $rate',
      );
    }
    if (factors.length > maxChainLength) {
      throw ArgumentError.value(
        factors.length,
        'atempo.chain',
        'must be <= $maxChainLength stages',
      );
    }
    return List<double>.unmodifiable(factors);
  }

  /// Product of [factors], canonicalized.
  static double product(Iterable<double> factors) {
    var value = 1.0;
    for (final factor in factors) {
      requireFinite(factor, 'atempo.factor');
      value *= factor;
    }
    return canonicalizeDubConformDouble(value);
  }

  /// Compile a comma-separated FFmpeg `-af` fragment.
  ///
  /// `1.0` (within `1e-12`) becomes `anull`. Otherwise each factor
  /// is emitted as `atempo=<factor>` in split order.
  static String compile(
    double rate, {
    int maxChainLength = dubConformDefaultMaxChainLength,
  }) {
    final factors = split(rate, maxChainLength: maxChainLength);
    return compileFactors(factors);
  }

  /// Compile an already-split factor list. An empty list is `anull`.
  static String compileFactors(List<double> factors) {
    if (factors.isEmpty) return 'anull';
    return [
      for (final factor in factors) 'atempo=${formatFilterNumber(factor)}',
    ].join(',');
  }
}
